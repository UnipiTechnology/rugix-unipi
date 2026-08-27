#!/bin/bash

set -euo pipefail

install -D -m644 "${RECIPE_DIR}/files/regenerate_ssh_host_keys.service" /etc/systemd/system/regenerate_ssh_host_keys.service
install -D -m644 "${RECIPE_DIR}/files/check-mac" /etc/ssh/check-mac
install -D -m644 "${RECIPE_DIR}/files/override.conf" /etc/systemd/system/sshd-keygen.service.d/override.conf

systemctl enable regenerate_ssh_host_keys.service

rm -f /etc/ssh/ssh_host_*
