#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
kit=${1:?Expected components directory}/kobo-tests
mkdir "$kit"
cp "$here/test-init.c" "$here/test-system.sh" "$kit/"
for target in qt5 qt6; do
    mkdir "$kit/$target"
    bash "$here/input.sh" stream "test-$target" | tar -xf - -C "$kit/$target"
    test -x "$kit/$target/lib/ld-linux-armhf.so.3"
    # Avoid shipping ICU and other identical SDK libraries a second time.
    for lib in "$kit/$target/lib/"*; do
        path=$target/sysroot/usr/lib/${lib##*/}
        if [[ -f $1/$path ]] && cmp -s "$lib" "$1/$path"; then
            ln -sf "../../../$path" "$lib"
        fi
    done
done
cmake -Droot="$kit" -P "$here/index.cmake"
