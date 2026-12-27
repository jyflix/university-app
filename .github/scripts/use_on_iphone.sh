#!/bin/bash
# Starts the newest iPhone simulator, runs integration_test/ on it, and records
# its screen into build/recording/.
set -uo pipefail
mkdir -p build/recording

device=$(xcrun simctl list devices available --json |
  jq -r '[.devices | to_entries[] | select(.key | contains("iOS")) | .value[] | select(.name | startswith("iPhone"))] | last | .udid')
xcrun simctl list devices available | grep "$device"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b

xcrun simctl io "$device" recordVideo --codec=h264 --force build/recording/iphone.mp4 &
recorder=$!

flutter test integration_test --device-id "$device"
result=$?

kill -INT "$recorder"
wait "$recorder"
exit $result
