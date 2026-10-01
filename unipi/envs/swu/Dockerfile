FROM debian:trixie

# Frozen-format note: make-swu.sh pins LC_ALL=en_US.UTF-8 — zip member
# enumeration is collation-dependent — so the locale must be generated here.
# tar, gzip, and sfdisk come from essential packages. `swugenerator` renders
# the sw-description, injects per-artifact sha256 hashes and packs the .swu
# cpio containers.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      zip cpio pigz fdisk python3 jq locales swugenerator \
 && rm -rf /var/lib/apt/lists/* \
 && sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen \
 && locale-gen

ENV LC_ALL=en_US.UTF-8

WORKDIR /work
