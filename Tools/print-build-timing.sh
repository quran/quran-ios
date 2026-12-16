#!/bin/bash
# Usage: print-build-timing.sh <log>
#
# Shows where a build's time went, from the Makefile's BUILD_TIMING_LOG, whose lines start with the
# wall-clock time HH:MM:SS.mmm they arrived: its first and last lines, every gap of 10 s or more
# between two lines, and xcodebuild's Build Timing Summary, which xcbeautify drops.
set -euo pipefail

log=${1:?usage: $0 <log>}
if [[ ! -f $log ]]; then
    echo "No build log at $log"
    exit 0
fi

# Lines with text after their timestamp; xcodebuild's output ends with a blank line.
echo "First line: $(awk 'NF > 1 { print substr($0, 1, 300); exit }' "$log")"
echo "Last line:  $(awk 'NF > 1 { last = $0 } END { print substr(last, 1, 300) }' "$log")"

echo
echo "Gaps of 10 s or more between lines:"
awk '
    function seconds(time, parts) { split(time, parts, ":"); return parts[1] * 3600 + parts[2] * 60 + parts[3] }
    $1 !~ /^[0-9][0-9]:[0-9][0-9]:[0-9][0-9]\.[0-9][0-9][0-9]$/ { next }
    {
        now = seconds($1)
        if (previous != "") {
            gap = now - previous
            if (gap < 0) gap += 86400
            if (gap >= 10) {
                printf "%7.1f s\n    %s\n    %s\n", gap, substr(previous_line, 1, 300), substr($0, 1, 300)
                found = 1
            }
        }
        previous = now
        previous_line = $0
    }
    END { if (!found) print "    none" }
' "$log"

echo
sed -E 's/^[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3} //' "$log" | sed -n '/^Build Timing Summary$/,/^\*\* /p' | grep -v '^$' || true
