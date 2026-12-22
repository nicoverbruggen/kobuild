#!/usr/bin/env bash
# Build the probes without running any target code.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
sdk=$(cd "$1" && pwd -P)
build=$2
case $(uname -sm) in
    "Darwin arm64") format='Mach-O arm64' ;;
    "Linux aarch64") format='elf64-littleaarch64' ;;
    "Linux x86_64") format='elf64-x86-64' ;;
    *) echo "Unsupported native host" >&2; exit 1 ;;
esac
for tool in "$sdk"/bin/{clang,ld.lld,llvm-ar,llvm-strip,llvm-readelf,llvm-nm} "$sdk"/sysroot/usr/bin/{moc,rcc,uic}; do
    "$sdk/bin/llvm-readobj" --file-headers "$tool" | grep -Fx "Format: $format"
done
for tool in moc rcc uic; do
    "$sdk/sysroot/usr/bin/$tool" --version </dev/null 2>&1 | grep -Fx "$tool 5.2.1"
done
for source in "$sdk"/sysroot/usr/lib/libQt5*.so.5.2.1; do
    "$sdk/bin/llvm-readelf" -d "$source" | awk -F'[][]' '/NEEDED/ {print $2}' |
        while read -r name; do
            if [[ ! -e $sdk/sysroot/lib/$name && ! -e $sdk/sysroot/usr/lib/$name ]]; then
                echo "Missing dependency of $source: $name" >&2
                exit 1
            fi
        done
done
cmake -S "$here/check" -B "$build" -G Ninja --toolchain "$sdk/toolchain.cmake" -DCMAKE_BUILD_TYPE=Release
cmake --build "$build" --target c-probe cxx-probe
readelf=$sdk/bin/llvm-readelf
"$readelf" -l "$build/c-probe" | grep -F '/lib/ld-linux-armhf.so.3'
cmake --build "$build" --target qt-probe
"$sdk/bin/llvm-readobj" -A "$build/CMakeFiles/cxx-probe.dir/probe.cpp.o" | grep -F 'AAPCS VFP'
bash "$here/check-elf.sh" "$sdk" "$build"/{c-probe,libcxx-probe.so,libqt-probe.so}
"$readelf" -d "$build/libqt-probe.so" | grep -F libQt5Widgets.so.5
