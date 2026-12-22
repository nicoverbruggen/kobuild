# Build with the matching Linux release directory as the entire context.
FROM docker.io/library/debian:trixie-slim@sha256:d7e12182ce18b85b93007c1dedf31f2d29e01ccf3182cc4017c709b6259bc132 AS base
RUN apt-get update && apt-get install -y --no-install-recommends \
        binutils ca-certificates cmake git libpcre2-16-0 make ninja-build patch pkgconf xz-utils \
    && rm -rf /var/lib/apt/lists/*
ENV KOBUILD_HOME=/opt/kobuild LANG=C.UTF-8

FROM base AS install
COPY . /release/
ARG MANIFEST_SHA256
RUN test -n "$MANIFEST_SHA256" && \
    KOBUILD_RELEASE=/release KOBUILD_MANIFEST_SHA256="$MANIFEST_SHA256" \
        /release/kobuild install kobo kindle pocketbook && \
    rm -rf /opt/kobuild/cache

FROM base
COPY --from=install /opt/kobuild/ /opt/kobuild/
COPY kobuild install.cmake /usr/local/bin/
# Check the final filesystem, including relative links across components.
RUN set -eu; cd "$KOBUILD_HOME/current"; export KOBUILD_ARM_SDK="$PWD/host"; \
    host/bin/clang --version; \
    for version in 5.2.1 6.5.2 6.8.3; do \
        for tool in moc rcc uic; do "tools-$version/libexec/$tool" --version; done; \
    done; \
    for target in qt5 qt6 kindle kindle-softfp pocketbook pocketbook-armhf; do \
        driver="$target/bin/c++"; \
        if [ "$target" = qt5 ]; then driver=qt5/bin/kobo-c++; fi; \
        case "$target" in kindle-softfp|pocketbook) abi=0x5000200 ;; *) abi=0x5000400 ;; esac; \
        echo "Checking $target"; \
        printf '#include <vector>\nint main() { return std::vector<int>().size(); }\n' | \
            "$driver" -std=c++17 -x c++ - -o /tmp/probe; \
        host/bin/llvm-readelf -h /tmp/probe | grep -E "Flags: +$abi$"; \
    done; rm /tmp/probe
WORKDIR /work
CMD ["kobuild"]
