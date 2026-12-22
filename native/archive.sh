#!/usr/bin/env bash
# Assemble both ABIs without invoking the container launchers or exporting
# into the normal release directory.
set -euo pipefail
case $1 in
    kindle)
        CI=true cmake -DBUILD="$PWD/build/native/kindle" -P cmake/kindle/archive.cmake ;;
    pocketbook)
        cmake -DSOFTFP="$PWD/build/native/pocketbook/package" \
            -DARMHF="$PWD/build/native/pocketbook-armhf/package" \
            -DOUTPUT="$PWD/build/native/pocketbook/Kobalt-pocketbook-universal.zip" \
            -P cmake/pocketbook/universal.cmake ;;
    *) exit 2 ;;
esac
