#!/usr/bin/env bash
# Build the ARM64 debug APK from a Kobalt OSS checkout.
set -euo pipefail
source "$(dirname "$0")/source.sh" android
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_NDK_ROOT="$ANDROID_HOME/ndk/27.2.12479018"
export JAVA_HOME="${JAVA_HOME:-$ANDROID_HOME/jdk/jdk-21.0.12.1+1/Contents/Home}"
export QT_HOST_PATH="${QT_HOST_PATH:-$HOME/Qt/6.11.3/macos}"
export QT_ANDROID_ARM64_PATH="${QT_ANDROID_ARM64_PATH:-$HOME/Qt/6.11.3/android_arm64_v8a}"
export KOBUILD_ANDROID_BUILD_TOOLS=36.0.0
export GRADLE_USER_HOME="$PWD/build/gradle"
export ANDROID_USER_HOME="$out/user-home"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"
export KOBALT_ANDROID_HOST_ARCH="$(uname -m)"
export GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.workers.max=${CMAKE_BUILD_PARALLEL_LEVEL:-2} -Dorg.gradle.daemon=false"
test -x "$JAVA_HOME/bin/java"
test -x "$QT_HOST_PATH/bin/androiddeployqt"
test -d "$ANDROID_NDK_ROOT"
cmake -DOUTPUT="$out/user-folders-tests" -P cmake/android/check-user-folders.cmake
# Keep debug line tables usable without embedding the machine's checkout,
# dependency cache or SDK installation paths in the distributed APK.
cache=$(cmake -P dependencies/cache.cmake)
maps="-ffile-prefix-map=$PWD=. -ffile-prefix-map=$cache=dependencies"
maps+=" -ffile-prefix-map=$ANDROID_HOME=android-sdk -ffile-prefix-map=$QT_ANDROID_ARM64_PATH=qt-android"
maps+=" -ffile-prefix-map=$QT_HOST_PATH=qt-host"
options+=("-DCMAKE_C_FLAGS=$maps" "-DCMAKE_CXX_FLAGS=$maps")
cmake --preset android -B "$out" -DKOBALT_ANDROID_RELEASE=OFF "${options[@]}" \
    -DKOBALT_SDK_ID="$(uname -s)-$(uname -m)-android-27.2.12479018-qt6.11.3"
cmake --build "$out" --target apk
apk="$out/android-build/build/outputs/apk/debug/android-build-debug.apk"
# Gradle can leave the old reader's entire slot unused when the new library
# grows. Ask Gradle for a fresh signed package only if the ZIP has a large gap.
export LC_ALL=C
max_overhead=$((8 * 1024 * 1024))
apk_overhead() {
    local payload size
    payload=$(unzip -Z -t "$apk" | awk '/bytes compressed/ {print $6}') || return 1
    size=$(wc -c < "$apk") || return 1
    if [[ ! $payload =~ ^[0-9]+$ ]] || (( payload > size )); then
        echo "Cannot determine compressed payload size for $apk" >&2
        return 1
    fi
    echo "$((size - payload))"
}

tasks=(testDebugUnitTest)
backup=
overhead=$(apk_overhead)
if (( overhead > max_overhead )); then
    backup=$(mktemp -d "$out/previous-apk.XXXXXX")
    mv "$apk" "$backup/debug.apk"
    trap 'mv -f "$backup/debug.apk" "$apk"; rmdir "$backup"' EXIT
    tasks+=(packageDebug)
fi
(cd "$out/android-build" && ./gradlew "${tasks[@]}" --no-daemon)
overhead=$(apk_overhead)
if (( overhead > max_overhead )); then
    echo "Final APK has $overhead bytes of ZIP overhead (limit $max_overhead): $apk" >&2
    exit 1
fi
"$ANDROID_HOME/build-tools/$KOBUILD_ANDROID_BUILD_TOOLS/apksigner" verify "$apk"
if [[ -n $backup ]]; then
    trap - EXIT
    unlink "$backup/debug.apk"
    rmdir "$backup"
fi
echo "$apk"
