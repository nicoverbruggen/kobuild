#!/usr/bin/env bash
# Run from a fresh checkout on the host named by the workflow.
set -euo pipefail
platform=${1:?Expected host platform}
version=${2:?Expected SDK version}
test "$(uname -s)-$(uname -m)" = "$platform"
export KOBUILD_INPUTS="$PWD/build/native-inputs"
(cd "$KOBUILD_INPUTS" && shasum -a 256 -c SHA256SUMS)
python3 -B native/test-release.py

work=$PWD/build/native-ci
mkdir "$work"
parts=$work/components
bash nickel-qt5/native/prepare.sh build/qt5-work "$work/qt5"
bash native/components.sh "$work/qt5" "$parts"
for target in qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
    bash native/prepare.sh "$target" build/device-work "$parts" "$parts/host"
done
python3 -B native/release.py "$parts" "$work/release" "$version"

# Preserve the launcher mode and test the exact tar that will be uploaded.
bundle=$PWD/build/kobuild-$platform.tar
COPYFILE_DISABLE=1 tar -cf "$bundle" -C "$work/release" .
export KOBUILD_RELEASE="$work/unpacked" KOBUILD_HOME="$work/installed"
mkdir "$KOBUILD_RELEASE"
tar -xf "$bundle" -C "$KOBUILD_RELEASE"
(cd "$KOBUILD_RELEASE" && shasum -a 256 -c SHA256SUMS)
"$KOBUILD_RELEASE/kobuild" install kobo kindle pocketbook
bash nickel-qt5/native/check.sh "$KOBUILD_HOME/current/qt5" "$work/check"
cd "$KOBUILD_HOME/current"
for sums in */SHA256SUMS; do
    (cd "${sums%/*}" && shasum -a 256 --quiet -c SHA256SUMS)
done
for version in 5.2.1 6.5.2 6.8.3; do
    for tool in moc rcc uic; do
        "tools-$version/libexec/$tool" --version </dev/null 2>&1 | grep -Fx "$tool $version"
    done
done
export KOBUILD_ARM_SDK="$PWD/host"
for target in qt5 qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
    driver="$target/bin/c++"
    if [[ $target == qt5 ]]; then driver=qt5/bin/kobo-c++; fi
    case "$target" in kindle-softfp|pocketbook) abi=0x5000200 ;; *) abi=0x5000400 ;; esac
    echo "Linking $target"
    # The two Linux headers differ only in case and define different types.
    echo '#include <vector>
#include <linux/netfilter/xt_DSCP.h>
#include <linux/netfilter/xt_dscp.h>
static_assert(sizeof(xt_DSCP_info) > 0 && sizeof(xt_dscp_info) > 0);
int main() { return std::vector<int>().size(); }' |
        "$driver" -O2 -std=c++17 -x c++ - -o "$work/probe"
    host/bin/llvm-readelf -h "$work/probe" | grep -E "Flags: +$abi$"
done
shasum -a 256 "$bundle"
