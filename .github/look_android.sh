#!/bin/bash
mkdir -p shots/walk
if [ "$SHOTS" = 1 ]; then
  (until [ -f done ]; do
     if adb shell pidof edu.gulmohar.campus > /dev/null 2>&1; then
       adb exec-out screencap -p > "shots/walk/$(date +%s).png"
     fi
     sleep 4
   done) &
fi
(while [ ! -f done ]; do echo "ALIVE $(adb get-state 2>&1) app $(adb shell pidof edu.gulmohar.campus 2>&1)"; sleep 15; done) &
if [ "$RECORD" = 1 ]; then
  bash .github/scripts/use_on_android.sh
else
  adb shell wm size 720x1600; adb shell wm density 280
  flutter test integration_test $FLAGS --device-id emulator-5554
fi
echo "RESULT $?"
touch done; sleep 5
ls -la /tmp/android-runner/ 2> /dev/null
true
