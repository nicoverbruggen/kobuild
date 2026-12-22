#!/usr/bin/env bash
# Assemble both ABIs without invoking the container launchers or exporting
# into the normal release directory.
set -euo pipefail
root=${KOBUILD_BUILD_ROOT:-$PWD/build/native}
case $1 in
    kindle)
        CI=true cmake -DBUILD="$root/kindle" -P cmake/kindle/archive.cmake ;;
    pocketbook)
        cmake -DSOFTFP="$root/pocketbook/package" \
            -DARMHF="$root/pocketbook-armhf/package" \
            -DOUTPUT="$root/pocketbook/Kobalt-pocketbook-universal.zip" \
            -P cmake/pocketbook/universal.cmake ;;
    *) exit 2 ;;
esac
