#!/bin/bash
# Starts an iPhone simulator, runs integration_test/ on it, and records its
# screen into build/recording/.
set -uo pipefail
app=edu.gulmohar.campus
mkdir -p build/recording

# The newest iPhone Pro with the newest iOS there is, or else any iPhone.
device=$(xcrun simctl list devices available --json | jq -r '
  [.devices | to_entries | map(select(.key | contains("iOS")))
    | sort_by(.key | [scan("[0-9]+") | tonumber])[].value[]
    | select(.name | startswith("iPhone"))]
  | (map(select(.name | test("^iPhone [0-9]+ Pro$"))) | last) // last | .udid')
xcrun simctl list devices available | grep "$device"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b > /dev/null

# Building takes minutes in which nothing moves, so the camera waits for the app.
record() {
  until xcrun simctl spawn "$device" launchctl list | grep -q "$app"; do sleep 1; done
  exec xcrun simctl io "$device" recordVideo --codec=hevc --force build/raw.mov
}
record &
recorder=$!

# Now and then Flutter does not find the app that it has just started, and would
# wait for it forever. So it has twenty minutes, and then a second try.
use() {
  flutter test integration_test --device-id "$device" &
  local tests=$!
  (sleep 1200 && kill "$tests") &
  local clock=$!
  wait "$tests"
  local result=$?
  pkill -P "$clock"
  return $result
}
use
result=$?
if [ $result -eq 143 ]; then
  use
  result=$?
fi

# An interrupt makes the camera finish its file.
kill -INT "$recorder"
for _ in $(seq 20); do
  kill -0 "$recorder" 2> /dev/null || break
  sleep 1
done
kill -KILL "$recorder" 2> /dev/null
# The raw recording has hundreds of megabytes.
avconvert --source build/raw.mov --preset Preset1280x720 --output build/recording/iphone.mov
ls -l build/raw.mov build/recording
exit $result
