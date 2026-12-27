#!/bin/bash
# Runs integration_test/ on the emulator that is running, and records its screen
# into build/recording/.
set -uo pipefail
app=edu.gulmohar.campus
mkdir -p build/recording

# It has no graphics card. With fewer pixels it can keep up.
adb shell wm size 720x1600
adb shell wm density 280

# Building takes minutes in which nothing moves, so the camera waits for the app.
# Android ends a recording after three minutes, and the next one begins at once.
record() {
  until adb shell pidof "$app" > /dev/null; do sleep 1; done
  local n=1
  while adb shell pidof "$app" > /dev/null; do
    adb shell screenrecord --size 720x1600 --bit-rate 2000000 "/sdcard/android_$n.mp4"
    n=$((n + 1))
  done
}
record &
recorder=$!

flutter test integration_test --device-id "$(adb devices | awk 'NR==2 {print $1}')"
result=$?

kill "$recorder" 2> /dev/null
# An interrupt makes the camera finish its file.
adb shell pkill -INT screenrecord
sleep 3
for file in $(adb shell ls /sdcard/ | tr -d '\r' | grep '^android_.*mp4$'); do
  adb pull "/sdcard/$file" build/recording/
done
if ! adb get-state > /dev/null 2>&1; then
  echo "The emulator is gone. This is how much memory there is, and what had to stop for lack of it:"
  free -m
  sudo dmesg | grep -i "killed process" | tail -3
fi
exit $result
