#!/bin/bash
# $1 is a name for the folder
mkdir -p shots/dark shots/settings
adb shell wm size 720x1600; adb shell wm density 280
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton
sleep 5
state() { echo "STATE $1 $(adb shell dumpsys window displays | tr -d '\r' | grep -iE 'mLastAppearance|mLastBehavior|mLastStatusBarAppearance' | tr '\n' ' ')"; adb shell dumpsys window windows | tr -d '\r' | grep -A40 "edu.gulmohar.campus/" | grep -iE "apr=|appearance|navigationBar" | head -4 | sed 's/^/STATE   /'; }
# Android's own settings in the dark, to compare.
adb shell cmd uimode night yes
adb shell am start -a android.settings.SETTINGS > /dev/null
sleep 8; state settings; adb exec-out screencap -p > shots/settings/a.png
adb shell am force-stop com.android.settings
adb shell cmd uimode night no
adb shell input keyevent HOME; sleep 2
(until [ -f done ]; do
   if adb shell pidof edu.gulmohar.campus > /dev/null 2>&1; then
     adb exec-out screencap -p > "shots/dark/$(date +%s).png"; state app
   fi
   sleep 3
 done) &
flutter test integration_test/dark_test.dart --no-enable-impeller --device-id emulator-5554
echo "RESULT $?"
touch done; sleep 5
true
