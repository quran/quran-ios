#!/bin/bash
# Usage: disable-simulator-jobs.sh <udid> [list]
#
# Disables the launchd jobs in [list] (default: simulator-disabled-jobs.txt next to this script) for the
# <udid> simulator, so its boots never start them. Run it before the simulator boots: launchd_sim reads
# /private/var/tmp/com.apple.CoreSimulator.SimDevice.<udid>/disabled.plist, the file `launchctl disable`
# writes inside a simulator, only when it starts. The file sits outside the device's data folder and
# stays until the folder is deleted.
#
# That path and format are private and undocumented. If a future CoreSimulator moves or ignores the
# file, or renames a job, the list just stops helping. A new runtime could also need a listed job to
# finish booting, as it needed nanoregistryd; CI's 10-minute limit on waiting for the boot bounds that.
set -euo pipefail

udid=${1:?usage: $0 <udid> [list]}
list=${2:-"$(dirname "$0")/simulator-disabled-jobs.txt"}

state=$(xcrun simctl list devices -j | jq -r --arg udid "$udid" '.devices[][] | select(.udid == $udid) | .state')
if [[ -z $state ]]; then
    echo "No simulator with UDID $udid" >&2
    exit 1
fi
if [[ $state != Shutdown ]]; then
    echo "Simulator $udid is $state; disable its jobs before it boots, since launchd reads them at boot" >&2
    exit 1
fi

labels=$(sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$list")
if [[ -z $labels ]]; then
    echo "No launchd labels in $list, only comments or blank lines" >&2
    exit 1
fi
if grep -v -E '^[A-Za-z0-9._-]+$' <<<"$labels" >&2; then
    echo "Invalid launchd labels above in $list" >&2
    exit 1
fi

dir=/private/var/tmp/com.apple.CoreSimulator.SimDevice.$udid
mkdir -p "$dir"
chmod 700 "$dir"
{
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
    echo '<plist version="1.0"><dict>'
    while read -r label; do
        echo "<key>$label</key><true/>"
    done <<<"$labels"
    echo '</dict></plist>'
} >"$dir/disabled.plist"
plutil -lint -s "$dir/disabled.plist"
echo "Disabled $(wc -l <<<"$labels" | tr -d ' ') launchd jobs in $dir/disabled.plist"
