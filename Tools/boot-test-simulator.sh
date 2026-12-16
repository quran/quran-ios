#!/bin/bash
# Usage: boot-test-simulator.sh [--no-boot] <device-name>
#
# Finds the <device-name> simulator of the newest iOS runtime, the one the Makefile's
# `name=<device-name>,OS=latest` destination picks, and prints its UDID. Without --no-boot it also starts
# booting it, without waiting for the boot.
#
# CI looks the simulator up with --no-boot, to warm it for the snapshot cache or to lay that snapshot over
# its data before its first boot. The tests boot it after building and wait for the boot: a simulator's
# first boot keeps a small runner's CPUs busy for minutes, which seemed to starve a build running
# meanwhile, and a test runner launched during it can hang before it connects to xcodebuild.
set -euo pipefail

boot=true
if [[ ${1:-} == --no-boot ]]; then
    boot=false
    shift
fi
name=${1:?usage: $0 [--no-boot] <device-name>}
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

if $boot; then
    # Booting an already booted simulator fails, which is fine here.
    xcrun simctl boot "$udid" >&2 || true
fi
echo "$udid"
