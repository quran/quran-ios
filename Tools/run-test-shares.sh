#!/bin/bash
# Usage: run-test-shares.sh <make-target> <derived-data-dir> <log-dir> <udid>...
#
# Runs the package tests that build-for-testing built into <derived-data-dir>, as one share per simulator at
# once: share i of split-test-targets.sh runs on the i-th <udid> through
# `make <make-target> TEST_ACTION=test-without-building`, with TEST_TARGETS set to the share's targets and
# RESULT_BUNDLE_PATH to <derived-data-dir>/Logs/Test/share-i.xcresult. Launching each test bundle, not
# running it, takes most of the test time, so two simulators finish sooner than one. Each simulator serves
# one run, since runs on one simulator share its UserDefaults and Documents.
#
# The shares run the newest .xctestrun under <derived-data-dir>/Build/Products, which carries the test
# plan's settings, instead of the scheme: that skips resolving packages and loading the project, which
# took each share about 38 s on CI before its first test.
#
# Each share's output goes to <log-dir>/test-output-i.log, and its timestamped raw xcodebuild output to
# <log-dir>/test-i.log (BUILD_TIMING_LOG). The outputs are printed after every share finishes, so they don't
# interleave. Other make variables, such as TEST_TIMEOUT, which applies to each share, come from the
# environment. Fails if any share fails. INT, TERM and HUP stop every share.
set -euo pipefail

usage="usage: $0 <make-target> <derived-data-dir> <log-dir> <udid>..."
make_target=${1:?$usage}
derived_data=${2:?$usage}
log_dir=${3:?$usage}
shift 3
simulators=("$@")
count=${#simulators[@]}
if ((count == 0)); then
    echo "$usage" >&2
    exit 1
fi

xctestrun=$(ls -t "$derived_data"/Build/Products/*.xctestrun 2>/dev/null | head -n 1 || true)
if [[ -z $xctestrun ]]; then
    echo "No .xctestrun under $derived_data/Build/Products; run build-for-testing first" >&2
    exit 1
fi

shares=()
for i in "${!simulators[@]}"; do
    shares[i]=$("$(dirname "$0")/split-test-targets.sh" "$count" "$i" | xargs)
done

result_dir=$derived_data/Logs/Test
mkdir -p "$result_dir" "$log_dir"
# Each share gets its own process group, so stop every group, xcodebuild's included, on a signal.
set -m
pids=()
trap 'for p in ${pids[@]+"${pids[@]}"}; do kill -TERM -- "-$p" 2>/dev/null || true; done; wait' INT TERM HUP
for i in "${!simulators[@]}"; do
    if [[ -z ${shares[i]} ]]; then
        continue
    fi
    rm -rf "$result_dir/share-$i.xcresult"
    make "$make_target" TEST_ACTION=test-without-building XCTESTRUN="$xctestrun" \
        PACKAGE_DESTINATION="id=${simulators[i]}" TEST_TARGETS="${shares[i]}" \
        RESULT_BUNDLE_PATH="$result_dir/share-$i.xcresult" BUILD_TIMING_LOG="$log_dir/test-$i.log" \
        >"$log_dir/test-output-$i.log" 2>&1 &
    pids[i]=$!
done

failed=0
statuses=()
for i in ${pids[@]+"${!pids[@]}"}; do
    status=0
    wait "${pids[i]}" || status=$?
    statuses[i]=$status
    ((status == 0)) || failed=1
done
for i in "${!simulators[@]}"; do
    if [[ -z ${shares[i]} ]]; then
        echo "=== Share $i of $count on ${simulators[i]}: no test targets, skipped"
        continue
    fi
    echo "=== Share $i of $count on ${simulators[i]}, exit status ${statuses[i]}"
    cat "$log_dir/test-output-$i.log"
done
exit $failed
