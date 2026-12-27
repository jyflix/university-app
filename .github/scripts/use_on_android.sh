#!/bin/bash
# Runs integration_test/ on the emulator that is running, and records its screen
# into build/recording/. Android stops a recording after three minutes, so the
# next one begins right away.
set -uo pipefail
mkdir -p build/recording

record() {
  local n=1
  while true; do
    adb shell screenrecord --size 720x1600 --bit-rate 3000000 "/sdcard/android_$n.mp4"
    n=$((n + 1))
  done
}
record &
recorder=$!

flutter test integration_test --device-id "$(adb devices | awk 'NR==2 {print $1}')"
result=$?

kill "$recorder"
adb shell pkill -INT screenrecord
sleep 3
for file in $(adb shell ls /sdcard/ | tr -d '\r' | grep '^android_.*mp4$'); do
  adb pull "/sdcard/$file" build/recording/
done
exit $result
