#!/bin/bash

set -euo pipefail

RECIPE_PARAM_UNIPI_KERNEL_MODULES=${RECIPE_PARAM_UNIPI_KERNEL_MODULES:-"yes"}
RECIPE_PARAM_TPM2_SUPPORT=${RECIPE_PARAM_TPM2_SUPPORT:-"no"}
RECIPE_PARAM_OS_CONFIGURATOR=${RECIPE_PARAM_OS_CONFIGURATOR:-"yes"}
RECIPE_PARAM_FIRMWARE_MISC_NONFREE=${RECIPE_PARAM_FIRMWARE_MISC_NONFREE:-"no"}

if [[ "$RECIPE_PARAM_OS_CONFIGURATOR" == "y"* ]]; then
	# unipi-os-configurator-data contains /etc/apt/sources.list.d/unipi.sources, triggering a conflict, accept mainline always
	apt-get -y -o Dpkg::Options::="--force-confnew" install unipi-os-configurator unipi-os-configurator-data
fi
if [[ "$RECIPE_PARAM_UNIPI_KERNEL_MODULES" == "y"* ]]; then
	apt-get -y install unipi-kernel-modules
fi
if [[ "$RECIPE_PARAM_TPM2_SUPPORT" == "y"* ]]; then
	apt-get -y install tpm2-tools
fi
if [[ "$RECIPE_PARAM_FIRMWARE_MISC_NONFREE" == "y"* ]]; then
	apt-get -y install firmware-misc-nonfree
fi

# Expose image version/name (from Rugix build info) under the traditional
# Unipi paths at boot. Runs every boot so it stays correct across updates.
install -D -m755 "${RECIPE_DIR}/files/unipi-image-version.sh" /usr/lib/unipi/unipi-image-version.sh
install -D -m644 "${RECIPE_DIR}/files/unipi-image-version.service" /etc/systemd/system/unipi-image-version.service
systemctl enable unipi-image-version.service

# if hostname is unipi, then os-configurator correctly sets hostname to the serial number
# users are free to override this in their level using "core/set-hostname"
echo "unipi" > /etc/hostname
