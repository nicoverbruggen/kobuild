#!/usr/bin/env bash
# Run after installation and again after moving the installed SDK.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$root/build"
probe=$(mktemp "$root/build/arm-probe.XXXXXX")
trap 'rm -f "$probe"' EXIT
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
    if [[ $target == qt5 ]]; then
        driver=qt5/bin/kobo-c++
    else
        # Exercise the C driver with the system Bash, including macOS 3.2.
        echo '#include <stddef.h>' | /bin/bash "$target/bin/cc" -O2 -x c -fsyntax-only -
    fi
    case "$target" in kindle-softfp|pocketbook) abi=0x5000200 ;; *) abi=0x5000400 ;; esac
    echo "Checking all eight Netfilter header pairs and linking $target"
    # The TTL and HL pairs share include guards, so compile each spelling separately.
    "$driver" -O2 -std=c++17 "$root/native/test-netfilter-targets.cpp" \
        "$root/native/test-netfilter-matches.cpp" -o "$probe"
    host/bin/llvm-readelf -h "$probe" | grep -E "Flags: +$abi$"
done
