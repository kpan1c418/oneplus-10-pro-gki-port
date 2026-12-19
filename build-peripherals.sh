#!/usr/bin/env bash
set -euo pipefail

die() {
    echo "$*" >&2
    exit 1
}

if [[ $# != 2 ]]; then
    echo "Usage: $0 KERNEL_PLATFORM STOCK_GKI_OUTPUT" >&2
    exit 2
fi
PORT_SOURCE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
platform=$(cd -- "$1" && pwd)
PORT_BASELINE=$(cd -- "$2" && pwd)
common=$platform/common
expected=e0e7c434bc44681d775bec0dfefa8297e76c0d12

for path in "$PORT_SOURCE_DIR" "$platform" "$PORT_BASELINE"; do
    [[ $path != *[[:space:]*?\[]* ]] ||
        die "The OnePlus build scripts cannot handle whitespace or glob characters in $path."
done
[[ "$(git -C "$common" rev-parse HEAD)" == "$expected" ]] ||
    die "Use the OnePlus common kernel commit documented in README.md."
[[ -s $PORT_BASELINE/common/.config && -s $PORT_BASELINE/dist/vmlinux.symvers ]] ||
    die "Stock GKI output is missing common/.config or dist/vmlinux.symvers: $PORT_BASELINE"
if ! git -C "$common" diff HEAD --quiet -- net/mac80211 net/wireless; then
    die "Use OnePlus stock Wi-Fi sources."
fi

patch=$PORT_SOURCE_DIR/btusb-ub500.patch
if ! git -C "$common" apply --reverse --check "$patch" 2>/dev/null; then
    git -C "$common" apply --check "$patch" 2>/dev/null ||
        die "btusb-ub500.patch neither is applied nor applies cleanly to $common."
    git -C "$common" apply "$patch"
    trap 'git -C "$common" apply --reverse "$patch"' EXIT
fi

output=$(mktemp -d "$(dirname -- "$PORT_BASELINE")/oneplus-port.XXXXXXXX")
mkdir "$output/common"
cp "$PORT_BASELINE/common/.config" "$output/common/.config"

PORT_ABI_RELATIVE_PATH=$(realpath --relative-to="$common" "$PORT_SOURCE_DIR/abi_mt7612u")
fragment=$(realpath --relative-to="$platform" "$PORT_SOURCE_DIR/build.config.port")
host_fragment=
[[ -f $platform/build.config.host ]] && host_fragment=build.config.host
export PORT_SOURCE_DIR PORT_BASELINE PORT_ABI_RELATIVE_PATH
cd "$platform"
printf 'Build output: %s\n' "$output"
BUILD_CONFIG=common/build.config.gki.aarch64 \
BUILD_CONFIG_FRAGMENTS="${host_fragment:+$host_fragment }$fragment" \
OUT_DIR="$output" SKIP_MRPROPER=1 LTO=full HERMETIC_TOOLCHAIN=0 \
bash build/build.sh ${JOBS:+-j"$JOBS"}
