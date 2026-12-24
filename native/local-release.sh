#!/usr/bin/env bash
# Assemble verified host archives locally. Only "draft" writes to GitHub.
set -euo pipefail
action=${1:-}
tag=${2:-}
if [[ $# != 2 || ! $tag =~ ^v1\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo "Usage: bash native/local-release.sh prepare|notices|draft v1.MINOR.PATCH" >&2
    exit 2
fi
repo=nicoverbruggen/kobuild
root=build/$tag
out=$root/assets
case $action in
    prepare)
        test ! -e "$out" || { echo "Use a fresh $out directory" >&2; exit 1; }
        mkdir -p "$root/sources"
        python3 -B native/assets.py "$root/downloads" "$out" "${tag#v}"
        count=0
        while read -r digest url extra || [[ -n $digest ]]; do
            [[ -n "$digest" ]] || continue
            name=${url##*/}
            if [[ ! $digest =~ ^[0-9a-f]{64}$ || $url != https://* || -n "$extra" ||
                  ! $name =~ ^[A-Za-z0-9_-][A-Za-z0-9._-]*\.(tar\.(gz|xz|bz2|zst)|zip)$ ]]; then
                echo "Expected a SHA-256 and HTTPS archive URL" >&2
                exit 1
            fi
            file=$root/sources/$name
            test ! -L "$file"
            if [[ ! -f $file ]]; then
                curl -fL --retry 3 --proto '=https' --globoff --max-filesize 2147483647 --output "$file.partial" "$url"
                mv "$file.partial" "$file"
            fi
            echo "$digest  $file" | shasum -a 256 -c -
            ln "$file" "$out/source-$name"
            count=$((count + 1))
        done < "$root/sources.txt"
        test "$count" -gt 0
        (cd "$out" && export LC_ALL=C && shasum -a 256 * > SHA256SUMS)
        {
            echo "Build Kobo, Kindle and PocketBook packages locally without Docker. This release includes native SDKs only."
            echo
            echo "Download the tar for your host and verify it against \`SHA256SUMS\`. See the [installation instructions](https://github.com/$repo/blob/$tag/README.md#install-and-build)."
            echo
            echo "For selective installation, set \`KOBUILD_RELEASE\` to \`https://github.com/$repo/releases/download/$tag\` and \`KOBUILD_MANIFEST_SHA256\` to the digest below."
            echo
            echo '| Host | Manifest SHA-256 |'
            echo '| --- | --- |'
            for host in Darwin-arm64 Linux-aarch64 Linux-x86_64; do
                printf '| %s | `%s` |\n' "$host" "$(shasum -a 256 "$out/$host-manifest.json" | cut -d' ' -f1)"
            done
            echo
            echo '<details><summary>Source archives</summary>'
            echo
            while read -r digest url extra || [[ -n $digest ]]; do
                [[ -n $digest ]] && printf -- '- [source-%s](%s)\n' "${url##*/}" "$url"
            done < "$root/sources.txt"
            echo
            echo '</details>'
        } > "$root/notes.md"
        ;;
    notices)
        (cd "$out" && shasum -a 256 --quiet -c SHA256SUMS)
        python3 -B native/notices.py "$out" "$out/SDK-NOTICES.txt"
        (
            cd "$out"
            # Only add the new file to the verified set.
            { cat SHA256SUMS; shasum -a 256 SDK-NOTICES.txt; } |
                LC_ALL=C sort -k2 > ../notice-sums
            mv ../notice-sums SHA256SUMS
        )
        ;;
    draft)
        sha=$(git rev-parse "refs/tags/$tag^{commit}")
        test "$sha" = "$(git rev-parse HEAD)"
        test "$sha" = "$(gh api "repos/$repo/commits/refs/tags/$tag" --jq .sha)"
        (
            cd "$out"
            for file in *; do test -f "$file" && test ! -L "$file" || exit 1; done
            shasum -a 256 --quiet -c SHA256SUMS
            LC_ALL=C
            for file in *; do
                if [[ $file != SHA256SUMS ]]; then echo "$file"; fi
            done | diff -u <(cut -c 67- SHA256SUMS) -
        )
        gh release create "$tag" --repo "$repo" --verify-tag --draft --title "Kobuild $tag" \
            --notes-file "$root/notes.md" "$out"/*
        ;;
    *) exit 2 ;;
esac
