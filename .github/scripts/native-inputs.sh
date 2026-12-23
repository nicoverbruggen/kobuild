#!/usr/bin/env bash
# Capture the pinned Linux inputs once, before the two native jobs fan out.
set -euo pipefail
unset KOBUILD_INPUTS
out=build/native-inputs
mkdir -p build
mkdir "$out"
for target in qt5 qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
    image=$(bash native/input.sh image "$target")
    inputs=("$target")
    case $target in
        qt5) inputs+=(test-qt5) ;;
        qt6) inputs+=(tools-6.5.2 test-qt6) ;;
        kindle) inputs+=(tools-6.8.3) ;;
    esac
    for input in "${inputs[@]}"; do
        echo "Reading $input from $image"
        bash native/input.sh stream "$input" > "$out/$input-${image##*:}"
    done
    # The six full images together can fill a hosted runner's disk.
    if [[ ${RUNNER_ENVIRONMENT:-} == github-hosted ]]; then
        docker image rm "$image"
    fi
done
(cd "$out" && sha256sum ./* > SHA256SUMS)
