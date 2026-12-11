FROM ghcr.io/nicoverbruggen/kobuild@sha256:58a7e2d54140e69d58a114d1324fe3a26a74ca57d6f85220a09316bb1d83ac28
# Keep the prepared ARM hard-float Qt and use the Verta compiler and sysroot.
RUN --mount=from=compiler,target=/inputs mkdir -p /opt/pocketbook-rk && \
    cd /inputs && echo 'b92997a6adb63790562c9116729d620b9fb50cb7d210d0829425702605dc133d  SDK-RK-6.12.tar.gz' | sha256sum -c - && \
    tar -xzf SDK-RK-6.12.tar.gz --strip-components=1 -C /opt/pocketbook-rk
COPY pocketbook-armhf/toolchain.cmake /opt/pocketbook-rk/toolchain.cmake
ENV CMAKE_TOOLCHAIN_FILE=/opt/pocketbook-rk/toolchain.cmake
COPY pocketbook-armhf/check.sh /usr/local/bin/kobuild-check
RUN bash /usr/local/bin/kobuild-check
COPY NOTICE /usr/share/doc/kobuild/NOTICE
