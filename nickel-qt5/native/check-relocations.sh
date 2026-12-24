#!/usr/bin/env bash
# Check that .rel.plt directly follows .rel.dyn. See relocations.ld.
# bash check-relocations.sh READELF FILE...
set -euo pipefail
readelf=$1
shift
for file in "$@"; do
    "$readelf" -dW "$file" | {
        rel='' size='' plt=''
        while read -r _ type value _; do
            case $type in
                '(REL)') rel=$value ;;
                '(RELSZ)') size=$value ;;
                '(JMPREL)') plt=$value ;;
            esac
        done
        if [[ -n $rel && -n $plt ]] && ((rel + size != plt)); then
            echo "Relocation tables are not adjacent: $file" >&2
            exit 1
        fi
    }
done
