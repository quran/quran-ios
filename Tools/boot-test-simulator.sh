#!/bin/bash
# Usage: boot-test-simulator.sh [--disable-background-jobs] [--new <new-name>] <device-name>
#
# Starts booting the <device-name> simulator of the newest iOS runtime, the one the Makefile's
# `name=<device-name>,OS=latest` destination picks, and prints its UDID without waiting for the boot.
#
# --disable-background-jobs first runs disable-simulator-jobs.sh, which keeps the simulator's background
# services (posters, widgets, asset downloads and more) from ever starting. It fails if the simulator is
# already booted, and the jobs stay disabled for the simulator's later boots.
#
# --new <new-name> creates a simulator named <new-name> with that device's type and runtime, and boots it
# instead, such as a second simulator for a concurrent test run. A new simulator has no disabled jobs, so
# pass --disable-background-jobs too. Each call creates another simulator.
#
# CI disables the background jobs and boots its two simulators while building, then waits for the boots
# before testing: a test runner launched during a boot can hang before it connects to xcodebuild. Without
# the disabled jobs, a first boot kept a small runner's CPUs busy for minutes and starved a build running
# beside it.
set -euo pipefail

usage="usage: $0 [--disable-background-jobs] [--new <new-name>] <device-name>"
disable_jobs=false
new_name=
while (($# > 1)); do
    case $1 in
    --disable-background-jobs)
        disable_jobs=true
        shift
        ;;
    --new)
        new_name=$2
        if [[ -z $new_name || $new_name == --* ]]; then
            echo "$usage" >&2
            exit 1
        fi
        shift 2
        ;;
    *) break ;;
    esac
done
name=${1:?$usage}
if (($# != 1)) || [[ $name == --* ]]; then
    echo "$usage" >&2
    exit 1
fi
read -r udid runtime device_type <<<"$(xcrun simctl list devices available -j | jq -r --arg name "$name" '
    .devices
    | to_entries
    | map(select(.key | test("SimRuntime\\.iOS-")))
    | map({
        runtime: .key,
        version: (.key | capture("iOS-(?<v>[0-9-]+)$").v | split("-") | map(tonumber)),
        devices: (.value | map(select(.name == $name)))
    })
    | map(select(.devices | length > 0))
    | sort_by(.version)
    | last // empty
    | "\(.devices[0].udid) \(.runtime) \(.devices[0].deviceTypeIdentifier)"')"
if [[ -z $udid ]]; then
    echo "No available $name simulator" >&2
    exit 1
fi
if [[ -n $new_name ]]; then
    udid=$(xcrun simctl create "$new_name" "$device_type" "$runtime")
fi

if $disable_jobs; then
    "$(dirname "$0")/disable-simulator-jobs.sh" "$udid" >&2
fi

# Without --disable-background-jobs, booting an already booted simulator fails, which is fine here; with
# it, disable-simulator-jobs.sh has already refused an already booted simulator.
xcrun simctl boot "$udid" >&2 || true
echo "$udid"
