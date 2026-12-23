#!/usr/bin/env bash
# Build the matching Qt generators from the sources in the pinned SDK images.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
work=$1
version=$2
dest=$3
src=$work/qtbase-$version
build=$work/host-$version
if [[ ! -d $src ]]; then
    tmp=$(mktemp -d "$work/source.XXXXXX")
    trap 'rm -rf "$tmp"' EXIT
    case $version in
        6.5.2)
            bash "$here/input.sh" stream "tools-$version" |
                tar -xJf - -C "$tmp" --strip-components=2 src/qtbase ;;
        6.8.3)
            bash "$here/input.sh" stream "tools-$version" |
                tar -xJf - -C "$tmp" --strip-components=1 ;;
        *) exit 2 ;;
    esac
    test -f "$tmp/CMakeLists.txt"
    mv "$tmp" "$src"
    trap - EXIT
fi
if [[ $(uname -sm) == 'Darwin arm64' ]]; then
    # Recent Apple Clang needs the declaration of __yield. Older deployment
    # targets also take Qt 6.5's QSet fallback despite having <memory_resource>.
    if [[ $version == 6.8.3 ]]; then
        header=$src/src/corelib/thread/qyieldcpu.h
        include=arm_acle.h
    else
        header=$src/src/corelib/tools/qduplicatetracker_p.h
        include=QtCore/qset.h
    fi
    if ! grep -Fxq "#include <$include>" "$header"; then
        { echo "#include <$include>"; cat "$header"; } > "$header.tmp"
        mv "$header.tmp" "$header"
    fi
fi
cmake -S "$src" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=MinSizeRel \
    -DCMAKE_INSTALL_PREFIX="$dest" -DQT_BUILD_EXAMPLES=OFF -DQT_BUILD_TESTS=OFF \
    -DFEATURE_gui=OFF -DFEATURE_widgets=OFF -DFEATURE_network=OFF -DFEATURE_sql=OFF \
    -DFEATURE_testlib=OFF -DFEATURE_xml=OFF -DFEATURE_concurrent=OFF -DFEATURE_printsupport=OFF \
    -DFEATURE_dbus=OFF -DFEATURE_icu=OFF -DFEATURE_glib=OFF -DINPUT_opengl=no
cmake --build "$build" --target moc rcc uic
tmp=$(mktemp -d "$dest.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/lib/cmake"
cp -R "$build/lib/cmake/Qt6HostInfo" "$tmp/lib/cmake/"
if [[ $(uname) == Darwin ]]; then
    core=lib/QtCore.framework/Versions/A
    mkdir -p "$tmp/$core"
    cp "$build/$core/QtCore" "$tmp/$core/"
    strip -x "$tmp/$core/QtCore"
    codesign --force --sign - "$tmp/$core/QtCore"
else
    install -s -m 755 "$build/lib/libQt6Core.so.$version" "$tmp/lib/libQt6Core.so.6"
fi
cp -R "$src/LICENSES" "$tmp/"
for tool in moc rcc uic; do
    cmake --install "$build/src/tools/$tool" --prefix "$tmp" --strip
    if [[ $(uname) == Darwin ]]; then codesign --force --sign - "$tmp/libexec/$tool"; fi
    "$tmp/libexec/$tool" --version 2>&1 | grep -F "$version"
done
# Host zstd availability must not change the required target Qt symbols.
if "$tmp/libexec/rcc" --help | grep -Fq '[zstd]'; then
    mv "$tmp/libexec/rcc" "$tmp/libexec/rcc-bin"
    install -m 755 "$here/rcc" "$tmp/libexec/rcc"
fi
"$tmp/libexec/rcc" --version 2>&1 | grep -F "rcc $version"
cmake -Droot="$tmp" -P "$here/index.cmake"
mv "$tmp" "$dest"
trap - EXIT
