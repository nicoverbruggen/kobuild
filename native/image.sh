#!/usr/bin/env bash
# Build locally on the architecture that produced the host components.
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
    "Linux aarch64") platform=linux/arm64 ;;
    *) echo "Build this image on a native Linux host" >&2; exit 1 ;;
esac
(cd "$release" && sha256sum -c SHA256SUMS)
pin=$(sha256sum "$release/manifest.json" | cut -d' ' -f1)
"$engine" build --platform "$platform" \
    --build-arg MANIFEST_SHA256="$pin" -f "$recipe" \
    -t "${3:-localhost/kobuild:dev-$image}" "$release"
