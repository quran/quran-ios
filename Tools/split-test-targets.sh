#!/bin/bash
# Usage: split-test-targets.sh <count> <index>
#
# Prints the test targets of share <index> (0-based) of <count>, one per line, from
# QuranEngine-Package.xctestplan. Every target in the plan lands in exactly one share, so a target added to
# the plan joins a share by itself. CI runs each share on its own simulator.
#
# Launching a test bundle costs about as much as 2 s of running tests on CI, and most bundles run for
# well under a second, so each target weighs 2 plus the seconds its tests take, which only matter for the
# few heavy bundles below (measured locally). Heaviest first, each target goes to the lightest share so
# far, with ties going to plan order and the lower share.
set -euo pipefail

heavy_seconds="NoorUITests=27 QuranImageFeatureTests=10 QuranTextKitTests=9 QueuePlayerTests=6 AnnotationsServiceTests=5 QuranTranslationFeatureTests=4"

count=${1:?usage: $0 <count> <index>}
index=${2:?usage: $0 <count> <index>}
if ! [[ $count =~ ^[1-9][0-9]*$ && $index =~ ^[0-9]+$ ]] || ((index >= count)); then
    echo "usage: $0 <count> <index>, with 0 <= index < count" >&2
    exit 1
fi

plan="$(dirname "$0")/../QuranEngine-Package.xctestplan"
jq -r '.testTargets[].target.name' "$plan" |
    awk -v heavy="$heavy_seconds" '
        BEGIN { n = split(heavy, pairs, " "); for (i = 1; i <= n; i++) { split(pairs[i], kv, "="); extra[kv[1]] = kv[2] } }
        { print 2 + extra[$0], NR, $0 }' |
    sort -k1,1nr -k2,2n |
    awk -v count="$count" -v index_="$index" '
        {
            best = 0
            for (s = 1; s < count; s++) if (load[s] < load[best]) best = s
            load[best] += $1
            if (best == index_) print $3
        }'
