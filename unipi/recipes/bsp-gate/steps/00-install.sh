#!/bin/bash
set -euo pipefail

install -Dm644 "${RECIPE_DIR}/files/rugix-bsp.toml" \
    "${RUGIX_LAYER_DIR}/bsp/rugix-bsp.toml"

# Generate `boot.scr` from `/etc/bootcmd.d` fragments (provided by
# `unipi-u-boot`). U-Boot's `bootflow scan -b` finds it on the bootable
# partition and executes it to load the kernel + dtb/overlays.
if [ -f /etc/bootcmd.d/Makefile ]; then
    make -C /etc/bootcmd.d force
fi
