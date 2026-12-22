#!/usr/bin/env bash
# Prepare one target. Share the Qt 6.8.3 generators between the reader SDKs.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
case $(uname -sm) in
    "Darwin arm64") platform=linux/arm64 ;;
    "Linux x86_64") platform=linux/amd64 ;;
    *) echo "Use a native Apple Silicon Mac or x86-64 Linux host" >&2; exit 1 ;;
esac
target=${1:?Expected qt6, kindle, kindle-softfp, pocketbook or pocketbook-armhf}
work=${2:?Expected work directory}
dest=${3:?Expected installation root}
arm=$(cd "${4:?Expected native Qt 5 SDK}" && pwd -P)
test -x "$arm/bin/llvm-strip"
mkdir -p "$work" "$dest"
work=$(cd "$work" && pwd -P)
dest=$(cd "$dest" && pwd -P)
kindle=58a7e2d54140e69d58a114d1324fe3a26a74ca57d6f85220a09316bb1d83ac28
version=6.8.3
host=$kindle
case "$target" in
    qt6)
        digest=0e9ff2d3afe09f963031204e53184bcafeeac5e0a47deb157b192db1438d557c
        host=$digest
        version=6.5.2
        triple=arm-linux-gnueabihf ;;
    kindle) digest=$kindle; triple=arm-kindlehf-linux-gnueabihf ;;
    kindle-softfp)
        digest=85ede67cbf031cce4d4136686e6cc58da0f18cf1574398a81508fd6097fde3f7
        triple=arm-kindlepw2-linux-gnueabi ;;
    pocketbook)
        digest=ded85e48137d016c1ef0b4eb1249c4ff4abada5ede51af62ba31e1f9e511fa2a
        triple=arm-pocketbook-linux-gnueabi ;;
    pocketbook-armhf)
        digest=6481a4586bda5e09cef200998d2b6729124b7c3b3617e29471c42392ebee109a
        triple=arm-buildroot-linux-gnueabihf ;;
    *) echo "Unsupported target: $target" >&2; exit 2 ;;
esac
image=ghcr.io/nicoverbruggen/kobuild@sha256:
if [[ $target != qt6 ]]; then platform=linux/amd64; fi
if [[ ! -d $dest/tools-$version ]]; then
    bash "$here/host.sh" "$work" "$version" "$dest/tools-$version" "$image$host"
fi
sdk=$dest/$target
if [[ -e $sdk ]]; then echo "Choose a fresh SDK directory: $sdk" >&2; exit 1; fi
tmp=$(mktemp -d "$dest/$target.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
docker run --rm --pull=missing --platform "$platform" --read-only --network none -i "$image$digest" \
    bash -s -- "$target" "$triple" < "$here/extract.sh" | tar -xf - -C "$tmp"
case $triple in *hf) abi=hard ;; *) abi=softfp ;; esac
if [[ $target == qt6 ]]; then
    cd "$tmp/sysroot/usr/lib"
    unlink libz.so
    ln -s libz.so.1 libz.so
    ln -s libgcc_s.so.1 libgcc_s.so
    ln -s libstdc++.so.6 libstdc++.so
    mkdir "../$triple"
    ln -s ../lib "../$triple/lib"
    cd "$tmp"
fi
if [[ ! -d $tmp/sysroot/lib ]]; then ln -s usr/lib "$tmp/sysroot/lib"; fi
"$arm/bin/llvm-strip" --strip-debug "$tmp/gcc/libgcc.a"
echo "$triple $abi" > "$tmp/target"
echo "$image$digest" > "$tmp/target-image"
mkdir -p "$tmp/bin"
install -m 755 "$here/compiler" "$tmp/bin/cc"
ln -s cc "$tmp/bin/c++"
ln -s cc "$tmp/bin/$triple-g++"
install -m 755 "$here/readelf" "$tmp/bin/$triple-readelf"
mkdir "$tmp/$triple"
ln -s ../sysroot "$tmp/$triple/sysroot"
ln -s "../tools-$version" "$tmp/host"
cp "$here/toolchain.cmake" "$tmp/"
cmake -Droot="$tmp" -P "$here/index.cmake"
mkdir -p "$dest/bin"
install -m 755 "$here"/{build,archive,android,source,check-kindle,check-kobo}.sh "$dest/bin/"
cp "$here/package.cmake" "$dest/bin/"
mv "$tmp" "$sdk"
trap - EXIT
