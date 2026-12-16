#!/bin/bash
# Usage: warm-simulator-key.sh <udid>
#
# Prints the Actions cache key of the warm snapshot of the <udid> simulator. On a Mac with macOS build
# 26B131, Xcode build 27B52 and the iOS 27.2 runtime (build 24B8117), for example:
#   sim-warm-v1-26B131-27B52-24B8117-iPhone-17e-115864F5-827E-4C17-A46B-3BD7108F0D44
# Both CI jobs that touch the snapshot call this, so they always agree on it.
#
# A snapshot fits only the simulator software that wrote it and the device it came from (its files hold
# the device's host path), so the key carries the macOS, Xcode and runtime builds, the device type and
# the UDID; a runner image that changes any of them misses and warms a new snapshot. Bump v1 to throw
# every snapshot away.
set -euo pipefail

udid=${1:?usage: $0 <udid>}
device=$(xcrun simctl list devices -j | jq -r --arg udid "$udid" '
    .devices | to_entries[] | .key as $runtime | .value[]
    | select(.udid == $udid) | "\($runtime) \(.deviceTypeIdentifier)"')
if [[ -z $device ]]; then
    echo "No simulator $udid" >&2
    exit 1
fi
read -r runtime device_type <<<"$device"
runtime_build=$(xcrun simctl list runtimes -j | jq -r --arg id "$runtime" '.runtimes[] | select(.identifier == $id) | .buildversion')
macos_build=$(sw_vers -buildVersion)
xcode_build=$(xcodebuild -version | awk '/^Build version/ { print $3 }')
echo "sim-warm-v1-${macos_build:?}-${xcode_build:?}-${runtime_build:?}-${device_type##*.}-$udid"
