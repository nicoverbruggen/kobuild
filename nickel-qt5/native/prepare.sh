#!/usr/bin/env bash
# Usage: bash prepare.sh BUILD_DIRECTORY SDK_DIRECTORY [shared|static]
# Run once per native host. Reserve BUILD_DIRECTORY for this SDK revision.
# Docker or Podman reads the pinned target image below. The installed
# tools need no checkout of kobuild, Docker daemon or source build trees.
set -euo pipefail
case $(uname -sm) in
    "Darwin arm64"|"Linux x86_64"|"Linux aarch64") ;;
    *) echo "Use a native Apple Silicon Mac or x86-64/ARM64 Linux host" >&2; exit 1 ;;
esac
if [[ $# -lt 2 || $# -gt 3 ]]; then
    echo "Usage: bash prepare.sh BUILD_DIRECTORY SDK_DIRECTORY [shared|static]" >&2
    exit 2
fi
here=$(cd "$(dirname "$0")" && pwd -P)
mkdir -p "$1"
work=$(cd "$1" && pwd -P)
case "$2" in
    /*) sdk=$2 ;;
    *) sdk=$PWD/$2 ;;
esac
link=${3:-shared}
case $link in
    shared) dylib=ON ;;
    static) dylib=OFF ;;
    *) echo "Expected shared or static" >&2; exit 2 ;;
esac
if [[ -e "$sdk" ]]; then
    echo "Choose a new SDK directory: $sdk" >&2
    exit 1
fi
cd "$work"
tmp=
trap 'if [[ -n $tmp ]]; then rm -rf "$tmp"; fi' EXIT
source_tree() {
    local name=$1 archive=$2 url=$3 expected=$4
    if [[ ! -f $archive ]]; then
        curl --fail --location --retry 3 -o "$archive.partial" "$url"
        mv "$archive.partial" "$archive"
    fi
    if [[ $(cmake -E sha256sum "$archive" | cut -d' ' -f1) != "$expected" ]]; then
        echo "Checksum mismatch: $archive" >&2
        exit 1
    fi
    if [[ ! -d $name ]]; then
        tmp=$(mktemp -d "$name.XXXXXX")
        tar -xf "$archive" --strip-components=1 -C "$tmp"
        mv "$tmp" "$name"
        tmp=
    fi
}

source_tree qt qt.tar.xz \
    https://download.qt.io/archive/qt/5.2/5.2.1/submodules/qtbase-opensource-src-5.2.1.tar.xz \
    acdfd1aa2548ebea1d922e8e24e5c59f5fc3b2beae7c8003ba47d773bfcc94c0
source_tree llvm llvm.tar.xz \
    https://github.com/llvm/llvm-project/releases/download/llvmorg-20.1.8/llvm-project-20.1.8.src.tar.xz \
    6898f963c8e938981e6c4a302e83ec5beb4630147c7311183cf61069af16333d
if [[ $(uname) == Darwin ]]; then
    # The Kobo packaging script sets GNU archive mode and numeric ownership.
    source_tree tar tar.tar.gz https://ftp.gnu.org/gnu/tar/tar-1.35.tar.gz \
        14d55e32063ea9526e057fbf35fcabd53378e769787eff7919c3755b02d2b57e
    mkdir -p tar-build
    (cd tar-build
     if [[ ! -f Makefile ]]; then
         ../tar/configure --disable-nls --without-libiconv-prefix --without-libintl-prefix
     fi
     make -j"${CMAKE_BUILD_PARALLEL_LEVEL:-2}" LIBS=-liconv)
fi

image=ghcr.io/nicoverbruggen/kobuild@sha256:27861f48f6fb92e106f2cd0d5b99a1a9d893b9bb95f391fc8940bbb7f6b55317
if [[ ! -d original ]]; then
    source "$here/../../tools/engine.sh"
    engine=$(container_engine)
    tmp=$(mktemp -d original.XXXXXX)
    "$engine" run --pull=missing --rm --read-only --network none "$image" \
        tar -cf - -C /tc/qt5 include cxx-compat.h sysroot \
        -C /usr/share/doc/kobuild nickeltc-common-licenses nickeltc-packages nickeltc-package-status \
        -C /usr/lib/gcc-cross/arm-linux-gnueabihf/11 \
        --transform='s,^\(crt.*\.o\|libgcc.*\.a\)$,gcc/\1,' \
        crtbegin.o crtbeginS.o crtend.o crtendS.o libgcc.a libgcc_eh.a |
        tar -xf - -C "$tmp"
    echo "$image" > "$tmp/target-image"
    mv "$tmp" original
    tmp=
elif [[ $(cat original/target-image) != "$image" ]]; then
    echo "Target image changed. Use a fresh build directory." >&2
    exit 1
fi
cmake -G Ninja -S "$here/qt" -B qt-build -DQTBASE="$work/qt" -DCMAKE_BUILD_TYPE=MinSizeRel
cmake --build qt-build
sh "$here/llvm.sh" "$work/llvm" "$work/llvm-build" "$dylib"
mkdir -p "$(dirname "$sdk")"
tmp=$(mktemp -d "$sdk.XXXXXX")
bash "$here/install.sh" "$work" "$tmp/sdk" "$link"
bash "$here/check.sh" "$tmp/sdk" "$tmp/check"
mv "$tmp/sdk" "$sdk"
