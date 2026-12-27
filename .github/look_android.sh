#!/bin/bash
adb shell wm size 720x1600; adb shell wm density 280
adb shell cmd overlay enable com.android.internal.systemui.navbar.threebutton
sleep 4
state() { echo "STATE $1 $(adb shell dumpsys window displays | tr -d '\r' | grep -iE 'mLastAppearance' | tr '\n' ' ')"; }
# The whole phone in the dark, as most people have it who like the dark.
adb shell cmd uimode night yes
mkdir -p shots/dark
(until [ -f done ]; do
   if adb shell pidof edu.gulmohar.campus > /dev/null 2>&1; then
     adb exec-out screencap -p > "shots/dark/$(date +%s).png"; state dark
   fi
   sleep 3
 done) &
flutter test integration_test/dark_test.dart --no-enable-impeller --device-id emulator-5554
echo "RESULT $?"
touch done; sleep 5
# How the app itself starts, in both looks.
flutter build apk --release --target-platform android-x64 > /dev/null
for look in no yes; do
  mkdir -p shots/start_$look
  adb shell cmd uimode night $look
  adb uninstall edu.gulmohar.campus > /dev/null
  adb install build/app/outputs/flutter-apk/app-release.apk > /dev/null
  adb shell input keyevent HOME; sleep 3
  adb shell am start -n edu.gulmohar.campus/.MainActivity > /dev/null &
  for n in $(seq -w 1 24); do adb exec-out screencap -p > shots/start_$look/$n.png; done
  state start_$look
done
true
