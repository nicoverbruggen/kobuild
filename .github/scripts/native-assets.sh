#!/usr/bin/env bash
# Verify all inputs before giving the publishing step a write token.
set -euo pipefail
version=$(bash .github/scripts/native-version.sh)
out=build/release-assets
python3 -B native/assets.py build "$out" "$version"

# Some vendors require corresponding source beyond the Git checkout.
# Accept only explicitly reviewed, checksum-pinned bundles.
count=0
while read -r digest url extra; do
    [[ -n "$digest" ]] || continue
    name=${url##*/}
    if [[ ! $digest =~ ^[0-9a-f]{64}$ || $url != https://* || -n "$extra" ||
          ! $name =~ ^[A-Za-z0-9_-][A-Za-z0-9._-]*\.(tar\.(gz|xz|bz2|zst)|zip)$ ]]; then
        echo "Expected a SHA-256 and HTTPS source archive URL per line" >&2
        exit 1
    fi
    file="$out/source-$name"
    test ! -e "$file"
    curl --fail --location --retry 3 --proto '=https' --globoff --max-filesize 2147483647 --output "$file" "$url"
    echo "$digest  $file" | sha256sum -c -
    count=$((count + 1))
done <<< "${KOBUILD_SOURCE_BUNDLES:?Provide the reviewed corresponding source bundles}"
test "$count" -gt 0
(cd "$out" && sha256sum * > SHA256SUMS)

linux=$(sha256sum "$out/Linux-x86_64-manifest.json" | cut -d' ' -f1)
arm=$(sha256sum "$out/Linux-aarch64-manifest.json" | cut -d' ' -f1)
mac=$(sha256sum "$out/Darwin-arm64-manifest.json" | cut -d' ' -f1)
# Inspect both images without running foreign binaries on the release host.
for arch in amd64 arm64; do
    suffix= pin=$linux
    if [[ $arch == arm64 ]]; then suffix=-arm64; pin=$arm; fi
    docker load --input "build/kobuild-readers$suffix.tar.gz"
    image=localhost/kobuild:readers-$GITHUB_SHA$suffix
    test "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" = "linux/$arch"
    cid=$(docker create --platform "linux/$arch" "$image")
    trap 'docker rm "$cid" >/dev/null' EXIT
    docker cp "$cid:/opt/kobuild/current/manifest.json" build/image-manifest.json
    echo "$pin  build/image-manifest.json" | sha256sum -c -
    docker rm "$cid" >/dev/null
    trap - EXIT
done

cat > build/release-notes.md <<EOF
Download the tar for your host and verify it against \`SHA256SUMS\`. The [installation instructions](https://github.com/$GITHUB_REPOSITORY/blob/$GITHUB_SHA/README.md#install-and-build) also cover selective downloads. Use \`https://github.com/$GITHUB_REPOSITORY/releases/download/v$version\` for \`KOBUILD_RELEASE\` and the matching SHA-256 below for \`KOBUILD_MANIFEST_SHA256\`.

| Host | Manifest SHA-256 |
| --- | --- |
| Linux x86-64 | \`$linux\` |
| Linux ARM64 | \`$arm\` |
| macOS ARM64 | \`$mac\` |

The corresponding container tags, when published, use \`ghcr.io/${GITHUB_REPOSITORY,,}\` with tags \`readers-v$version\`, \`android-v$version\` and \`linux-v$version\` (Linux AMD64 and ARM64).
EOF
