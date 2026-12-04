#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
for tool in curl shasum jq; do
    command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done
cache=build/kindle-softfp
mkdir -p "$cache"
name=$(jq -er .name kindle/softfp-compiler.json)
hash=$(jq -er .sha256 kindle/softfp-compiler.json)
if [ ! -f "$cache/$name" ]; then
    url=$(jq -er .url kindle/softfp-compiler.json)
    curl -fL --retry 3 "$url" -o "$cache/$name.part"
    printf '%s  %s\n' "$hash" "$cache/$name.part" | shasum -a 256 -c -
    mv "$cache/$name.part" "$cache/$name"
else
    printf '%s  %s\n' "$hash" "$cache/$name" | shasum -a 256 -c -
fi
