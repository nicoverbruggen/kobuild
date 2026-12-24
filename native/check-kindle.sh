#!/usr/bin/env bash
# Check the installed runtime before Kobalt combines the two firmware ABIs.
set -euo pipefail
app=$1
sdk=$2
readelf=$KOBUILD_ARM_SDK/bin/llvm-readelf
read -r triple abi < "$sdk/target"
case $abi in
    hard) flags=0x5000400; loader=/lib/ld-linux-armhf.so.3 ;;
    softfp) flags=0x5000200; loader=/lib/ld-linux.so.3 ;;
    *) exit 1 ;;
esac
"$readelf" -lW "$app/bin/kobalt" | grep -F "Requesting program interpreter: $loader]"
if [[ -n $(find "$app" -type l -print -quit) ]]; then
    echo "USB package contains a symlink" >&2
    exit 1
fi
# One readelf process for the whole runtime. Check each header separately
# before deduplicating the dependencies shared by several binaries.
files=("$app"/bin/kobalt* "$app"/lib/* "$app"/plugins/*/*.so)
"$readelf" -h -d --version-info "${files[@]}" |
    awk -v flags="$flags" -v expected="${#files[@]}" '
        function check() {
            if (count && !(arm && abi)) {
                print "Wrong ABI: " file > "/dev/stderr"
                exit 1
            }
        }
        /^File: / { check(); file=substr($0,7); count++; arm=abi=0 }
        /^ *Machine:/ { arm=($2 == "ARM") }
        /^ *Flags:/ { abi=($2 == flags) }
        /Name: GLIBC_/ {
            for (i=1; i<=NF; i++) if ($i ~ /^GLIBC_/) {
                sub(/^GLIBC_/, "", $i)
                split($i, a, "[.]")
                if ($i !~ /^2[.][0-9]+([.][0-9]+)*$/ || a[2]+0>20 || (a[2]+0==20 && a[3]+0>0)) {
                    print "Requires newer glibc: " file > "/dev/stderr"
                    exit 1
                }
            }
        }
        /NEEDED/ {
            split($0, fields, /[][]/)
            if (!seen[fields[2]]++) print fields[2]
        }
        END { if (count != expected) exit 1; check() }
    ' |
    while read -r lib; do
        if [[ -f $app/lib/$lib ]]; then continue; fi
        case "$lib" in
            libc.so.*|libm.so.*|libdl.so.*|libpthread.so.*|librt.so.*|libresolv.so.*|libutil.so.*|ld-linux*.so.*)
                if [[ -f $sdk/sysroot/lib/$lib || -f $sdk/sysroot/usr/lib/$lib ]]; then continue; fi ;;
        esac
        echo "Missing $lib" >&2
        exit 1
    done
echo "Verified $triple runtime"
