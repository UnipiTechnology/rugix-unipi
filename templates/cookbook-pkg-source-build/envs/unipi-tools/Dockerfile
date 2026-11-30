FROM debian:trixie

RUN dpkg --add-architecture arm64 && \
    apt-get update && apt-get install -y --no-install-recommends \
        build-essential debhelper dh-autoreconf devscripts \
        crossbuild-essential-arm64 pkg-config systemd-dev curl jq \
        libmodbus-dev:arm64 libsystemd-dev:arm64 \
        libmhash-dev:arm64 libi2c-dev:arm64 && \
    rm -rf /var/lib/apt/lists/*

ENV PKG_CONFIG_PATH=/usr/lib/aarch64-linux-gnu/pkgconfig

WORKDIR /work
