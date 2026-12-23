#!/usr/bin/env bash
# The Linux CI job captures the same streams that local preparation reads
# directly from Docker or Podman. The Mac only needs the captured files.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
input=${2:?Expected reader target or Qt source}
case "$input" in
    qt5|test-qt5) digest=27861f48f6fb92e106f2cd0d5b99a1a9d893b9bb95f391fc8940bbb7f6b55317 ;;
    qt6|test-qt6|tools-6.5.2)
        digest=0e9ff2d3afe09f963031204e53184bcafeeac5e0a47deb157b192db1438d557c
        triple=arm-linux-gnueabihf ;;
    kindle|tools-6.8.3)
        digest=58a7e2d54140e69d58a114d1324fe3a26a74ca57d6f85220a09316bb1d83ac28
        triple=arm-kindlehf-linux-gnueabihf ;;
    kindle-softfp)
        digest=85ede67cbf031cce4d4136686e6cc58da0f18cf1574398a81508fd6097fde3f7
        triple=arm-kindlepw2-linux-gnueabi ;;
    pocketbook)
        digest=ded85e48137d016c1ef0b4eb1249c4ff4abada5ede51af62ba31e1f9e511fa2a
        triple=arm-pocketbook-linux-gnueabi ;;
    pocketbook-armhf)
        digest=6481a4586bda5e09cef200998d2b6729124b7c3b3617e29471c42392ebee109a
        triple=arm-buildroot-linux-gnueabihf ;;
    *) echo "Unknown reader input: $input" >&2; exit 2 ;;
esac
image=ghcr.io/nicoverbruggen/kobuild@sha256:$digest
case "$1" in
    image) echo "$image"; exit ;;
    triple)
        case "$input" in qt5|tools-*) echo "Expected a Qt 6 target" >&2; exit 2 ;; esac
        echo "$triple"
        exit ;;
    stream) ;;
    *) echo "Expected image, triple or stream" >&2; exit 2 ;;
esac

if [[ -n ${KOBUILD_INPUTS:-} ]]; then
    exec cat "$KOBUILD_INPUTS/$input-$digest"
fi
source "$here/../tools/engine.sh"
engine=$(container_engine)
run=("$engine" run --rm --pull=missing --read-only --network none)
case "$input" in
    qt5|test-qt5|tools-6.5.2) ;;
    qt6|test-qt6)
        case $(uname -m) in
            arm64|aarch64) run+=(--platform linux/arm64) ;;
            x86_64) run+=(--platform linux/amd64) ;;
        esac ;;
    *) run+=(--platform linux/amd64) ;;
esac
case "$input" in
    test-qt5|test-qt6)
        "${run[@]}" --tmpfs /tmp -i "$image" bash -s -- "$input" < "$here/test-runtime.sh" ;;
    qt5)
        "${run[@]}" "$image" \
            tar -cf - -C /tc/qt5 include cxx-compat.h sysroot \
            -C /usr/share/doc/kobuild nickeltc-common-licenses nickeltc-packages nickeltc-package-status \
            -C /usr/lib/gcc-cross/arm-linux-gnueabihf/11 \
            --transform='s,^\(crt.*\.o\|libgcc.*\.a\)$,gcc/\1,' \
            crtbegin.o crtbeginS.o crtend.o crtendS.o libgcc.a libgcc_eh.a ;;
    tools-6.5.2) "${run[@]}" "$image" cat /usr/src/kobuild/qt6-source.tar.xz ;;
    tools-6.8.3) "${run[@]}" "$image" cat /usr/src/kobuild/kindle/qtbase-everywhere-src-6.8.3.tar.xz ;;
    *) "${run[@]}" -i "$image" bash -s -- "$input" "$triple" < "$here/extract.sh" ;;
esac
