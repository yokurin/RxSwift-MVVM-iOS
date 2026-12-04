# Match the application's minimum deployment target.
platform :ios, '12.2'

target 'RxSwiftMVVM' do
  # Comment the next line if you're not using Swift and don't want to use dynamic frameworks
  use_frameworks!

  # Reactive Extensions
  pod 'RxCocoa'
  pod 'RxSwift'
  pod 'Action'
  pod 'RxWebKit'
  pod 'APIKit'

  target 'RxSwiftMVVMTests' do
    inherit! :search_paths
    
    pod 'RxTest'
 
  end

end

post_install do |installer|
    minimum_ios_version = Gem::Version.new('12.2')
    installer.pods_project.build_configurations.each do |config|
        config.build_settings.delete('CODE_SIGNING_ALLOWED')
        config.build_settings.delete('CODE_SIGNING_REQUIRED')
    end
    installer.pods_project.targets.each do |target|
        target.new_shell_script_build_phase.shell_script = "mkdir -p $PODS_CONFIGURATION_BUILD_DIR/#{target.name}"
        target.build_configurations.each do |config|
            # Old podspecs target iOS 8, which requires libarclite removed from
            # current Xcode SDKs. Keep higher requirements if a pod needs them.
            deployment_target = Gem::Version.new(config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] || '0')
            if deployment_target < minimum_ios_version
                config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = minimum_ios_version.to_s
            end
            config.build_settings['CONFIGURATION_BUILD_DIR'] = '$PODS_CONFIGURATION_BUILD_DIR'
        end
    end
end
