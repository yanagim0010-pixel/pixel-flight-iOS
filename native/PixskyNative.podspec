Pod::Spec.new do |s|
  s.name = 'PixskyNative'
  s.version = '1.0.0'
  s.summary = 'PIXEL SKY native bridge (haptics, save backup, Game Center, StoreKit 2, Photos, CloudKit board)'
  s.license = 'MIT'
  s.homepage = 'https://example.com/pixelsky'
  s.author = 'PIXEL SKY'
  s.source = { :git => 'https://example.com/pixsky-native.git', :tag => s.version.to_s }
  s.source_files = 'ios/Sources/**/*.{swift,h,m}'
  # プライバシーの申告（Apple の提出要件）
  s.resource_bundles = { 'PixskyNative_Privacy' => ['ios/PrivacyInfo.xcprivacy'] }
  s.ios.deployment_target = '15.0'
  s.dependency 'Capacitor'
  s.swift_version = '5.9'
  s.frameworks = 'GameKit', 'StoreKit', 'UIKit', 'Photos', 'CloudKit'
end
