#!/bin/bash
# GitHub Actions：仮想の Android で起動して写真を撮る
mkdir -p shots
ID="$(node -p "require('./capacitor.config.json').appId")"
adb install -r android/app/build/outputs/apk/debug/app-debug.apk
adb shell settings put global hidden_api_policy 1 || true
adb logcat -c
adb shell am start -W -n "$ID/.MainActivity"
sleep 4; adb exec-out screencap -p > shots/a1_boot.png
sleep 45; adb exec-out screencap -p > shots/a2.png
# 全画面の案内（Androidが最初に1回だけ出す）を閉じ、画面に触れて先へ進める
adb shell input tap 858 657; sleep 3
for i in 1 2 3 4 5 6; do adb shell input tap 540 1500; sleep 5; done
adb exec-out screencap -p > shots/a3.png
for i in 1 2 3 4 5 6 7 8; do adb shell input tap 540 1500; sleep 6; done
adb exec-out screencap -p > shots/a4.png
# コードネームを決めて、訓練へ
adb shell input tap 540 1394; sleep 25; adb exec-out screencap -p > shots/a5.png
sleep 25; adb exec-out screencap -p > shots/a5b.png
adb shell input keyevent 4; sleep 6; adb exec-out screencap -p > shots/a6_back.png
adb shell pidof "$ID" > shots/pid.txt || echo dead > shots/pid.txt
adb logcat -d | grep -iE "chromium|capacitor|AndroidRuntime|FATAL|Billing" | tail -200 > shots/logcat.txt
bash scripts/ci-print.sh
