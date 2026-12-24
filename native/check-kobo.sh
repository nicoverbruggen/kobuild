#!/usr/bin/env bash
# Inspect exactly the two libraries shipped in the diagnostic archive.
set -euo pipefail
out=$1
sdk=$2
here=$(cd "$(dirname "$0")" && pwd -P)
tmp=$(mktemp -d "$out/check-zip.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
reader=.adds/kobalt/releases/current/package/libraries/kobalt.so
bootstrap=imageformats/libkobalt.so
cmake -E tar xf "$out/Kobalt-nickel-qt6-diagnostic.zip" .kobo/Kobo.tgz "$reader"
tar -xzf .kobo/Kobo.tgz "$bootstrap"
bash "$here/check-relocations.sh" llvm-readelf "$reader" "$bootstrap"
for binary in "$reader" "$bootstrap"; do
    llvm-readelf -h -d --dyn-syms --wide "$binary" > report
    grep -E 'Machine: +ARM$' report
    grep -E 'Flags: +0x5000400$' report
    if grep -E 'RPATH|RUNPATH|Shared library: \[.*/' report; then exit 1; fi
    awk '$7=="UND" {print $8}' report > imports
    # The Ubuntu sysroot includes libstdc++ 6.0.30. Kobo supplies 6.0.29.
    if grep -E '@GLIBCXX_3\.4\.(3[0-9]|[4-9][0-9])$|@GLIBC_2\.(3[6-9]|[4-9][0-9])$' imports; then
        echo "Unsupported runtime version in $binary" >&2
        exit 1
    fi
    if LC_ALL=C grep -aFq -e "$sdk/" -e "$out/" -e "$KOBUILD_ARM_SDK/" "$binary"; then
        echo "Host path found in $binary" >&2
        exit 1
    fi
done
