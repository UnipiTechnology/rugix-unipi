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

rm -rf /usr/share/man/*
rm -rf /usr/share/info/*
