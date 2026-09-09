#!/bin/bash
set -euo pipefail

install -Dm644 "${RECIPE_DIR}/files/rugix-bsp.toml" \
    "${RUGIX_LAYER_DIR}/bsp/rugix-bsp.toml"

if [ -f /etc/bootcmd.d/Makefile ]; then
    make -C /etc/bootcmd.d force
fi

if [ ! -s /boot/firmware/config.txt ] && [ -s /usr/lib/unipi-u-boot/config.txt ]; then
    install -m 644 /usr/lib/unipi-u-boot/config.txt /boot/firmware/config.txt
fi
