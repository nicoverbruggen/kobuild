#!/usr/bin/env bash
# Run from the Kobalt OSS root with a prepared SDK and matching font table.
# bash kobalt.sh SDK [OUTPUT] [FONT_TABLE]
set -euo pipefail
sdk=$(cd "$1" && pwd -P)
out=${2:-build/kobo-qt5-native}
table=${3:-build/font-metadata/bundled_font_data.inc}
if [[ ! -s $table || ! -f cmake/kobo/package.cmake ]]; then
    echo "Expected a Kobalt checkout and its generated bundled_font_data.inc" >&2
    exit 1
fi
export PATH="$sdk/bin:$PATH"
mkdir -p "$out"
if [[ -f build/font-metadata/bundled_font_data.inc ]]; then
    cmp "$table" build/font-metadata/bundled_font_data.inc
fi
cmake -E copy_if_different "$table" "$out/bundled_font_data.inc"
out=$(cd "$out" && pwd -P)
info=$(cmake -P cmake/source-info.cmake)
read -r commit modified KOBALT_RESOLVED_VERSION <<< "$info"
KOBALT_BUILD_NUMBER=$(cmake -DPRINT_BUILD_NUMBER=ON -P cmake/source-info.cmake)
export KOBALT_BUILD_NUMBER KOBALT_RESOLVED_VERSION
cache=$(cmake -P dependencies/cache.cmake)
identity=$(cat "$sdk/sdk-id")
if [[ -f $sdk/../host/sdk-id && -f $sdk/../tools-5.2.1/sdk-id ]]; then
    identity="$(cat "$sdk/../host/sdk-id")-$identity-$(cat "$sdk/../tools-5.2.1/sdk-id")"
fi
# Assertions and diagnostic messages can contain __FILE__ even after strip.
maps="-ffile-prefix-map=$PWD=. -ffile-prefix-map=$cache=dependencies -ffile-prefix-map=$sdk=sdk"

# Nested CMake projects receive CMAKE_TOOLCHAIN_FILE but do not inherit
# KOBALT_KOBO_QT5_TOOLCHAIN. Give them the prepared file directly.
tests=OFF
if [[ -n ${KOBUILD_KOBO_TEST:-} ]]; then tests=ON; fi
cmake -S . -B "$out" -G Ninja --toolchain "$sdk/toolchain.cmake" \
    -DKOBALT_TARGET=kobo -DKOBALT_QT_MAJOR=5 -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DKOBALT_BUILD_TESTS="$tests" -DKOBALT_VERBOSE_DIAGNOSTICS=ON \
    ${KOBUILD_KOBO_TEST:+"-DKOBALT_QEMU=$KOBUILD_KOBO_TEST"} \
    -DCMAKE_C_FLAGS="$maps" -DCMAKE_CXX_FLAGS="$maps" \
    '-DCMAKE_C_COMPILER_LAUNCHER=env;KOBUILD_KOBALT=1' \
    '-DCMAKE_CXX_COMPILER_LAUNCHER=env;KOBUILD_KOBALT=1' \
    -DKOBALT_COMMIT="$commit" -DKOBALT_COMMIT_MODIFIED="$modified" \
    -DKOBALT_BUILD_NUMBER="$KOBALT_BUILD_NUMBER" -DKOBALT_SDK_ID="$identity" \
    -DKOBALT_DEPENDENCY_JOBS="${KOBALT_DEPENDENCY_JOBS:-2}" \
    -DKOBALT_KOBO_NM="$sdk/bin/llvm-nm"
if [[ $tests == ON ]]; then exec "$KOBUILD_KOBO_TEST" --build "$out"; fi
cmake --build "$out" --target check-package
tmp=$(mktemp -d "$out/check-zip.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
reader=.adds/kobalt/releases/current/package/libraries/kobalt.so
bootstrap=usr/local/Kobo/imageformats/libkobalt.so
(cd "$tmp"
 cmake -E tar xf "$out/Kobalt-nickel-qt5-diagnostic.zip" .kobo/KoboRoot.tgz "$reader"
 tar -xzf .kobo/KoboRoot.tgz "$bootstrap")
bash "$(dirname "$0")/check-elf.sh" "$sdk" "$tmp/$bootstrap" "$tmp/$reader"
if LC_ALL=C grep -aFq -e "$PWD/" -e "$cache/" -e "$sdk/" "$tmp/$bootstrap" "$tmp/$reader"; then
    echo "Host path found in Kobalt binaries" >&2
    exit 1
fi
