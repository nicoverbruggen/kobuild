#!/usr/bin/env bash
# Resolve the same version for both hosts and the image check.
set -euo pipefail
if [[ $GITHUB_REF == refs/tags/* ]]; then
    tag=${GITHUB_REF#refs/tags/}
    if [[ ! $tag =~ ^v2\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?$ || ${#tag} -gt 110 ]]; then
        echo "Expected a v2 release tag such as v2.0.0 or v2.0.0-rc.1" >&2
        exit 1
    fi
    echo "${tag#v}"
else
    echo "${NATIVE_VERSION:-2.0.0-ci.$GITHUB_SHA}"
fi
