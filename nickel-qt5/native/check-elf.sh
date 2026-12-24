#!/usr/bin/env bash
# Check the linked artifacts against the firmware runtime supplied by NickelTC.
set -euo pipefail
export LC_ALL=C
sdk=$(cd "$1" && pwd -P)
shift
readelf=$sdk/bin/llvm-readelf
lib=$sdk/sysroot/lib
tmp=$(mktemp -d "$(dirname "$1")/abi-check.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
# Compare symbol/version pairs. A maximum GLIBC version alone misses gaps.
"$readelf" --dyn-syms --wide "$lib"/{libc.so.6,libdl.so.2,libm.so.6,libpthread.so.0,librt.so.1,libstdc++.so.6,libgcc_s.so.1,ld-linux-armhf.so.3} |
    awk '$7 != "UND" && $8 ~ /@(GLIBC|GLIBCXX|CXXABI|GCC)_/ { sub(/@@/, "@", $8); print $8 }' |
    sort -u > "$tmp/runtime"
test -s "$tmp/runtime"
bash "$(dirname "$0")/check-relocations.sh" "$readelf" "$@"
for output in "$@"; do
    echo "$output"
    "$readelf" -h -d --dyn-syms --wide "$output" > "$tmp/report"
    grep -E 'Machine: +ARM' "$tmp/report"
    # LLD keeps the first object's attributes. For shared libraries that
    # object is glibc's crti.o, which does not declare a calling convention.
    # The linked ELF header records EABI5 and EF_ARM_ABI_FLOAT_HARD.
    grep -E 'Flags: +0x5000400$' "$tmp/report"
    "$sdk/bin/llvm-readobj" -A "$output" | grep -F 'Description: ARM v7'
    if grep -E 'RPATH|RUNPATH|Shared library: \[.*/' "$tmp/report"; then exit 1; fi
    awk '$7 == "UND" && $8 ~ /@(GLIBC|GLIBCXX|CXXABI|GCC)_/ { print $8 }' "$tmp/report" |
        sort -u > "$tmp/imports"
    comm -23 "$tmp/imports" "$tmp/runtime" > "$tmp/missing"
    if [[ -s $tmp/missing ]]; then
        echo 'Unavailable firmware symbols:' >&2
        cat "$tmp/missing" >&2
        exit 1
    fi
    cut -d@ -f2 "$tmp/imports" | sort -u
done
