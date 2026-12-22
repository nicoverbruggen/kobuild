# Reuse the pinned JDK, Qt, SDK, NDK and Gradle distribution in place.
FROM ghcr.io/nicoverbruggen/kobuild@sha256:d42aac6284da20c197d8ebcd9e17629e6e47842e5d00279523e3abb91cc95d5e
ENV KOBUILD_HOME=/opt/kobuild
COPY kobuild install.cmake /usr/local/bin/
COPY bin.tar.xz manifest.json /opt/kobuild/release/
ARG MANIFEST_SHA256
RUN test -n "$MANIFEST_SHA256" && \
    KOBUILD_RELEASE=/opt/kobuild/release KOBUILD_MANIFEST_SHA256="$MANIFEST_SHA256" \
        kobuild install android
WORKDIR /work
CMD ["kobuild"]
