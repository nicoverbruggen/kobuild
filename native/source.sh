# Source from the Kobalt OSS root. Use the same version and font table as the
# container builds. The host can prepare the table with the desktop Qt preset.
set -euo pipefail
out=${KOBUILD_BUILD_ROOT:-$PWD/build/native}/$1
table=${KOBALT_FONT_TABLE:-build/font-metadata/bundled_font_data.inc}
if [[ ! -s $table || ! -f cmake/source-info.cmake ]]; then
    echo "Run from Kobalt OSS with a prepared bundled_font_data.inc" >&2
    exit 1
fi
mkdir -p "$out"
cmake -E copy_if_different "$table" "$out/bundled_font_data.inc"
info=$(cmake -P cmake/source-info.cmake)
read -r commit modified KOBALT_RESOLVED_VERSION <<< "$info"
KOBALT_BUILD_NUMBER=$(cmake -DPRINT_BUILD_NUMBER=ON -P cmake/source-info.cmake)
export KOBALT_BUILD_NUMBER KOBALT_RESOLVED_VERSION
options=(-DKOBALT_COMMIT="$commit" -DKOBALT_COMMIT_MODIFIED="$modified"
    -DKOBALT_BUILD_NUMBER="$KOBALT_BUILD_NUMBER"
    -DKOBALT_DEPENDENCY_JOBS="${KOBALT_DEPENDENCY_JOBS:-2}")
