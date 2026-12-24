#!/usr/bin/env bash
# Build a Linux image for the local CPU using the matching Linux SDK.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
source "$here/../tools/engine.sh"
engine=$(container_engine)
release=$(cd "${1:?Expected release directory}" && pwd -P)
image=${2:?Expected readers or android}
case $image in
    readers) recipe=$here/Dockerfile ;;
    android) recipe=$here/android.Dockerfile ;;
    *) echo "Use readers for Kobo, Kindle and PocketBook, or android" >&2; exit 2 ;;
esac
case $(uname -sm) in
    "Linux x86_64") platform=linux/amd64 ;;
    "Linux aarch64"|"Darwin arm64") platform=linux/arm64 ;;
    *) echo "Use Linux AMD64, Linux ARM64 or Apple Silicon" >&2; exit 1 ;;
esac
(cd "$release" && sha256sum -c SHA256SUMS)
pin=$(sha256sum "$release/manifest.json" | cut -d' ' -f1)
"$engine" build --platform "$platform" \
    --build-arg MANIFEST_SHA256="$pin" -f "$recipe" \
    -t "${3:-localhost/kobuild:dev-$image}" "$release"
