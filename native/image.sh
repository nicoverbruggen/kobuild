#!/usr/bin/env bash
# Build locally on the architecture that produced the host components.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
source "$here/../tools/engine.sh"
engine=$(container_engine)
release=$(cd "${1:?Expected release directory}" && pwd -P)
family=${2:?Expected kobo, kindle, pocketbook or android}
case $family in
    kobo|kindle|pocketbook) recipe=$here/Dockerfile ;;
    android) recipe=$here/android.Dockerfile ;;
    *) exit 2 ;;
esac
case $(uname -sm) in
    "Linux x86_64") platform=linux/amd64 ;;
    "Linux aarch64") platform=linux/arm64 ;;
    *) echo "Build this image on a native Linux host" >&2; exit 1 ;;
esac
(cd "$release" && sha256sum -c SHA256SUMS)
pin=$(sha256sum "$release/manifest.json" | cut -d' ' -f1)
args=(--platform "$platform")
if [[ $family != android ]]; then args+=(--build-arg "FAMILY=$family"); fi
"$engine" build "${args[@]}" \
    --build-arg MANIFEST_SHA256="$pin" -f "$recipe" \
    -t "${3:-localhost/kobuild:dev-$family}" "$release"
