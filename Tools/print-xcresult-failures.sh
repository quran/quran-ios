#!/bin/bash
# Usage: print-xcresult-failures.sh <derived-data-dir | result-bundle>...
#
# Prints the failures recorded in each given test result bundle, or in the newest one under
# <derived-data-dir>/Logs/Test. xcbeautify's GitHub renderer drops some failures, such as a test that
# exceeded its execution time allowance, so CI calls this after a failed test step to name the failing
# tests.
set -uo pipefail

if (($# == 0)); then
    echo "usage: $0 <derived-data-dir | result-bundle>..." >&2
    exit 1
fi
for path in "$@"; do
    if [[ $path == *.xcresult ]]; then
        bundle=$path
    else
        # Earlier runs leave their bundles here too, so only the newest one is this run's.
        bundle=$(ls -dt "$path"/Logs/Test/*.xcresult 2>/dev/null | head -n 1)
    fi
    if [[ -z $bundle || ! -d $bundle ]]; then
        echo "No result bundle at $path"
        continue
    fi

    summary=$(xcrun xcresulttool get test-results summary --path "$bundle" --compact)
    echo "::group::Summary of $bundle"
    echo "$summary"
    echo "::endgroup::"
    jq -r '.testFailures[]? | "::error title=\(.targetName) \(.testIdentifierString)::\(.testIdentifierString): \(.failureText | gsub("\n"; " "))"' <<<"$summary"
done
