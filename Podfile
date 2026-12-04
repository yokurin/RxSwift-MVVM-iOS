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
    # RxCocoa 4.x forwarding initializers fail to compile with modern Swift.
    # Inherit the superclass initializer instead, as described upstream:
    # https://github.com/ReactiveX/RxSwift/issues/2515#issuecomment-1534565610
    # Keep this workaround limited to the locked legacy releases.
    rx_cocoa = installer.pod_targets.find { |target| target.pod_name == 'RxCocoa' }
    if rx_cocoa && %w[4.4.0 4.5.0].include?(rx_cocoa.root_spec.version.to_s)
        initializer = "    override init(cellFactory: @escaping CellFactory) {\n        super.init(cellFactory: cellFactory)\n    }\n"
        %w[Table Collection].each do |view|
            path = installer.sandbox.root.join('RxCocoa', 'RxCocoa', 'iOS', 'DataSources', "Rx#{view}ViewReactiveArrayDataSource.swift")
            source = File.read(path)
            next unless source.include?(initializer)

            File.chmod(File.stat(path).mode | 0200, path)
            File.write(path, source.sub(initializer, ''))
        end
    end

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
