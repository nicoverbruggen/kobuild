# Build with the matching Linux release directory as the entire context.
FROM docker.io/library/debian:trixie-slim@sha256:d7e12182ce18b85b93007c1dedf31f2d29e01ccf3182cc4017c709b6259bc132 AS base
RUN apt-get update && apt-get install -y --no-install-recommends \
        binutils ca-certificates cmake git libpcre2-16-0 make ninja-build patch pkgconf xz-utils \
    && rm -rf /var/lib/apt/lists/*
ENV KOBUILD_HOME=/opt/kobuild

FROM base AS install
COPY . /release/
ARG FAMILY
ARG MANIFEST_SHA256
RUN test -n "$MANIFEST_SHA256" && \
    KOBUILD_RELEASE=/release KOBUILD_MANIFEST_SHA256="$MANIFEST_SHA256" \
        /release/kobuild install "$FAMILY" && \
    rm -rf /opt/kobuild/cache && \
    /opt/kobuild/current/host/bin/clang --version && \
    for generator in /opt/kobuild/current/tools-*/libexec/*; do "$generator" --version; done

FROM base
COPY --from=install /opt/kobuild/ /opt/kobuild/
COPY kobuild install.cmake /usr/local/bin/
WORKDIR /work
CMD ["kobuild"]
