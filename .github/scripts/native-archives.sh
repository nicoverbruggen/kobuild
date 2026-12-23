#!/usr/bin/env bash
# Run from a fresh checkout on the host named by the workflow.
set -euo pipefail
platform=${1:?Expected host platform}
version=${2:?Expected SDK version}
test "$(uname -s)-$(uname -m)" = "$platform"
export KOBUILD_INPUTS="$PWD/build/native-inputs"
(cd "$KOBUILD_INPUTS" && shasum -a 256 -c SHA256SUMS)
python3 -B native/test-release.py

work=$PWD/build/native-ci
mkdir "$work"
parts=$work/components
bash nickel-qt5/native/prepare.sh build/qt5-work "$work/qt5"
bash native/components.sh "$work/qt5" "$parts"
for target in qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do
    bash native/prepare.sh "$target" build/device-work "$parts" "$parts/host"
done
bash native/test-kit.sh "$parts"
python3 -B native/release.py "$parts" "$work/release" "$version"

# Preserve the launcher mode and test the exact tar that will be uploaded.
bundle=$PWD/build/kobuild-$platform.tar
COPYFILE_DISABLE=1 tar -cf "$bundle" -C "$work/release" .
export KOBUILD_RELEASE="$work/unpacked" KOBUILD_HOME="$work/installed"
mkdir "$KOBUILD_RELEASE"
tar -xf "$bundle" -C "$KOBUILD_RELEASE"
(cd "$KOBUILD_RELEASE" && shasum -a 256 -c SHA256SUMS)
"$KOBUILD_RELEASE/kobuild" install kobo-tests kindle pocketbook
bash nickel-qt5/native/check.sh "$KOBUILD_HOME/current/qt5" "$work/check"
bash .github/scripts/native-probes.sh
export KOBUILD_ARM_SDK="$KOBUILD_HOME/current/host"
for major in 5 6; do
    test -x "$KOBUILD_HOME/current/kobo-tests/qt$major/lib/ld-linux-armhf.so.3"
    cmake -G Ninja -S native/probe -B "$work/probe-qt$major" \
        -Dmajor="$major" --toolchain "$KOBUILD_HOME/current/qt$major/toolchain.cmake"
done
shasum -a 256 "$bundle"
