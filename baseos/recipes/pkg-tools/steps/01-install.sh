#!/bin/bash

set -euo pipefail

RECIPE_PARAM_SYSTEM_TOOLS=${RECIPE_PARAM_SYSTEM_TOOLS:-"yes"}
RECIPE_PARAM_NETWORK_TOOLS=${RECIPE_PARAM_NETWORK_TOOLS:-"yes"}
RECIPE_PARAM_UTILITIES=${RECIPE_PARAM_UTILITIES:-"yes"}
RECIPE_PARAM_UNIPI_TOOLS=${RECIPE_PARAM_UNIPI_TOOLS:-"yes"}
RECIPE_PARAM_VIM=${RECIPE_PARAM_VIM:-"yes"}
RECIPE_PARAM_NANO=${RECIPE_PARAM_NANO:-"yes"}
RECIPE_PARAM_MC=${RECIPE_PARAM_MC:-"yes"}

pkgs=()

[[ "$RECIPE_PARAM_SYSTEM_TOOLS"  == y* ]] && pkgs+=(
    procps sudo less fdisk cron lsb-release cpio libpam-systemd
    tzdata btrfs-progs e2fsprogs dosfstools polkitd
)

[[ "$RECIPE_PARAM_NETWORK_TOOLS" == y* ]] && pkgs+=(
    iproute2 openssh-client openssh-server nftables netbase
    bridge-utils net-tools iputils-ping wireguard
)

# General-purpose utilities.
[[ "$RECIPE_PARAM_UTILITIES" == y* ]] && pkgs+=(
    minicom python3-minimal xxd gpiod busybox usbutils wget curl
    evtest logrotate gawk dialog
)

[[ "$RECIPE_PARAM_UNIPI_TOOLS" == y* ]] && pkgs+=(
    mbpoll unipi-modbus-tools unipi-flash-diag
    unipi-firmware-tools unipi-firmware6
)

[[ "$RECIPE_PARAM_VIM"  == y* ]] && pkgs+=(vim)
[[ "$RECIPE_PARAM_NANO" == y* ]] && pkgs+=(nano)
[[ "$RECIPE_PARAM_MC"   == y* ]] && pkgs+=(mc)

if [ "${#pkgs[@]}" -gt 0 ]; then
    apt-get install -y "${pkgs[@]}"
fi
