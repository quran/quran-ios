#!/bin/bash
# Usage: boot-test-simulator.sh [--disable-background-jobs] <device-name>
#
# Starts booting the <device-name> simulator of the newest iOS runtime, the one the Makefile's
# `name=<device-name>,OS=latest` destination picks, and prints its UDID without waiting for the boot.
#
# --disable-background-jobs first runs disable-simulator-jobs.sh, which keeps the simulator's background
# services (posters, widgets, asset downloads and more) from ever starting. It fails if the simulator is
# already booted, and the jobs stay disabled for the simulator's later boots.
#
# CI disables the background jobs and boots it while building, then waits for the boot before testing:
# a test runner launched during the boot can hang before it connects to xcodebuild. Without the disabled
# jobs, the first boot kept a small runner's CPUs busy for minutes and starved a build running beside it.
set -euo pipefail

disable_jobs=false
if [[ ${1-} == --disable-background-jobs ]]; then
    disable_jobs=true
    shift
fi
name=${1:?usage: $0 [--disable-background-jobs] <device-name>}
udid=$(xcrun simctl list devices available -j | jq -r --arg name "$name" '
    .devices
    | to_entries
    | map(select(.key | test("SimRuntime\\.iOS-")))
    | map({
        version: (.key | capture("iOS-(?<v>[0-9-]+)$").v | split("-") | map(tonumber)),
        devices: (.value | map(select(.name == $name)))
    })
    | map(select(.devices | length > 0))
    | sort_by(.version)
    | last
    | .devices[0].udid // empty')
if [[ -z $udid ]]; then
    echo "No available $name simulator" >&2
    exit 1
fi

if $disable_jobs; then
    "$(dirname "$0")/disable-simulator-jobs.sh" "$udid" >&2
fi

# Without --disable-background-jobs, booting an already booted simulator fails, which is fine here; with
# it, disable-simulator-jobs.sh has already refused an already booted simulator.
xcrun simctl boot "$udid" >&2 || true
echo "$udid"
