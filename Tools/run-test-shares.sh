#!/bin/bash
# Usage: run-test-shares.sh <make-target> <result-dir> <log-dir> <udid>...
#
# Runs the package tests, already built, as one share per simulator at once: share i of
# split-test-targets.sh runs on the i-th <udid> through `make <make-target> TEST_ACTION=test-without-building`,
# with its result bundle at <result-dir>/share-i.xcresult. Launching each test bundle, not running it,
# takes most of the test time, so two simulators finish sooner than one. Each simulator serves one run,
# since runs on one simulator share its UserDefaults and Documents.
#
# Each share's output goes to <log-dir>/test-output-i.log, and its timestamped raw xcodebuild output to
# <log-dir>/test-i.log (BUILD_TIMING_LOG). Both outputs are printed after both shares finish, so they don't
# interleave. Other make variables, such as TEST_TIMEOUT, which applies to each share, come from the
# environment. Fails if any share fails.
set -euo pipefail

usage="usage: $0 <make-target> <result-dir> <log-dir> <udid>..."
make_target=${1:?$usage}
result_dir=${2:?$usage}
log_dir=${3:?$usage}
shift 3
simulators=("$@")
count=${#simulators[@]}
if ((count == 0)); then
    echo "$usage" >&2
    exit 1
fi

mkdir -p "$result_dir" "$log_dir"
pids=()
for i in "${!simulators[@]}"; do
    targets=$("$(dirname "$0")/split-test-targets.sh" "$count" "$i" | xargs)
    make "$make_target" TEST_ACTION=test-without-building PACKAGE_DESTINATION="id=${simulators[$i]}" \
        TEST_TARGETS="$targets" RESULT_BUNDLE_PATH="$result_dir/share-$i.xcresult" \
        BUILD_TIMING_LOG="$log_dir/test-$i.log" >"$log_dir/test-output-$i.log" 2>&1 &
    pids+=($!)
done

failed=0
for i in "${!pids[@]}"; do
    status=0
    wait "${pids[$i]}" || status=$?
    statuses[i]=$status
    ((status == 0)) || failed=1
done
for i in "${!simulators[@]}"; do
    echo "=== Share $i of $count on ${simulators[$i]}, exit status ${statuses[$i]}"
    cat "$log_dir/test-output-$i.log"
done
exit $failed
