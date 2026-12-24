#!/usr/bin/env bash
# No network, credentials, Docker daemon or actual releases.
set -euo pipefail
mkdir -p build
work=$(mktemp -d "$PWD/build/native-release-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
ln -s "$PWD/.github" "$work/.github"
ln -s "$PWD/native" "$work/native"
cd "$work"
mkdir build
export PATH="$work:$PATH" GITHUB_REPOSITORY=example/kobuild GITHUB_SHA=abc123
export GITHUB_EVENT_NAME=push GITHUB_REF=refs/heads/develop KOBUILD_RELEASE_TAG=v2.0.0
cat > gh <<'SH'
#!/bin/bash
echo "gh $*" >> calls
if [[ $1 == api ]]; then echo "${REMOTE_SHA:-$GITHUB_SHA}"; fi
SH
cat > docker <<'SH'
#!/bin/bash
echo "docker $*" >> calls
case "$1 $2" in
    "image inspect")
        if [[ $3 == --format ]]; then
            case $5 in *-arm64) echo "linux/${TEST_ARM_ARCH:-arm64}" ;; *) echo linux/amd64 ;; esac
        fi ;;
    "create --platform") echo "${3#linux/}" ;;
    "cp "*)
        platform=Linux-x86_64
        if [[ $2 == arm64:* ]]; then platform=${TEST_ARM_MANIFEST:-Linux-aarch64}; fi
        cp "build/release-assets/$platform-manifest.json" "$3" ;;
esac
if [[ ${FAIL_UPLOAD:-} == yes && $1 == push ]]; then exit 1; fi
SH
cat > curl <<'SH'
#!/bin/bash
while [[ $# -gt 0 ]]; do
    if [[ $1 == --output ]]; then echo test > "$2"; exit; fi
    shift
done
exit 1
SH
chmod +x gh docker curl
publish=.github/scripts/native-publish.sh
version=.github/scripts/native-version.sh
[[ $(bash "$version") == 2.0.0-ci.abc123 ]]
if bash "$publish"; then exit 1; fi
for tag in v0.8.0 v2.bad v2.1.0- v2.1.0/foo; do
    if GITHUB_REF=refs/tags/$tag bash "$version"; then exit 1; fi
done
export GITHUB_REF=refs/tags/v2.0.0
if KOBUILD_RELEASE_TAG= bash "$publish"; then exit 1; fi
if KOBUILD_RELEASE_TAG=v2.0.1 bash "$publish"; then exit 1; fi
if GITHUB_EVENT_NAME=workflow_dispatch bash "$publish"; then exit 1; fi
test ! -e calls
# Use real release.py archives with tiny test components for all hosts.
PYTHONPATH=native python3 -B - <<'PY'
from pathlib import Path
import runpy
import shutil
fixture = runpy.run_path('native/test-release.py')['ReleaseTest']()
fixture.setUp()
try:
    fixture.host_bundles(version='1.0.0')
    local = Path('build/v1.0.0/downloads')
    local.mkdir(parents=True)
    for bundle in fixture.root.glob('kobuild-*.tar'):
        shutil.copyfile(bundle, local / bundle.name)
    fixture.doCleanups()
    fixture.setUp()
    fixture.host_bundles()
    for bundle in fixture.root.glob('kobuild-*.tar'):
        shutil.copyfile(bundle, Path('build') / bundle.name)
finally:
    fixture.doCleanups()
PY
url=https://example.invalid/sources.tar.xz
digest=$(echo test | sha256sum | cut -d' ' -f1)
# A local SDK release can only create a draft. Do not upload unexpected files.
local_release=native/local-release.sh
echo "$digest $url" > build/v1.0.0/sources.txt
if bash "$local_release" prepare v2.0.0; then exit 1; fi
bash "$local_release" prepare v1.0.0
cat > git <<'SH'
#!/bin/bash
echo "$GITHUB_SHA"
SH
chmod +x git
if REMOTE_SHA=other bash "$local_release" draft v1.0.0; then exit 1; fi
touch build/v1.0.0/assets/extra
if bash "$local_release" draft v1.0.0; then exit 1; fi
mv build/v1.0.0/assets/extra rejected
if grep -q 'gh release' calls; then exit 1; fi
bash "$local_release" draft v1.0.0
grep -q '^gh release create v1.0.0 .* --verify-tag --draft ' calls
if grep -Eq '^docker |gh release edit|--draft=false' calls; then exit 1; fi
rm calls
if KOBUILD_SOURCE_BUNDLES="$(printf '%064d' 0) $url" bash .github/scripts/native-assets.sh; then exit 1; fi
test ! -e calls
mv build/release-assets build/rejected
if TEST_ARM_ARCH=amd64 KOBUILD_SOURCE_BUNDLES="$digest $url" bash .github/scripts/native-assets.sh; then exit 1; fi
mv build/release-assets build/wrong-arch
if TEST_ARM_MANIFEST=Linux-x86_64 KOBUILD_SOURCE_BUNDLES="$digest $url" bash .github/scripts/native-assets.sh; then exit 1; fi
mv build/release-assets build/wrong-manifest
KOBUILD_SOURCE_BUNDLES="$digest $url" bash .github/scripts/native-assets.sh
test -s build/release-assets/source-sources.tar.xz
test -s build/release-assets/Linux-x86_64-host.tar.xz
test -s build/release-assets/Linux-aarch64-host.tar.xz
test -s build/release-assets/Darwin-arm64-host.tar.xz
grep -q 'readers-v2.0.0' build/release-notes.md
if REMOTE_SHA=other bash "$publish"; then exit 1; fi
if grep -q 'gh release' calls; then exit 1; fi
: > calls
for images in "" v2.0.1; do
    KOBUILD_IMAGE_TAG="$images" bash "$publish"
    grep -Fq 'gh release create v2.0.0 --verify-tag --draft' calls
    if grep -Eq '^docker |gh release edit|--draft=false' calls; then exit 1; fi
    : > calls
done
export KOBUILD_IMAGE_TAG=v2.0.0
if FAIL_UPLOAD=yes bash "$publish"; then exit 1; fi
grep -Fq 'gh release create v2.0.0 --verify-tag --draft' calls
if grep -q 'gh release edit' calls; then exit 1; fi
: > calls
bash "$publish"
for arch in amd64 arm64; do
    grep -Fx "docker push ghcr.io/example/kobuild:readers-v2.0.0-$arch" calls
done
for target in readers android linux; do
    grep -F -- "--tag ghcr.io/example/kobuild:$target-v2.0.0 --tag ghcr.io/example/kobuild:$target " calls
done
grep -Fq 'gh release create v2.0.0 --verify-tag --draft' calls
if grep -Eq 'gh release edit|--draft=false' calls; then exit 1; fi
: > calls
export KOBUILD_RELEASE_TAG=v2.1.0-rc.1 KOBUILD_IMAGE_TAG=v2.1.0-rc.1 GITHUB_REF=refs/tags/v2.1.0-rc.1
bash "$publish"
grep -Fx 'docker buildx imagetools create --tag ghcr.io/example/kobuild:readers-v2.1.0-rc.1 ghcr.io/example/kobuild:readers-v2.1.0-rc.1-amd64 ghcr.io/example/kobuild:readers-v2.1.0-rc.1-arm64' calls
if grep -Eq 'kobuild:(android|linux|readers)( |$)' calls; then exit 1; fi
grep -F 'gh release create v2.1.0-rc.1 --verify-tag --draft' calls | grep -Fq -- '--prerelease --latest=false'
if grep -Eq 'gh release edit|--draft=false' calls; then exit 1; fi
echo 'PASS: native release gates, draft handling and package tags'
