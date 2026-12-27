#!/bin/bash
mkdir -p shots/dark
adb shell wm size 720x1600; adb shell wm density 280
(until [ -f done ]; do
   if adb shell pidof edu.gulmohar.campus > /dev/null 2>&1; then
     adb exec-out screencap -p > "shots/dark/$(date +%s).png"
   fi
   sleep 2
 done) &
flutter test integration_test/dark_test.dart --no-enable-impeller --device-id emulator-5554
echo "RESULT $?"
touch done; sleep 4
true
