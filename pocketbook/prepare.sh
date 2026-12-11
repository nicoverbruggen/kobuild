#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
for tool in curl shasum; do
    command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done
target=${1:-pocketbook}
case "$target" in pocketbook|pocketbook-armhf) ;; *) exit 2 ;; esac
cache=build/$target
mkdir -p "$cache"
partial=$(mktemp "$cache/.download.XXXXXX")
trap 'rm -f "$partial"' EXIT
fetch() {
    name=$1 url=$2 hash=$3
    if [ -n "${POCKETBOOK_INPUT_BASE_URL:-}" ]; then
        url=${POCKETBOOK_INPUT_BASE_URL%/}/$name
    fi
    if ! [ -f "$cache/$name" ]; then
        curl -fL --retry 3 "$url" -o "$partial"
        printf '%s  %s\n' "$hash" "$partial" | shasum -a 256 -c -
        mv "$partial" "$cache/$name"
    fi
    (cd "$cache" && printf '%s  %s\n' "$hash" "$name" | shasum -a 256 -c -)
}
if [ "$target" = pocketbook-armhf ]; then
    fetch SDK-RK-6.12.tar.gz https://download.pocketbook-int.com/TestFW/SDK/SDK-RK-6.12.tar.gz b92997a6adb63790562c9116729d620b9fb50cb7d210d0829425702605dc133d
    exit 0
fi
vendor=https://raw.githubusercontent.com/pocketbook/SDK_6.3.0/dd8de463733a2bc0d53d1214b64734586fac427e/SDK-B288/usr/arm-obreey-linux-gnueabi/sysroot/usr/local
fetch pocketbook.tar.zst https://github.com/koreader/koxtoolchain/releases/download/2026.08/pocketbook.tar.zst 3dbd22d7f3f485681ca9e4baef7ed463f540ffeca88fa38ffc51b6d336ec2112
fetch inkview.h "$vendor/include/inkview.h" 26d728cdeaa386d34778c7dbb8c94002054da5b0e70c87359a3da7d7aed8673b
fetch hwconfig.h "$vendor/include/hwconfig.h" 4203be3a6448bdfcb0a5cc47625070999db13fcf905b04857f0704c00d421ed6
fetch libinkview.so "$vendor/lib/libinkview.so" 3a7f2e4fdd3be5cf91d7c380c15f21b692c4ca72d7e140b07af261c99ef88209
fetch inkview-fixtures.tar.gz https://codeload.github.com/koreader/pocketbook-inkview/tar.gz/573e64298c47b1f8e444640d89e80df4b8e2808f fe79c5ae3b80681ed66c8f81cebe18aed5288c8bcf0244e8463ff86192374c85
