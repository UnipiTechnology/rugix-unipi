#!/bin/bash
set -euo pipefail

install -Dm644 "${RECIPE_DIR}/files/rugix-bsp.toml" \
    "${RUGIX_LAYER_DIR}/bsp/rugix-bsp.toml"

if [ -f /etc/bootcmd.d/Makefile ]; then
    make -C /etc/bootcmd.d force
fi
