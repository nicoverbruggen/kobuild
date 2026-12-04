FROM ghcr.io/nicoverbruggen/kobuild@sha256:6fa8e42bf3ae422801dc21a277fc1afd79cfc6d6862956dd7bf8c0c0fe33b605 AS host
FROM host AS sources
WORKDIR /usr/src/kobuild/kindle/gcc-runtime
COPY kindle/gcc-runtime-sources.json /tmp/compilers.json
RUN jq '.compiler_archive_sha256=.compiler_archives["arm-pocketbook-linux-gnueabi"] | del(.compiler_archives)' /tmp/compilers.json > manifest.json && \
    jq -r '.archives[] | "\(.sha256)  \(.name)"' manifest.json | sha256sum -c -
FROM amd64/ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends build-essential cmake ninja-build zstd xz-utils perl ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/pocketbook
COPY --from=compiler pocketbook.tar.zst /tmp/pocketbook.tar.zst
RUN echo '3dbd22d7f3f485681ca9e4baef7ed463f540ffeca88fa38ffc51b6d336ec2112  /tmp/pocketbook.tar.zst' | sha256sum -c - && tar xf /tmp/pocketbook.tar.zst && rm /tmp/pocketbook.tar.zst
COPY --from=host /sdk/qt-host /sdk/qt-host
COPY --from=host /usr/src/kobuild/kindle/qtbase-everywhere-src-6.8.3.tar.xz /tmp/
COPY --from=host /usr/src/kobuild/kindle/qtsensors-everywhere-src-6.8.3.tar.xz /tmp/
COPY pocketbook/pocketbook.cmake .
COPY --from=compiler inkview.h hwconfig.h include/
COPY --from=compiler libinkview.so lib/
ENV CMAKE_TOOLCHAIN_FILE=/opt/pocketbook/pocketbook.cmake QT_HOST_PATH=/sdk/qt-host
ARG JOBS=4
COPY --from=host /usr/src/kobuild/kindle/zlib-1.3.1.tar.gz /tmp/
COPY --from=host /usr/src/kobuild/kindle/openssl-3.5.9.tar.gz /tmp/
RUN cd /tmp && tar xf zlib-1.3.1.tar.gz && cmake -S zlib-1.3.1 -B zlib-build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/pocketbook && cmake --build zlib-build --parallel "$JOBS" && cmake --install zlib-build
ENV PATH=/opt/pocketbook/x-tools/arm-pocketbook-linux-gnueabi/bin:$PATH
RUN cd /tmp && tar xf openssl-3.5.9.tar.gz && cd openssl-openssl-3.5.9 && ./Configure linux-armv4 shared no-tests --cross-compile-prefix=arm-pocketbook-linux-gnueabi- --prefix=/opt/pocketbook --libdir=lib -march=armv7-a -mfpu=neon -mfloat-abi=softfp && make -j"$JOBS" && make install_sw
RUN printf '%s\n' '#include <inkview.h>' 'int main(void) { return !GetTaskFramebuffer(GetCurrentTask()); }' >/tmp/inkview.c && arm-pocketbook-linux-gnueabi-gcc -I/opt/pocketbook/include /tmp/inkview.c -L/opt/pocketbook/lib -Wl,--allow-shlib-undefined -linkview -o /tmp/inkview-check
COPY pocketbook/qt-storage.patch pocketbook/qt-elf.patch /tmp/
RUN --mount=type=cache,id=kobuild-pb-softfp-gcc14-qt683,target=/tmp/qt-build,sharing=locked cd /tmp && tar xf qtbase-everywhere-src-6.8.3.tar.xz && patch -d qtbase-everywhere-src-6.8.3 -p1 < qt-storage.patch && patch -d qtbase-everywhere-src-6.8.3 -p1 < qt-elf.patch && cmake -S qtbase-everywhere-src-6.8.3 -B qt-build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/pocketbook/qt -DQT_HOST_PATH=/sdk/qt-host -DCMAKE_C_FLAGS="-march=armv7-a -mfpu=neon -mfloat-abi=softfp -Dstatic_assert=_Static_assert" -DINPUT_openssl=linked -DOPENSSL_ROOT_DIR=/opt/pocketbook -DINPUT_opengl=no -DFEATURE_xcb=OFF -DFEATURE_eglfs=OFF -DFEATURE_dbus=OFF -DFEATURE_glib=OFF -DFEATURE_icu=OFF -DFEATURE_fontconfig=OFF -DFEATURE_sql_sqlite=ON -DFEATURE_system_sqlite=OFF && cmake --build qt-build --parallel "$JOBS" && cmake --install qt-build
RUN cd /tmp && tar xf qtsensors-everywhere-src-6.8.3.tar.xz && cmake -S qtsensors-everywhere-src-6.8.3 -B sensors-build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_TOOLCHAIN_FILE=/opt/pocketbook/qt/lib/cmake/Qt6/qt.toolchain.cmake -DQT_HOST_PATH=/sdk/qt-host && cmake --build sensors-build --parallel "$JOBS" && cmake --install sensors-build
COPY --from=compiler inkview-fixtures.tar.gz /tmp/
RUN mkdir -p /opt/pocketbook/inkview-fixtures && \
    tar -xf /tmp/inkview-fixtures.tar.gz --strip-components=1 -C /opt/pocketbook/inkview-fixtures && \
    rm /tmp/inkview-fixtures.tar.gz
COPY --chmod=755 pocketbook/check-inkview /usr/local/bin/kobuild-check-inkview
COPY pocketbook/check /tmp/sdk-check
COPY pocketbook/check.sh /usr/local/bin/kobuild-check
RUN bash /usr/local/bin/kobuild-check
# Host tools used by Kobalt's dependency recipes and its asset staging step.
RUN apt-get update && apt-get install -y --no-install-recommends git pkg-config unzip && rm -rf /var/lib/apt/lists/*
# Resolve transitive target libraries while linking SDK consumers.
ENV LDFLAGS=-Wl,-rpath-link,/opt/pocketbook/lib

COPY --from=host /usr/share/doc/kobuild/qt-licenses /usr/share/doc/kobuild/qt-licenses
COPY LICENSE NOTICE /usr/share/doc/kobuild/
COPY pocketbook /usr/src/kobuild/pocketbook/recipe
COPY --from=sources /usr/src/kobuild/kindle/gcc-runtime /usr/src/kobuild/pocketbook/gcc-runtime
RUN cd /usr/src/kobuild/pocketbook/gcc-runtime && \
    bzip2 -dc /opt/pocketbook/x-tools/arm-pocketbook-linux-gnueabi/share/arm-pocketbook-linux-gnueabi-ct-ng.config.bz2 > ct-ng.config && \
    arm-pocketbook-linux-gnueabi-g++ -v > compiler-version.txt 2>&1 && \
    grep -F "\"gcc_version\": \"$(arm-pocketbook-linux-gnueabi-g++ -dumpfullversion)\"" manifest.json
