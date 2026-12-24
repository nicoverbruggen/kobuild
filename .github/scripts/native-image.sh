#!/usr/bin/env bash
# The image job has only the Git checkout and the tested Linux tar.
set -euo pipefail
source tools/engine.sh
engine=$(container_engine)
version=$(bash .github/scripts/native-version.sh)
suffix=
case $(uname -m) in
    x86_64) ;;
    aarch64) suffix=-arm64 ;;
    *) exit 1 ;;
esac
image=localhost/kobuild:readers-${GITHUB_SHA:?Expected a CI revision}$suffix
release=build/image-release
mkdir "$release"
tar -xf "build/kobuild-Linux-$(uname -m).tar" -C "$release"
bash native/image.sh "$release" readers "$image"

pin=$(sha256sum "$release/manifest.json" | cut -d' ' -f1)
"$engine" run --rm --pull=never --network none "$image" bash -euc '
    cd "$KOBUILD_HOME/current"
    echo "$1  manifest.json" | sha256sum -c -
    test "$(cat version)" = "$2"
    for sums in */SHA256SUMS; do
        (cd "${sums%/*}" && sha256sum --quiet -c SHA256SUMS)
    done
    test ! -e "$KOBUILD_HOME/cache"
    test ! -e /release
' bash "$pin" "$version"
"$engine" save "$image" | gzip -1 > "build/kobuild-readers$suffix.tar.gz"
sha256sum "build/kobuild-readers$suffix.tar.gz"
