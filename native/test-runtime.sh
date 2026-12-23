#!/usr/bin/env bash
# Inside a pinned Kobo image, collect the non-Qt libraries needed by the tests.
# Both images run tests with the cross libc, including firmware 4.
set -euo pipefail
case $1 in
    test-qt5) prefix=/tc/qt5/sysroot/usr; major=5 ;;
    test-qt6) prefix=/tc/arm-kobo-linux-gnueabihf/qt6; major=6 ;;
    *) exit 2 ;;
esac
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$out"
mkdir lib notices
dpkg-query -W -f='${binary:Package} ${Version}\n' | LC_ALL=C sort > notices/packages
cp -L /usr/share/common-licenses/* notices/
libraries=("$prefix/lib"/libQt"$major"{Core,Gui,Widgets,Sql,Network,DBus,Sensors}.so."$major"
    "$prefix/plugins/sqldrivers/libqsqlite.so" "$prefix/plugins/platforms/libqoffscreen.so")
declare -A seen
needed=(ld-linux-armhf.so.3 libgcc_s.so.1 libstdc++.so.6 libc.so.6 libm.so.6 libdl.so.2 libpthread.so.0)
while (( ${#libraries[@]} )); do
    deps=$(arm-linux-gnueabihf-readelf -d "${libraries[@]}" | awk -F'[][]' '/\(NEEDED\)/ {print $2}' | sort -u)
    libraries=()
    for name in "${needed[@]}" $deps; do
        [[ -z ${seen[$name]:-} ]] || continue
        seen[$name]=1
        for dir in "$prefix/lib" /usr/arm-linux-gnueabihf/lib /usr/lib/arm-linux-gnueabihf /lib/arm-linux-gnueabihf; do
            file=$dir/$name
            [[ -f $file ]] || continue
            libraries+=("$file")
            if [[ $name != libQt* ]]; then
                cp -L "$file" "lib/$name"
                echo "$name $file" >> notices/libraries
                if [[ $file != /tc/* ]]; then
                    # Ubuntu may list /usr/lib under /lib in the package database.
                    real=$(readlink -f "$file")
                    owner=$(dpkg-query -S "$real" 2>/dev/null || dpkg-query -S "${real#/usr}")
                    package=${owner%%:*}
                    cp -L "/usr/share/doc/$package/copyright" "notices/$package.copyright"
                fi
            fi
            break
        done
        [[ -f $file ]] || { echo "Missing $name in $1" >&2; exit 1; }
    done
    needed=()
done
if [[ $major == 6 ]]; then
    cp -R /usr/share/fonts/truetype/dejavu fonts
    cp /usr/share/doc/fonts-dejavu-core/copyright fonts/LICENSE
    mkdir locale
    cp -RL /usr/lib/locale/C.utf8 locale/
    cat > fonts.conf <<'EOF'
<fontconfig>
  <dir prefix="relative">fonts</dir>
  <cachedir prefix="xdg">fontconfig</cachedir>
  <alias><family>sans-serif</family><prefer><family>DejaVu Sans</family></prefer></alias>
  <alias><family>serif</family><prefer><family>DejaVu Serif</family></prefer></alias>
  <alias><family>monospace</family><prefer><family>DejaVu Sans Mono</family></prefer></alias>
</fontconfig>
EOF
fi
tar -cf - *
