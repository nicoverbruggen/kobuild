#!/usr/bin/env bash
# Assemble into a fresh directory so removed components cannot survive a rebuild.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
work=$1
mkdir "$2"
sdk=$(cd "$2" && pwd -P)
link=$3
full=${4:-OFF}
cd "$work"
cmake -Dsource="$work/original" -Dsdk="$sdk" -Dfull="$full" -P "$here/target.cmake"
cmake --install qt-build --prefix "$sdk" --strip
components=(clang lld llvm-ar llvm-objcopy llvm-nm llvm-readobj)
if [[ $link == shared ]]; then components+=(LLVM); fi
if [[ $full == ON ]]; then
    components+=(clang-resource-headers)
else
    components+=(core-resource-headers arm-common-resource-headers arm-resource-headers)
fi
for component in "${components[@]}"; do
    cmake --install llvm-build --prefix "$sdk" --strip --component "$component"
done
if [[ $full != ON ]]; then
    # LLVM 20 puts two includes of ARMv7's arm_neon.h in the AArch64 group.
    cp llvm-build/lib/clang/20/include/{arm_bf16,arm_vector_types}.h "$sdk/lib/clang/20/include/"
fi
cp "$here/toolchain.cmake" "$sdk/"
install -m 755 "$here/compiler" "$sdk/bin/kobo-cc"
install -m 755 "$here"/{kobalt,check-elf,check-relocations}.sh "$sdk/bin/"
install -m 644 "$here/relocations.ld" "$sdk/bin/"
(
    cd "$sdk/bin"
    ln -s kobo-cc kobo-c++
    ln -s llvm-objcopy llvm-strip
    ln -s llvm-ar llvm-ranlib
    ln -s llvm-readobj llvm-readelf
    if [[ ! -e ld.lld ]]; then ln -s lld ld.lld; fi
)
if [[ $full != ON ]]; then
    # Only remove debug info from the SDK copy. Leave Kobo Qt untouched.
    "$sdk/bin/llvm-strip" --strip-debug "$sdk"/sysroot/lib/*-2.19.so "$sdk/sysroot/lib/libgcc_s.so.1"
fi
mkdir -p "$sdk/licenses/"{llvm,qt}
cp "$here/../../NOTICE" "$here/../../LICENSE" "$sdk/licenses/"
# Restore Debian's relative paths for the package copyright links.
cp -R original/nickeltc-common-licenses "$sdk/licenses/common-licenses"
cp -R original/nickeltc-packages "$sdk/licenses/doc"
cp original/nickeltc-package-status "$sdk/licenses/"
# The base image omits manuals and changelogs but keeps aliases to them.
find "$sdk/licenses/doc" -type l | while read -r path; do
    if [[ ! -e $path ]]; then
        case "$path" in
            */copyright|*/COPYING|*/LICENSE) echo "Missing license: $path" >&2; exit 1 ;;
        esac
        unlink "$path"
    fi
done
cp llvm/llvm/LICENSE.TXT "$sdk/licenses/llvm/"
cp qt/LICENSE.{GPL,LGPL} qt/LGPL_EXCEPTION.txt "$sdk/licenses/qt/"
if [[ $(uname) == Darwin ]]; then
    # install -s signs a randomly named temporary file. Its name changes sdk-id.
    install -m 755 tar-build/src/tar "$sdk/bin/tar"
    strip "$sdk/bin/tar"
    cp tar/COPYING "$sdk/licenses/tar-COPYING"
fi
cp original/target-image "$sdk/"
cd "$sdk"
find . -type l | LC_ALL=C sort | while read -r path; do
    target=$(readlink "$path")
    if [[ $target == /* || ! -e $path ]]; then
        echo "Invalid SDK link: $path -> $target" >&2
        exit 1
    fi
    printf '%s -> %s\n' "$path" "$target"
done > links
# Include both host identity and the actual files in the dependency cache key.
find . -type f ! -name SHA256SUMS ! -name sdk-id | LC_ALL=C sort |
    while read -r path; do printf '%s\0' "$path"; done |
    xargs -0 cmake -E sha256sum > SHA256SUMS
echo "$(uname -s)-$(uname -m)-$(cmake -E sha256sum SHA256SUMS | cut -d' ' -f1)" > sdk-id
