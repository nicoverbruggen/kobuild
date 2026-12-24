#!/usr/bin/env bash
set -euo pipefail
version=$(bash .github/scripts/native-version.sh)
tag=v$version
if [[ $GITHUB_EVENT_NAME != push || $GITHUB_REF != "refs/tags/$tag" || ${KOBUILD_RELEASE_TAG:-} != "$tag" ]]; then
    echo "Publication requires an explicitly enabled v2 tag push" >&2
    exit 1
fi
# Do not release a different revision if a tag moved during the builds.
test "$(gh api "repos/$GITHUB_REPOSITORY/commits/$GITHUB_REF" --jq .sha)" = "$GITHUB_SHA"
(cd build/release-assets && sha256sum --quiet -c SHA256SUMS)
image=ghcr.io/${GITHUB_REPOSITORY,,}
reader=localhost/kobuild:readers-$GITHUB_SHA
# Preserve both host architectures of the checked v0.8.0 images.
android=sha256:d42aac6284da20c197d8ebcd9e17629e6e47842e5d00279523e3abb91cc95d5e
linux=sha256:c08fdbb1a2bdb2878f32b1f985061ad2cb6bc9334872dda10296cb733f8834fe
docker buildx imagetools inspect "$image@$android"
docker buildx imagetools inspect "$image@$linux"
docker image inspect "$reader" "$reader-arm64" >/dev/null

flags=()
if [[ $tag == *-* ]]; then flags+=(--prerelease --latest=false); fi
gh release create "$tag" --verify-tag --draft --title "Kobuild $tag" \
    --notes-file build/release-notes.md "${flags[@]}" build/release-assets/*

source .github/scripts/release-tags.sh
for arch in amd64 arm64; do
    suffix=
    if [[ $arch == arm64 ]]; then suffix=-arm64; fi
    docker tag "$reader$suffix" "$image:readers-$tag-$arch"
    docker push "$image:readers-$tag-$arch"
done
sdk_release_tags "$image" readers "$tag"
docker buildx imagetools create "${tags[@]}" "$image:readers-$tag-amd64" "$image:readers-$tag-arm64"
for target in android linux; do
    sdk_release_tags "$image" "$target" "$tag"
    docker buildx imagetools create "${tags[@]}" "$image@${!target}"
done
gh release edit "$tag" --draft=false "${flags[@]}"
