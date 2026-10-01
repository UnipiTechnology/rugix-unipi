FROM debian:trixie


RUN apt-get update
RUN apt-get install -y --no-install-recommends \
      zip cpio pigz fdisk python3 jq locales swugenerator
RUN rm -rf /var/lib/apt/lists/*

# Frozen-format note: make-swu.sh pins LC_ALL=en_US.UTF-8 — zip member
# enumeration is collation-dependent — so the locale must be generated here.
RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen 
RUN locale-gen

ENV LC_ALL=en_US.UTF-8

WORKDIR /work
