#!/bin/bash
# Usage: stop-watch-companion-jobs.sh <udid>
#
# Stops the Apple Watch companion launchd jobs in the booted <udid> simulator. CoreSimulator re-enables
# them at every boot, so simulator-disabled-jobs.txt can't keep them from starting, and they kept a fresh
# simulator busy for minutes after its boot: locally, booting them out right after `simctl bootstatus`
# cut the simulator's CPU time over the next 90 s from 67 s to 26 s. Nothing the package tests use needs
# them. Best effort: a job that isn't running, or a label a new runtime dropped, is skipped. The jobs
# come back at the simulator's next boot.
set -uo pipefail

udid=${1:?usage: $0 <udid>}
labels=(
    addressbooksyncd appconduitd brook.brookcompaniond bulletindistributord companionappd
    companionfindlocallyd companionmessagesd eventkitsyncd nanoappregistryd nanomapscd nanonewscd
    nanosystemsettingsd NPKCompanionAgent pairedsyncd pairedunlockd schooltimed security.otpaird
)
# One simctl spawn per job; together they take seconds, so run them at once.
for label in "${labels[@]}"; do
    xcrun simctl spawn "$udid" launchctl bootout "user/foreground/com.apple.$label" >/dev/null 2>&1 &
done
wait
echo "Stopped the Watch companion jobs in $udid"
