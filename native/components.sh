#!/usr/bin/env bash
# Stage the standalone Qt 5 kit as three independent release components.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd -P)
sdk=$(cd "${1:?Expected standalone SDK}" && pwd -P)
mkdir -p "${2:?Expected component directory}"
root=$(cd "$2" && pwd -P)
host=$root/host
tools=$root/tools-5.2.1
qt=$root/qt5
mkdir "$host" "$tools" "$qt"
mkdir "$host/bin" "$host/licenses" "$qt/bin"
cp -R "$sdk/lib" "$host/"
cp -R "$sdk/licenses/llvm" "$host/licenses/"
for file in "$sdk"/bin/*; do
    name=${file##*/}
    case $name in kobo-*|*.sh) continue ;; esac
    cp -P "$file" "$host/bin/"
    ln -s "../../host/bin/$name" "$qt/bin/$name"
done
if [[ -f $sdk/licenses/tar-COPYING ]]; then
    cp "$sdk/licenses/tar-COPYING" "$host/licenses/"
fi
ln -s ../host/lib "$qt/lib"
cp -R "$sdk/sysroot/usr/bin" "$tools/libexec"
cp -R "$sdk/licenses/qt" "$tools/licenses"
cp -R "$sdk"/{gcc,include,cxx-compat.h,target-image} "$qt/"
mkdir -p "$qt/sysroot/usr" "$qt/licenses"
cp -R "$sdk/sysroot/lib" "$qt/sysroot/"
cp -R "$sdk/sysroot/usr/"{include,lib,mkspecs,plugins} "$qt/sysroot/usr/"
ln -s ../../../tools-5.2.1/libexec "$qt/sysroot/usr/bin"
for file in "$sdk"/licenses/*; do
    case ${file##*/} in tar-COPYING|llvm) continue ;; esac
    cp -R "$file" "$qt/licenses/"
done
recipe=$here/../nickel-qt5/native
install -m 755 "$recipe/compiler" "$qt/bin/kobo-cc"
ln -s kobo-cc "$qt/bin/kobo-c++"
install -m 755 "$recipe"/{check-elf,check-relocations,kobalt}.sh "$qt/bin/"
cp "$recipe/toolchain.cmake" "$qt/"
echo "$(uname -s)-$(uname -m)" > "$host/platform"
for part in "$host" "$tools" "$qt"; do
    cmake -Droot="$part" -P "$here/index.cmake"
done
