#!/usr/bin/env bash
# Give one ARM test a private RAM filesystem. No network, disk or GUI.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
out=${KOBUILD_TEST_OUT:?Run kobuild test from Kobalt OSS}
target=${out##*/}
tmp=$(mktemp -d "$out/guest.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
guest=$tmp/root
fixtures=$KOBUILD_TEST_SOURCE/tests/fixtures
if [[ $1 == --prepare ]]; then
    mkdir -p "$guest"/{dev,proc,tmp,lib}
    cp "$out/test-init" "$guest/init"
    cp -L "$root/kobo-tests/$target/lib/"* "$guest/lib/"
    case $target in
        qt5) qt=$root/qt5/sysroot/usr; major=5 ;;
        qt6) qt=$root/qt6/qt; major=6
            cp -R "$root/kobo-tests/qt6/"{fonts,fonts.conf,locale} "$guest/" ;;
        *) exit 2 ;;
    esac
    for module in Core Gui Widgets Sql Network DBus Sensors; do
        cp -L "$qt/lib/libQt$major$module.so.$major" "$guest/lib/"
    done
    cp -R "$qt/plugins" "$guest/plugins"
    # Kobalt embeds these absolute paths in tests. Reproduce them inside the guest.
    mkdir -p "$guest$out/assets" "$guest${fixtures%/*}"
    cp -R "$fixtures" "$guest$fixtures"
    cp -R "$out/assets/runtime" "$guest$out/assets/"
    (cd "$guest" && find . -print0 | cpio -0 -o -H newc > "$KOBUILD_TEST_INITRD")
    exit 0
fi
# Linux unpacks concatenated newc archives in order. Clone the common
# files on APFS and append just this test and its arguments.
if [[ $OSTYPE == darwin* ]]; then
    cp -c "$KOBUILD_TEST_INITRD" "$tmp/initrd" || cp "$KOBUILD_TEST_INITRD" "$tmp/initrd"
else
    cp "$KOBUILD_TEST_INITRD" "$tmp/initrd"
fi
[[ $1 == -L && $3 == -E && $4 == LD_LIBRARY_PATH=* ]] || exit 2
shift 4
for file in "$@"; do
    [[ $file == "$fixtures" ]] && continue
    [[ $file == "$out/"* && -f $file ]] || { echo "Unexpected test input: $file" >&2; exit 2; }
    mkdir -p "$guest${file%/*}"
    "$root/host/bin/llvm-strip" --strip-debug -o "$guest$file" "$file"
done
printf '%s\0' HOME=/tmp LANG=C.UTF-8 LOCPATH=/locale FONTCONFIG_FILE=/fonts.conf \
    LD_LIBRARY_PATH=/lib QT_PLUGIN_PATH=/plugins \
    QT_QPA_PLATFORM=offscreen QT_QPA_FONTDIR="$out/assets/runtime/fonts" \
    KOBALT_STRICT_MAIN_THREAD=1 "$@" > "$guest/request"
(cd "$guest" && find . -print0 | cpio -0 -o -H newc >> "$tmp/initrd")
qemu-system-arm -machine virt -cpu cortex-a15 -m 1024 -nic none -display none \
    -serial stdio -monitor none -no-reboot -kernel "$KOBUILD_ARM_KERNEL" \
    -append 'console=ttyAMA0 quiet panic=1' -initrd "$tmp/initrd" | tr -d '\r' | tee "$tmp/log"
grep -Fxq 'KOBUILD_TEST_EXIT=0' "$tmp/log"
