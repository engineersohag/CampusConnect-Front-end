#!/usr/bin/env bash
# Installs an APK on the connected phone or emulator, opens it, and fails when it does not stay open.
set -uo pipefail
app=com.campusconnect.sutro
adb install -r "$1" || exit 1
adb logcat -c
adb shell am start -W -n $app/.MainActivity
sleep 45
pid=$(adb shell pidof $app | tr -d '\r')
echo "== crashes"; adb logcat -d -b crash | tail -60
echo "== app log"; adb logcat -d | grep -E "flutter|AndroidRuntime|$app" | tail -60
adb shell screencap -p /sdcard/s.png && adb pull /sdcard/s.png s.png > /dev/null
if command -v convert > /dev/null; then convert s.png -resize 360x -quality 60 s.jpg; echo "== screen"; base64 -w0 s.jpg; echo; fi
if [ -z "$pid" ]; then echo "::error::The app closed by itself."; exit 1; fi
echo "The app is open (pid $pid)."
