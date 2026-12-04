#!/usr/bin/env bash
set -euo pipefail

# Select a real iPhone simulator for the SDK in the active Xcode installation.
# Hosted runners do not always have a device created for every installed runtime.
python3 - <<'PY'
import json
import os
import shlex
import subprocess

def run(*command, capture=False):
    print("+ " + shlex.join(command), flush=True)
    result = subprocess.run(command, check=True, text=True,
                            stdout=subprocess.PIPE if capture else None)
    return result.stdout.strip() if capture else None

def version(value):
    parts = [int(part) for part in value.split(".")]
    return tuple((parts + [0, 0, 0])[:3])

run("xcodebuild", "-version")
sdk_version = run("xcrun", "--sdk", "iphonesimulator", "--show-sdk-version", capture=True)
sdk_tuple = version(sdk_version)

def find_runtime():
    # Listing also refreshes CoreSimulator's runtime/device cache.
    run("xcrun", "simctl", "list", "runtimes")
    data = json.loads(run("xcrun", "simctl", "list", "runtimes", "--json", capture=True))
    return next((runtime for runtime in data["runtimes"]
                 if runtime.get("isAvailable", False)
                 and runtime["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.iOS-")
                 and version(runtime["version"]) == sdk_tuple), None)

runtime = find_runtime()
if runtime is None:
    # Request the selected SDK's runtime, not the newest iOS release.
    run("xcodebuild", "-downloadPlatform", "iOS", "-buildVersion", sdk_version)
    runtime = find_runtime()
if runtime is None:
    raise SystemExit("No available iOS " + sdk_version + " runtime after installation.")

runtime_id = runtime["identifier"]
devices = json.loads(run("xcrun", "simctl", "list", "devices", "--json", capture=True))
device = next((candidate for candidate in devices["devices"].get(runtime_id, [])
               if candidate.get("isAvailable", False)
               and candidate["name"].startswith("iPhone")
               and candidate["state"] in ("Booted", "Shutdown")), None)

if device is None:
    data = json.loads(run("xcrun", "simctl", "list", "devicetypes", "--json", capture=True))
    encoded_sdk = (sdk_tuple[0] << 16) | (sdk_tuple[1] << 8) | sdk_tuple[2]
    supported_types = {
        item["identifier"] for item in runtime.get("supportedDeviceTypes", [])
    }
    device_types = [
        item for item in data["devicetypes"]
        if item["name"].startswith("iPhone")
        and (not supported_types or item["identifier"] in supported_types)
        and item.get("minRuntimeVersion", 0) <= encoded_sdk
        and encoded_sdk <= item.get("maxRuntimeVersion", 0xFFFFFFFF)
    ]
    if not device_types:
        raise SystemExit("No installed iPhone device type supports iOS " + sdk_version + ".")
    device_type = next((item for item in device_types if item["name"] == "iPhone 16"),
                       device_types[-1])
    udid = run("xcrun", "simctl", "create", "iPhone CI", device_type["identifier"],
               runtime_id, capture=True)
    state = "Shutdown"
else:
    udid = device["udid"]
    state = device["state"]

if state != "Booted":
    run("xcrun", "simctl", "boot", udid)
run("xcrun", "simctl", "bootstatus", udid, "-b")

# Support both environment-based and step-output-based workflow consumers.
for variable, key in (("GITHUB_ENV", "IOS_SIMULATOR_UDID"), ("GITHUB_OUTPUT", "udid")):
    path = os.environ.get(variable)
    if path:
        with open(path, "a", encoding="utf-8") as output:
            output.write(key + "=" + udid + "\n")
print("Ready: iOS " + sdk_version + " simulator " + udid, flush=True)
PY
