#!/bin/bash
# Usage: warm-simulator.sh <udid> <output.tar.zst>
#
# Boots the <udid> simulator, waits until it settles, shuts it down and writes its data folder to
# <output.tar.zst>, which overlay-warm-simulator.sh lays over the same simulator on another runner.
#
# A simulator's first boot sets up wallpapers, widgets, assets, Siri and Health for many minutes; on CI's
# 3-vCPU runner it pushed the load average from ~17 to 300-690 for the whole test step. CI warms the
# image's own test simulator, the same UDID on every runner of the image, because the data holds the
# device's host path, in files and in symlinks.
set -euo pipefail

udid=${1:?usage: $0 <udid> <output.tar.zst>}
output=${2:?usage: $0 <udid> <output.tar.zst>}
cap_minutes=25 max_cpu=25 calm_samples=3

runtime=$(xcrun simctl list devices -j | jq -r --arg udid "$udid" '
    .devices | to_entries[] | select(any(.value[]; .udid == $udid)) | .key')
root=$(xcrun simctl list runtimes -j | jq -r --arg id "${runtime:?No simulator $udid}" '.runtimes[] | select(.identifier == $id) | .runtimeRoot')
device=~/Library/Developer/CoreSimulator/Devices/$udid
trap 'xcrun simctl shutdown "$udid" 2>/dev/null || true' EXIT

xcrun simctl boot "$udid"
perl "$(dirname "$0")/run-with-timeout.pl" 10 xcrun simctl bootstatus "$udid" -b >/dev/null
echo "Booted after ${SECONDS}s; waiting for $calm_samples samples in a row under $max_cpu% simulator CPU"

# The simulator's CPU is the sum over its processes: daemons and extensions run from the runtime root,
# and launchd_sim names the device's folder. This is the only simulator booted. ps's %cpu decays over
# time, so it lags a little.
start=$SECONDS calm=0
while ((calm < calm_samples)); do
    if ((SECONDS - start >= cap_minutes * 60)); then
        echo "::warning::The simulator didn't settle in $cap_minutes minutes; saving its snapshot anyway"
        break
    fi
    cpu=$(ps -Axwwo pcpu=,command= | awk -v root="$root/" -v device="$device/" 'index($0, root) || index($0, device) { sum += $1 } END { print int(sum) }')
    if ((cpu < max_cpu)); then calm=$((calm + 1)); else calm=0; fi
    echo "$((SECONDS - start))s: simulator $cpu% CPU, host load $(sysctl -n vm.loadavg)"
    ((calm >= calm_samples)) || sleep 15
done

xcrun simctl shutdown "$udid"
echo "Shut down; data is $(du -sh "$device/data" | cut -f1)"
tar -C "$device" -cf - data | zstd -T0 -3 -q >"$output"
echo "Wrote $(du -h "$output" | cut -f1) to $output"
