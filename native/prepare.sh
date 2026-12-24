#!/usr/bin/env bash
# Prepare one target. Share the Qt 6.8.3 generators between the reader SDKs.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
case $(uname -sm) in
    "Darwin arm64"|"Linux aarch64"|"Linux x86_64") ;;
    *) echo "Use a native Apple Silicon Mac or x86-64/ARM64 Linux host" >&2; exit 1 ;;
esac
target=${1:?Expected qt6, kindle, kindle-softfp, pocketbook or pocketbook-armhf}
work=${2:?Expected work directory}
dest=${3:?Expected installation root}
arm=$(cd "${4:?Expected ARM compiler directory}" && pwd -P)
test -x "$arm/bin/llvm-strip"
mkdir -p "$work" "$dest"
work=$(cd "$work" && pwd -P)
dest=$(cd "$dest" && pwd -P)
image=$(bash "$here/input.sh" image "$target")
triple=$(bash "$here/input.sh" triple "$target")
version=6.8.3
if [[ $target == qt6 ]]; then version=6.5.2; fi
if [[ ! -d $dest/tools-$version ]]; then
    bash "$here/host.sh" "$work" "$version" "$dest/tools-$version"
fi
sdk=$dest/$target
if [[ -e $sdk ]]; then echo "Choose a fresh SDK directory: $sdk" >&2; exit 1; fi
tmp=$(mktemp -d "$dest/$target.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
bash "$here/input.sh" stream "$target" | bash "$here/unpack.sh" "$tmp" "$arm/bin/tar"
# PocketBook ships read-only directories. Allow deduplication and cleanup
# without changing the modes of libraries that go into the final ZIP.
find "$tmp" -type d -exec chmod u+rwx {} +
chmod u+w "$tmp/gcc/libgcc.a"
case $triple in *hf) abi=hard ;; *) abi=softfp ;; esac
if [[ $target == qt6 ]]; then
    # Qt 6.5 hides metatype descriptors only under Clang. Nickel looks them
    # up by their exported name. Match the visibility of the pinned GCC kit.
    header=$tmp/qt/include/QtCore/qmetatype.h
    test "$(grep -cFx '#  pragma GCC visibility push(hidden)' "$header")" = 1
    sed 's/^#  pragma GCC visibility push(hidden)$/#  pragma GCC visibility push(default) \/\/ kobuild: match GCC metatype exports/' \
        "$header" > "$header.new"
    mv "$header.new" "$header"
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
echo "$image" > "$tmp/target-image"
mkdir -p "$tmp/bin"
install -m 755 "$here/compiler" "$tmp/bin/cc"
ln -s cc "$tmp/bin/c++"
ln -s cc "$tmp/bin/$triple-g++"
install -m 755 "$here/readelf" "$tmp/bin/$triple-readelf"
mkdir "$tmp/$triple"
ln -s ../sysroot "$tmp/$triple/sysroot"
ln -s "../tools-$version" "$tmp/host"
cp "$here/toolchain.cmake" "$tmp/"
if [[ $target == qt6 ]]; then
    # Auto-import is disabled because the slim SDK omits other SQL drivers.
    # Load the real SQLite target after Qt6::Sql has been defined.
    echo 'include("${CMAKE_CURRENT_LIST_DIR}/Qt6QSQLiteDriverPluginConfig.cmake")' >> "$tmp/qt/lib/cmake/Qt6Sql/Qt6SqlPlugins.cmake"
    # Test the object file before linking. A hidden descriptor cannot be
    # found by dlsym even when the executable exports all its other symbols.
    KOBUILD_ARM_SDK="$arm" "$tmp/bin/c++" -std=c++17 -fPIC -I"$tmp/qt/include" \
        -c -x c++ - -o "$tmp/metatype.o" <<'EOF'
#include <QtCore/qmetatype.h>
struct Probe { int value; };
const void *descriptor = &QtPrivate::QMetaTypeInterfaceWrapper<Probe>::metaType;
EOF
    "$arm/bin/llvm-readelf" -Ws "$tmp/metatype.o" |
        grep -E 'DEFAULT +[0-9]+ +_ZN9QtPrivate25QMetaTypeInterfaceWrapperI5ProbeE8metaTypeE$'
    unlink "$tmp/metatype.o"
fi
cmake -Droot="$tmp" -P "$here/index.cmake"
mkdir -p "$dest/bin"
install -m 755 "$here"/{build,archive,android,source,check-kindle,check-kobo}.sh "$dest/bin/"
cp "$here"/{package.cmake,android-qt.cmake,android-qt.sha256} "$here/../android/manifest.json" \
    "$here/../nickel-qt5/native/check-relocations.sh" "$dest/bin/"
mv "$tmp" "$sdk"
trap - EXIT
