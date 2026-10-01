#!/bin/bash

set -euo pipefail

systemctl enable systemd-networkd.service
systemctl enable systemd-resolved.service

install -D -m644 "${RECIPE_DIR}/files/20-dhcp.network" /etc/systemd/network/20-dhcp.network

# Route DNS through systemd-resolved.
rm -f /etc/resolv.conf
ln -s /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
