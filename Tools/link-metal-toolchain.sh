#!/bin/bash
# Usage: link-metal-toolchain.sh <dir>
#
# Links <dir>/Metal.xctoolchain to Xcode's Metal toolchain, for builds run with EXTERNAL_TOOLCHAINS_DIR=<dir>.
#
# Xcode mounts the Metal toolchain, a downloaded component, at a path that changes on every boot, and builds
# with it: its path goes into every link's environment and into other tasks' command lines, so after a
# reboot, and on CI after every cache restore, every binary relinks. Xcode registers toolchains found
# through EXTERNAL_TOOLCHAINS_DIR before the mounted one, so tasks then see this link's fixed path.
# Without a Metal toolchain, it removes the link and builds use none, as before.
set -euo pipefail

dir=${1:?usage: $0 <dir>}
link="$dir/Metal.xctoolchain"
mkdir -p "$dir"

mount="$(xcrun xcodebuild -showComponent metalToolchain 2>/dev/null | sed -n 's/^Toolchain Search Path: //p' || true)"
if [[ -z $mount || ! -d $mount/Metal.xctoolchain ]]; then
    rm -f "$link"
    exit 0
fi
ln -sfn "$mount/Metal.xctoolchain" "$link"
