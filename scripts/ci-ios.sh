#!/bin/bash
# GitHub Actions：iPhone のシミュレータで起動して写真を撮る
mkdir -p shots
echo '--- privacy manifests'; find build/Build/Products/Debug-iphonesimulator/App.app -name '*.xcprivacy' | while read -r f; do plutil -lint "$f"; done
ID="$(node -p "require('./capacitor.config.json').appId")"
DEV="$(xcrun simctl list devices available -j | node -e 'const d=JSON.parse(require("fs").readFileSync(0));let r="";for(const k in d.devices)if(/iOS/.test(k))for(const x of d.devices[k])if(/^iPhone .*Pro Max/.test(x.name)||(!r&&/^iPhone/.test(x.name)))r=x.udid;console.log(r)')"
xcrun simctl boot "$DEV"; xcrun simctl bootstatus "$DEV"
xcrun simctl install "$DEV" build/Build/Products/Debug-iphonesimulator/App.app
xcrun simctl launch "$DEV" "$ID"
sleep 5; xcrun simctl io "$DEV" screenshot shots/i1_boot.png
sleep 60; xcrun simctl io "$DEV" screenshot shots/i2.png
xcrun simctl spawn "$DEV" launchctl list | grep "$ID" > shots/alive.txt || echo dead > shots/alive.txt
bash scripts/ci-print.sh
