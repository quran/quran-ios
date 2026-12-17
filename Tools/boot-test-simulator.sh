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
# CI boots it after building and waits for the boot before testing: a simulator's first boot keeps a
# small runner's CPUs busy for minutes, which seemed to starve a build running meanwhile, and a test
# runner launched during it can hang before it connects to xcodebuild.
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

# Booting an already booted simulator fails, which is fine here.
xcrun simctl boot "$udid" >&2 || true
echo "$udid"
