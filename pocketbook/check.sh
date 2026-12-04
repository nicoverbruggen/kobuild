#!/bin/bash
set -euo pipefail
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cmake -S /tmp/sdk-check -B "$out" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE=/opt/pocketbook/qt/lib/cmake/Qt6/qt.toolchain.cmake \
    -DQT_HOST_PATH=/sdk/qt-host
cmake --build "$out"
arm-pocketbook-linux-gnueabi-readelf -l "$out/pocketbook-sdk-check" | grep -F '/lib/ld-linux.so.3'
kobuild-check-inkview 519 "$out/pocketbook-sdk-check"
