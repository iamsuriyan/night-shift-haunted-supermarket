#!/bin/bash
# Build the debug APK, install it on the USB-connected phone, launch it, and print Godot errors.
set -e
cd /home/viper/Desktop/spooky-supermarket
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH=$HOME/.local/share/godot/keystores/debug.keystore GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
godot --headless --import >/dev/null 2>&1 || true
godot --headless --export-debug "Android" build/night_shift.apk 2>&1 | grep -iE "error|fail" || true
adb install -r build/night_shift.apk | tail -1
adb shell am force-stop com.nightshift.hauntedsupermarket
adb logcat -c
adb shell monkey -p com.nightshift.hauntedsupermarket -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 9
echo "pid: $(adb shell pidof com.nightshift.hauntedsupermarket)"
adb logcat -d | grep -iE "godot|USER ERROR|SCRIPT ERROR" | grep -iE "error|fatal" | head -15
