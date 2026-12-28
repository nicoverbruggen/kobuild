#!/usr/bin/env bash
# Assemble verified host archives locally. Only "draft" writes to GitHub.
set -euo pipefail
action=${1:-}
tag=${2:-}
if [[ $# != 2 || ! $tag =~ ^v1\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-rc\.[1-9][0-9]*)?$ ]]; then
    echo "Usage: bash native/local-release.sh prepare|notices|bundle|draft v1.MINOR.PATCH[-rc.N]" >&2
    exit 2
fi
repo=nicoverbruggen/kobuild
root=build/$tag
out=$root/assets
public=$root/public
hosts=(kobuild-Darwin-arm64.tar kobuild-Linux-aarch64.tar kobuild-Linux-x86_64.tar)
archives=("${hosts[@]}" kobuild-sources.tar)

check_public() (
    cd "$1"
    export LC_ALL=C
    # Compare directory entries, since a Mac may accept a different case.
    printf '%s\n' SHA256SUMS "${archives[@]}" | diff -u - <(printf '%s\n' *)
    for file in SHA256SUMS "${archives[@]}"; do test -f "$file" && test ! -L "$file" || exit 1; done
    shasum -a 256 "${archives[@]}" | cmp - SHA256SUMS
    tar -tf kobuild-sources.tar | grep -Fx kobuild-sources/SDK-NOTICES.txt >/dev/null
)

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
            echo '| Build host | SDK |'
            echo '| --- | --- |'
            for host in Darwin-arm64 Linux-aarch64 Linux-x86_64; do
                printf '| %s | `kobuild-%s.tar` |\n' "$host" "$host"
            done
            echo
            echo 'Set `KOBUILD_RELEASE` to the extracted SDK directory. Install all families with `kobuild install --all` or select individual families offline.'
            echo
            echo 'The separate `kobuild-sources.tar` contains third-party sources, licenses, `SDK-NOTICES.txt` and the tagged build recipes.'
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
    bundle)
        test ! -e "$public" || { echo "Use a fresh $public directory" >&2; exit 1; }
        test -s "$out/SDK-NOTICES.txt" || { echo "Run notices first" >&2; exit 1; }
        (cd "$out" && shasum -a 256 --quiet -c SHA256SUMS)
        work=$(mktemp -d "$root/bundle.XXXXXX")
        trap 'rm -rf "$work"' EXIT
        src=$work/kobuild-sources
        mkdir "$src" "$work/public"
        for file in "${hosts[@]}"; do cp "$out/$file" "$work/public/"; done
        cp "$out"/{LICENSE,NOTICE,SDK-NOTICES.txt} "$root/sources.txt" "$src/"
        while read -r digest url extra || [[ -n $digest ]]; do
            [[ -n "$digest" ]] || continue
            name=source-${url##*/}
            cp "$out/$name" "$src/"
            echo "$digest  $name"
        done < "$root/sources.txt" > "$src/SHA256SUMS"
        test -s "$src/SHA256SUMS"
        (cd "$src" && shasum -a 256 LICENSE NOTICE SDK-NOTICES.txt sources.txt >> SHA256SUMS &&
            shasum -a 256 --quiet -c SHA256SUMS)
        git archive --prefix=kobuild/ "refs/tags/$tag" | tar -xf - -C "$src"
        test -s "$src/kobuild/README.md" || { echo "Missing tagged checkout. Run at the repository root." >&2; exit 1; }
        COPYFILE_DISABLE=1 tar --format ustar -cf "$work/public/kobuild-sources.tar" -C "$work" kobuild-sources
        (cd "$work/public" && shasum -a 256 "${archives[@]}" > SHA256SUMS)
        check_public "$work/public"
        mv "$work/public" "$public"
        ;;
    draft)
        sha=$(git rev-parse "refs/tags/$tag^{commit}")
        test "$sha" = "$(git rev-parse HEAD)"
        test "$sha" = "$(gh api "repos/$repo/commits/refs/tags/$tag" --jq .sha)"
        check_public "$public"
        for file in "${hosts[@]}"; do
            tar -xOf "$public/$file" manifest.json | grep -F "\"commit\": \"$sha\"," >/dev/null ||
                { echo "$file was not built from $tag" >&2; exit 1; }
        done
        version=${tag#v}
        flags=(--verify-tag --draft)
        if [[ $tag == *-rc.* ]]; then flags+=(--prerelease --latest=false); fi
        gh release create "$tag" --repo "$repo" "${flags[@]}" --title "kobuild ${version%.0}" \
            --notes-file "$root/notes.md" "$public"/*
        ;;
    *) exit 2 ;;
esac
