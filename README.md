# MVVM with RxSwift

RxSwiftMVVM is an sample iOS App written in RxSwift using the MVVM architecture.  

[![Language](https://img.shields.io/badge/language-Swift%205.0-orange.svg)](https://swift.org)

## Sample App

<img src="./READMEResources/RxSwiftMVVM-Demo.gif" width="51%"><img src="./READMEResources/ProjectTree.png" width="49%">

### Run Sample

1. Clone this repository.
    ```
    git clone git@github.com:yokurin/RxSwift-MVVM-iOS.git
    ```

2. Install the locked dependencies with CocoaPods 1.16.2.
    Run this even though `Pods` is checked in: installation reapplies the
    deployment-target settings and the legacy RxCocoa compatibility fix required
    by current Xcode.
    ```sh
    cd RxSwift-MVVM-iOS
    gem install cocoapods -v 1.16.2 --no-document
    pod _1.16.2_ install
    ```

3. Open `RxSwiftMVVM.xcworkspace` in Xcode.

4. Run

## Description

RxSwiftMVVM is an sample iOS App written in RxSwift using the MVVM architecture.  

With [RxSwift](https://github.com/ReactiveX/RxSwift) , [RxSwiftCommunity/Action](https://github.com/RxSwiftCommunity/Action),  [APIKit](https://github.com/ishkawa/APIKit)

See Source code [here](https://github.com/yokurin/RxSwift-MVVM-iOS/tree/master/RxSwiftMVVM/Screens)

### Unit Test 

The tests use an injected search function, so they do not contact GitHub. They
cover nullable descriptions, page boundaries, duplicate results, failed-page
retries, and repeated triggers while a request is running.

Install the versions in `Podfile.lock`, then open the workspace and run
**Product > Test** with the shared `RxSwiftMVVM` scheme:

```sh
gem install cocoapods -v 1.16.2 --no-document
pod _1.16.2_ install
xcodebuild test \
  -workspace RxSwiftMVVM.xcworkspace \
  -scheme RxSwiftMVVM \
  -destination 'platform=iOS Simulator,name=iPhone 16,OS=18.5' \
  CODE_SIGNING_ALLOWED=NO
```

Choose an installed simulator when running locally. The GitHub Actions workflow
uses Xcode 16.4 on macOS 15. It selects an available simulator for that Xcode's
SDK, creates an iPhone device when needed, and downloads the matching runtime
only if it is missing. Library versions remain pinned by `Podfile.lock`;
use `pod install` to preserve them.

The Podfile applies the initializer-inheritance workaround documented in
[RxSwift issue #2515](https://github.com/ReactiveX/RxSwift/issues/2515) to the
locked RxCocoa 4.x sources on each installation. This keeps the sample's existing
dependency APIs while allowing them to compile with current Swift compilers.

The detail screen observes `WKWebView` loading through RxCocoa directly, so it
no longer requires RxWebKit or its incompatible legacy delegate wrappers.

### Search behavior

The list loads up to 100 repositories per page and stops after a short or empty
page, or at GitHub's [1,000-result search limit](https://docs.github.com/en/rest/search/search#about-search).
A failed page can be retried with the alert's **Retry** button, including when
the first request fails, or by scrolling to the bottom again. Already loaded
repositories are kept, duplicate repository IDs are ignored, and repositories
without descriptions still appear in the list. Requests are unauthenticated,
so GitHub's search rate limits apply.

### Xcode Template ( xctemplate )

WIP ...

## Requirements

- Xcode 10.2+
- iOS 12.2+
- Swift 5.0+

## Installation

```
git clone git@github.com:yokurin/RxSwift-MVVM-iOS.git
```

## See Also
### [yokurin/RxSwift-VIPER-iOS](https://github.com/yokurin/RxSwift-VIPER-iOS)
<img src="https://github.com/yokurin/RxSwift-VIPER-iOS/blob/master/READMEResources/diagram.jpg">


## Author

Tsubasa Hayashi, yoku.rin.99@gmail.com

## License

RxSwiftMVVM is available under the MIT license. See the LICENSE file for more info.
