#!/usr/bin/env bash
# Extract a reader sysroot from the pinned input stream.
set -euo pipefail
dest=$1
gnu_tar=$2
if [[ $(uname -s) != Darwin ]]; then
    exec tar -xf - -C "$dest"
fi

# These Linux headers have distinct lowercase counterparts. Preserve both
# even when the SDK is installed on a case-insensitive Mac volume.
headers=(netfilter/xt_{CONNMARK,DSCP,MARK,RATEEST,TCPMSS}
         netfilter_ipv4/ipt_{ECN,TTL} netfilter_ipv6/ip6t_HL)
args=()
for header in "${headers[@]}"; do
    args+=("--transform=s|^sysroot/usr/include/linux/$header[.]h$|&.case|")
done
"$gnu_tar" -xf - -C "$dest" "${args[@]}"

# Clang resolves both names relative to the overlay after relocation.
include=$dest/sysroot/usr/include
# PocketBook ships this directory read-only.
chmod u+w "$include"
{
    echo 'version: 0
case-sensitive: true
use-external-names: false
root-relative: overlay-dir
overlay-relative: true
roots:'
    for header in "${headers[@]}"; do
        test -f "$include/linux/$header.h.case"
        test -f "$include/linux/$(echo "$header" | tr A-Z a-z).h"
        echo "  - type: file
    name: linux/$header.h
    external-contents: linux/$header.h.case"
    done
} > "$include/netfilter.yaml"
