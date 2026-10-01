#!/bin/bash
set -euo pipefail

# boot.scr: assembled from /etc/bootcmd.d/src by unipi-u-boot's Makefile. See
# the recipe description for why this runs as the last recipe of the layer.
if [ -f /etc/bootcmd.d/Makefile ]; then
    make -C /etc/bootcmd.d force
fi

# config.txt: RPi firmware boots U-Boot via unipi-u-boot's default config —
# seed it into the firmware directory if the platform has one.
if [[ "${RECIPE_PARAM_CONFIG_TXT:-no}" == "y"* ]]; then
    if [ ! -s /boot/firmware/config.txt ] && [ -s /usr/lib/unipi-u-boot/config.txt ]; then
        install -m 644 /usr/lib/unipi-u-boot/config.txt /boot/firmware/config.txt
    fi
fi
