#!/bin/bash
# `npx cap add ios` の後に1回だけ実行：iOS 15 以上・Game Center・全画面表示・アイコン等を設定する
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/ios/App"

# 1) 最低 iOS 15（StoreKit 2 を使うため）
perl -pi -e "s/platform :ios, '[0-9.]+'/platform :ios, '15.0'/" Podfile
perl -pi -e 's/IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;/IPHONEOS_DEPLOYMENT_TARGET = 15.0;/g' App.xcodeproj/project.pbxproj

# 2) Game Center と iCloud（CloudKit：動画掲示板）の権限（entitlements）
#    コンテナ ID は環境変数 CLOUDKIT_CONTAINER で変更可（既定: iCloud.<バンドルID>）。手順は CLOUDKIT_SETUP.md
BUNDLE_ID="$(node -p "require('$ROOT/capacitor.config.json').appId")"
CK_CONTAINER="${CLOUDKIT_CONTAINER:-iCloud.$BUNDLE_ID}"
# PIXSKY_BOARD=0 にすると、動画掲示板（iCloud）なしで組み立てる
BOARD="${PIXSKY_BOARD:-1}"
ICLOUD=""
if [ "$BOARD" != "0" ]; then
ICLOUD="	<key>com.apple.developer.icloud-container-identifiers</key>
	<array>
		<string>$CK_CONTAINER</string>
	</array>
	<key>com.apple.developer.icloud-services</key>
	<array>
		<string>CloudKit</string>
	</array>"
fi
cat > App/App.entitlements <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>com.apple.developer.game-center</key>
	<true/>
$ICLOUD
</dict>
</plist>
PLIST
if ! grep -q "CODE_SIGN_ENTITLEMENTS" App.xcodeproj/project.pbxproj; then
  perl -pi -e 's/^(\s*)PRODUCT_BUNDLE_IDENTIFIER = /$1CODE_SIGN_ENTITLEMENTS = App\/App.entitlements;\n$1PRODUCT_BUNDLE_IDENTIFIER = /' App.xcodeproj/project.pbxproj
fi

# 3) Info.plist：全画面・ステータスバー非表示・暗号化の申告・対応言語
plutil -replace CFBundleDisplayName -string "PIXEL SKY" App/Info.plist
plutil -replace UIStatusBarHidden -bool YES App/Info.plist
plutil -replace UIViewControllerBasedStatusBarAppearance -bool NO App/Info.plist
plutil -replace UIRequiresFullScreen -bool YES App/Info.plist
plutil -replace ITSAppUsesNonExemptEncryption -bool NO App/Info.plist
plutil -replace CFBundleDevelopmentRegion -string "ja" App/Info.plist
# 撮影モードの画像を「写真」に保存するための説明文（無いと保存時にアプリが落ちる）
plutil -replace NSPhotoLibraryAddUsageDescription -string "撮影モードで撮った画像や動画を写真に保存します。Saves screenshots and videos from Photo Mode to your Photos." App/Info.plist
[ "$BOARD" = "0" ] || plutil -replace PixskyCloudContainer -string "$CK_CONTAINER" App/Info.plist
plutil -replace CFBundleLocalizations -json '["ja","en"]' App/Info.plist
plutil -replace UISupportedInterfaceOrientations -json '["UIInterfaceOrientationPortrait","UIInterfaceOrientationLandscapeLeft","UIInterfaceOrientationLandscapeRight"]' App/Info.plist
# iPad 対応（iPhone と iPad の両方で動くユニバーサルアプリ）。iPad は上下逆さの縦向きも許可
plutil -replace "UISupportedInterfaceOrientations~ipad" -json '["UIInterfaceOrientationPortrait","UIInterfaceOrientationPortraitUpsideDown","UIInterfaceOrientationLandscapeLeft","UIInterfaceOrientationLandscapeRight"]' App/Info.plist
perl -pi -e 's/TARGETED_DEVICE_FAMILY = "?[0-9,]+"?;/TARGETED_DEVICE_FAMILY = "1,2";/g' App.xcodeproj/project.pbxproj

# 掲示板なしのときは、プライバシー申告の「集めるデータ」を空にする
[ "$BOARD" != "0" ] || plutil -replace NSPrivacyCollectedDataTypes -json '[]' "$ROOT/native/ios/PrivacyInfo.xcprivacy"

# 4) アプリアイコン・起動画面
cp "$ROOT/assets/icon-1024.png" App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png
for f in splash-2732x2732.png splash-2732x2732-1.png splash-2732x2732-2.png; do
  cp "$ROOT/assets/splash-2732.png" "App/Assets.xcassets/Splash.imageset/$f"
done

# 5) バージョン
agvtool new-marketing-version "${APP_VERSION:-1.0.0}" >/dev/null
echo "iOS project configured."
