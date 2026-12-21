#!/bin/bash
# Usage: link-metal-toolchain.sh <dir>
#
# Links <dir>/Metal.xctoolchain to Xcode's Metal toolchain, for builds run with EXTERNAL_TOOLCHAINS_DIR=<dir>,
# and prints what it did to stderr. The Makefile uses it for package tests only.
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
    echo "link-metal-toolchain: no Metal toolchain found; removed $link" >&2
    exit 0
fi
ln -sfn "$mount/Metal.xctoolchain" "$link"
echo "link-metal-toolchain: linked $link to $mount/Metal.xctoolchain" >&2
