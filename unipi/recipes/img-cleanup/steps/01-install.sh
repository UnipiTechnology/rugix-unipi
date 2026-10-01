#!/bin/bash

set -euo pipefail

apt-get -y purge \
    debconf-i18n \
    apt-utils
apt-get -y --purge autoremove

apt-get -y clean
rm -rf /var/cache/apt/*
rm -rf /var/lib/apt/lists/*
mkdir -p /var/cache/apt/archives/partial /var/lib/apt/lists/partial

# Keep future dpkg operations (remaining layers and on-device apt) equally
# slim: package docs, man/info pages and world locales stay out; English
# locales survive. Without the excludes, the next package install would
# simply restore what the rm-lines below remove.
mkdir -p /etc/dpkg/dpkg.cfg.d
cat >/etc/dpkg/dpkg.cfg.d/99-unipi-diet <<'EOF'
# Installed by unipi/img-cleanup.
path-exclude=/usr/share/doc/*
path-exclude=/usr/share/man/*
path-exclude=/usr/share/info/*
path-exclude=/usr/share/locale/*
path-include=/usr/share/locale/en*
path-include=/usr/share/locale/locale.alias
EOF

rm -rf /usr/share/man/* /usr/share/info/* /usr/share/doc/*
find /usr/share/locale -mindepth 1 -maxdepth 1 -type d ! -name 'en*' -exec rm -rf {} +

# Kernel headers do not belong on the device: module building happens in the
# bakery (platform-unipi-src does not install headers). Safety net in case
# anything reintroduces them.
rm -rf /usr/src/linux-headers-*
