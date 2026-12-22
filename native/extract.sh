#!/usr/bin/env bash
# Runs inside the pinned read-only image. Copy target headers, runtime files
# and GCC support objects. No programs from the Linux host go into the SDK.
set -euo pipefail
shopt -s nullglob
target=$1
triple=$2
qt=/sdk/qt
case $target in
    qt6)
        qt=/tc/arm-kobo-linux-gnueabihf/qt6
        tc=/usr
        gcc=/usr/lib/gcc-cross/$triple/11
        root=/usr/$triple
        cxx=$root/include/c++/11 ;;
    kindle|kindle-softfp) tc=/sdk/x-tools/$triple ;;
    pocketbook) tc=/opt/pocketbook/x-tools/$triple; qt=/opt/pocketbook/qt ;;
    pocketbook-armhf) tc=/opt/pocketbook-rk ;;
esac
if [[ $target != qt6 ]]; then
    root=$tc/$triple/sysroot
    versions=("$tc/lib/gcc/$triple/"*)
    gcc=${versions[0]}
    cxx=$(dirname "$(dirname "$(find "$tc" -name c++config.h -print -quit)")")
    cxx=${cxx%/*}
fi
# Only rewrite member names. Preserve relative library links as stored.
args=(--transform=flags=rh --exclude='*-gdb.py')
files=()
map_tree() {
    local origin=${1#/} dest=$2
    shift 2
    args+=("--transform=s|^$origin/|$dest/|")
    for path in "$@"; do files+=("${path#/}"); done
}
cd /
map_tree "$qt" qt "$qt"/{include,lib/cmake,mkspecs} "$qt"/lib/libQt6*.so* "$qt"/lib/libQt6Bundled*.a
if [[ $target == pocketbook* ]]; then files+=("${qt#/}/lib/libQt6FbSupport.a"); fi
map_tree "$gcc" gcc "$gcc"/crt*.o "$gcc"/libgcc*.a
map_tree "$cxx" cxx "$cxx"/*
if [[ $target == qt6 ]]; then
    for include in "$root"/include/*; do
        if [[ $include != "$root/include/c++" ]]; then files+=("${include#/}"); fi
    done
    map_tree "$root/include" sysroot/usr/include
    map_tree "$root/lib" sysroot/usr/lib "$root"/lib/{*.so*,*crt*.o,*nonshared.a,libdl.a,libpthread.a,librt.a}
    map_tree /usr/include sysroot/usr/include /usr/include/{zconf.h,zlib.h,png*.h,libpng16,EGL,GLES2,KHR,xkbcommon}
    map_tree /usr/lib/$triple sysroot/usr/lib /usr/lib/"$triple"/lib{png*,z,EGL,GLESv2,xkbcommon}.so* \
        /usr/lib/"$triple"/pkgconfig/xkbcommon.pc
else
    files+=("${qt#/}"/plugins/{imageformats,sqldrivers,tls})
    if [[ $target == pocketbook-armhf ]]; then
        # Rockchip's /lib aliases /usr/lib. Omit unrelated multimedia SDKs.
        map_tree "$root" sysroot "$root"/usr/include/{*.h,asm,asm-generic,bits,et,gnu,libpng16,linux,net,netinet,sys} \
            "$root"/usr/lib/{*crt*.o,*nonshared.a,ld-linux*.so*,libdl.a,libpthread.a,librt.a} \
            "$root"/usr/lib/lib{c,dl,m,pthread,rt,stdc++,gcc_s,atomic,resolv,util}.so*
    else
        map_tree "$root" sysroot "$root"/usr/include "$root"/lib/*.so* "$root"/usr/lib/{*.so*,*crt*.o,*nonshared.a}
    fi
    if [[ $target == pocketbook ]]; then
        map_tree /opt/pocketbook runtime /opt/pocketbook/include /opt/pocketbook/lib/lib{inkview,z,ssl,crypto}.so*
    else
        map_tree /sdk/runtime runtime /sdk/runtime/include /sdk/runtime/lib/libz.so*
        map_tree /sdk/openssl openssl /sdk/openssl/lib/lib{ssl,crypto}.so*
    fi
    if [[ $target == pocketbook-armhf ]]; then
        files+=("${root#/}"/usr/local/include "${root#/}"/usr/local/lib/libinkview.so*)
    fi
fi
map_tree /usr/share/doc/kobuild licenses /usr/share/doc/kobuild/*
# The PocketBook sysroot has read-only directories. The owner must be able
# to replace duplicate files with hard links and clean up partial installs.
tar --mode=u+rwX -cf - "${args[@]}" "${files[@]}"
