#!/bin/bash
# `npx cap add android` の後に1回だけ実行：全画面・アイコン・起動画面・戻るボタン・署名を設定する
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/android/app"
ID="$(node -p "require('$ROOT/capacitor.config.json').appId")"

# 1) アイコンと起動画面（assets/android/res をそのまま重ねる）
rm -rf "$APP"/src/main/res/drawable-port-* "$APP"/src/main/res/drawable-land-* "$APP"/src/main/res/drawable-v24
rm -f "$APP"/src/main/res/drawable/splash.png "$APP"/src/main/res/drawable/ic_launcher_background.xml "$APP"/src/main/res/values/ic_launcher_background.xml
cp -r "$ROOT/assets/android/res/." "$APP/src/main/res/"

# 2) マニフェスト：ゲームとして申告・OpenGL ES 2・回転は端末の設定に従う
M="$APP/src/main/AndroidManifest.xml"
if ! grep -q 'appCategory' "$M"; then
  perl -0pi -e 's/<application\n/<uses-feature android:glEsVersion="0x00020000" android:required="true" \/>\n    <uses-feature android:name="android.hardware.touchscreen" android:required="false" \/>\n\n    <application\n        android:appCategory="game"\n        android:isGame="true"\n/; s/android:launchMode="singleTask"/android:launchMode="singleTask"\n            android:screenOrientation="fullUser"/' "$M"
fi

# 3) 画面：全画面（端の操作で一時的に出る）・切り欠きまで広げる・遊んでいる間は消灯しない・戻るボタン
J="$APP/src/main/java/$(echo "$ID" | tr . /)"
mkdir -p "$J"
sed "s/__PACKAGE__/$ID/" "$ROOT/scripts/android/MainActivity.java" > "$J/MainActivity.java"

# 4) 版の番号と署名（環境変数があるときだけ）
G="$APP/build.gradle"
if ! grep -q 'PIXSKY_STORE_FILE' "$G"; then
  perl -0pi -e 's/versionCode 1\n/versionCode Integer.parseInt(System.getenv("APP_BUILD") ?: "1")\n/; s/versionName "1.0"/versionName System.getenv("APP_VERSION") ?: "1.0.0"/; s/    buildTypes \{\n        release \{\n/    signingConfigs {\n        release {\n            if (System.getenv("PIXSKY_STORE_FILE")) {\n                storeFile file(System.getenv("PIXSKY_STORE_FILE"))\n                storePassword System.getenv("PIXSKY_STORE_PASSWORD")\n                keyAlias System.getenv("PIXSKY_KEY_ALIAS")\n                keyPassword System.getenv("PIXSKY_KEY_PASSWORD")\n            }\n        }\n    }\n    buildTypes {\n        release {\n            if (System.getenv("PIXSKY_STORE_FILE")) signingConfig signingConfigs.release\n/' "$G"
fi
echo "Android project configured."
