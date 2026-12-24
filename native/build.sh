#!/usr/bin/env bash
# Run in a Kobalt OSS checkout with a prepared target and matching font table.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
target=${1:?Expected target}
KOBUILD_ARM_SDK=$(cd "${2:?Expected ARM compiler directory}" && pwd -P)
export KOBUILD_ARM_SDK
sdk=$(cd "${3:?Expected device SDK root}/$target" && pwd -P)
export PATH="$KOBUILD_ARM_SDK/bin:$PATH"
source "$here/source.sh" "$target"
read -r CROSS_TC abi < "$sdk/target"
export CROSS_TC
export QT_HOST_PATH="$sdk/host"
export PKG_CONFIG_SYSROOT_DIR="$sdk/sysroot"
export PKG_CONFIG_LIBDIR="$sdk/sysroot/usr/lib/pkgconfig"
unset PKG_CONFIG_PATH
case $target in
    qt6) product=kobo; type=RelWithDebInfo
        options+=(-DKOBALT_QT_MAJOR=6 -DKOBALT_BUILD_TESTS=OFF -DKOBALT_VERBOSE_DIAGNOSTICS=ON
            '-DCMAKE_C_COMPILER_LAUNCHER=env;KOBUILD_KOBO=1'
            '-DCMAKE_CXX_COMPILER_LAUNCHER=env;KOBUILD_KOBO=1'
            -DKOBALT_KOBO_NM="$KOBUILD_ARM_SDK/bin/llvm-nm") ;;
    kindle|kindle-softfp) product=kindle; type=Release
        options+=(-DCMAKE_INSTALL_PREFIX="$out/package/kobalt") ;;
    pocketbook|pocketbook-armhf) product=pocketbook; type=Release
        # Match the pinned Linux SDKs even when the host installs modules as 0755.
        options+=(-DCMAKE_INSTALL_PREFIX="$out/package" -DCMAKE_INSTALL_SO_NO_EXE=ON) ;;
    *) echo "Unknown device target: $target" >&2; exit 2 ;;
esac
case $target in
    pocketbook-armhf)
        # The universal ZIP keeps hard-float libraries in lib-armhf. The
        # default reader RPATH would point at its soft-float sibling.
        options+=(-DCMAKE_SKIP_RPATH=ON -DZLIB_ROOT="$sdk/runtime") ;;
    kindle|kindle-softfp|pocketbook)
        # Match the GNU linker's DT_RPATH lookup for indirect dependencies.
        options+=(-DCMAKE_EXE_LINKER_FLAGS=-Wl,--disable-new-dtags) ;;
esac
cache=$(cmake -P dependencies/cache.cmake)
if [[ $product == kobo && -n ${KOBUILD_KOBO_TEST:-} ]]; then
    options+=(-DKOBALT_BUILD_TESTS=ON -DKOBALT_QEMU="$KOBUILD_KOBO_TEST")
fi
maps="-ffile-prefix-map=$PWD=. -ffile-prefix-map=$cache=dependencies -ffile-prefix-map=$sdk=sdk -ffile-prefix-map=$KOBUILD_ARM_SDK=llvm"
cmake -S . -B "$out" -G Ninja --toolchain "$sdk/toolchain.cmake" \
    -DKOBALT_TARGET="$product" -DCMAKE_BUILD_TYPE="$type" -DQT_HOST_PATH="$QT_HOST_PATH" \
    -DCMAKE_C_FLAGS="$maps" -DCMAKE_CXX_FLAGS="$maps" \
    -DKOBALT_SDK_ID="$(cat "$KOBUILD_ARM_SDK/sdk-id")-$(cat "$sdk/sdk-id")-$(cat "$sdk/host/sdk-id")" "${options[@]}"
if [[ $product == kobo ]]; then
    if [[ -n ${KOBUILD_KOBO_TEST:-} ]]; then
        exec "$KOBUILD_KOBO_TEST" --build "$out"
    fi
    cmake --build "$out" --target check-package
    bash "$here/check-kobo.sh" "$out" "$sdk"
    exit
fi
cmake --build "$out"
cmake --install "$out"
cmake -DBUILD="$out" -DSDK="$sdk" -DTARGET="$target" -Dproduct="$product" -P "$here/package.cmake"
# Kobalt's own programs and the bundled libraries, under any name.
while IFS= read -r file; do
    if [[ $(LC_ALL=C head -c 4 "$file" | od -An -tx1 | tr -d ' ') == 7f454c46 ]]; then
        bash "$here/check-relocations.sh" "$KOBUILD_ARM_SDK/bin/llvm-readelf" "$file"
    fi
done < <(find "$out/package" -type f)
if [[ $product == kindle ]]; then
    bash "$here/check-kindle.sh" "$out/package/kobalt" "$sdk"
fi
