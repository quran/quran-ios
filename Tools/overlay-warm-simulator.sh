#!/bin/bash
# Usage: overlay-warm-simulator.sh <snapshot.tar.zst> <udid>
#
# Replaces the <udid> simulator's data folder with the one in <snapshot.tar.zst>, which warm-simulator.sh
# wrote from the same simulator (same UDID, runtime and device type) on another runner. The simulator
# must be shut down; CI's is never booted before this. On any error it puts the old data folder back.
#
# It extracts next to the old data folder and swaps them by renaming, instead of copying with rsync:
# the simulator relies on extended attributes (such as com.apple.containermanager.identity), which
# rsync -a drops and macOS's openrsync -E fails to copy on long file names.
set -euo pipefail

snapshot=${1:?usage: $0 <snapshot.tar.zst> <udid>}
udid=${2:?usage: $0 <snapshot.tar.zst> <udid>}
state=$(xcrun simctl list devices -j | jq -r --arg udid "$udid" '.devices[][] | select(.udid == $udid) | .state')
if [[ $state != Shutdown ]]; then
    echo "Simulator $udid is ${state:-missing}, not Shutdown" >&2
    exit 1
fi
device=~/Library/Developer/CoreSimulator/Devices/$udid
if [[ ! -d $device/data ]]; then
    echo "Simulator $udid has no data folder at $device/data" >&2
    exit 1
fi

staging=$(mktemp -d "$device/warm-data.XXXXXX")
swapped=false
restore() {
    if ! $swapped && [[ -d $staging/old-data ]]; then
        rm -rf "$device/data"
        mv "$staging/old-data" "$device/data"
    fi
    rm -rf "$staging"
}
trap restore EXIT

zstd -dc "$snapshot" | tar -C "$staging" -xf -
if [[ ! -d $staging/data ]]; then
    echo "$snapshot holds no data folder" >&2
    exit 1
fi
mv "$device/data" "$staging/old-data"
mv "$staging/data" "$device/data"
swapped=true
echo "Laid $(du -sh "$device/data" | cut -f1) of warm data over $udid"
