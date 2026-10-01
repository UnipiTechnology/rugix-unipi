#!/bin/bash

set -euo pipefail

RECIPE_PARAM_UNIPI_KERNEL_MODULES=${RECIPE_PARAM_UNIPI_KERNEL_MODULES:-"yes"}
RECIPE_PARAM_TPM2_SUPPORT=${RECIPE_PARAM_TPM2_SUPPORT:-"no"}
RECIPE_PARAM_OS_CONFIGURATOR=${RECIPE_PARAM_OS_CONFIGURATOR:-"yes"}
RECIPE_PARAM_FIRMWARE_MISC_NONFREE=${RECIPE_PARAM_FIRMWARE_MISC_NONFREE:-"no"}
RECIPE_PARAM_U_BOOT=${RECIPE_PARAM_U_BOOT:-"yes"}

# Install every selected package in a single apt transaction.
pkgs=(unipi-kernel)
if [[ "$RECIPE_PARAM_U_BOOT" == "y"* ]]; then
	pkgs+=(unipi-u-boot)
fi
if [[ "$RECIPE_PARAM_OS_CONFIGURATOR" == "y"* ]]; then
	# unipi-os-configurator-data contains /etc/apt/sources.list.d/unipi.sources, triggering a conflict, accept mainline always
	pkgs+=(unipi-os-configurator unipi-os-configurator-data)
fi
if [[ "$RECIPE_PARAM_UNIPI_KERNEL_MODULES" == "y"* ]]; then
	pkgs+=(unipi-kernel-modules)
fi
if [[ "$RECIPE_PARAM_TPM2_SUPPORT" == "y"* ]]; then
	pkgs+=(tpm2-tools)
fi
if [[ "$RECIPE_PARAM_FIRMWARE_MISC_NONFREE" == "y"* ]]; then
	pkgs+=(firmware-misc-nonfree)
fi
if [ "${#pkgs[@]}" -gt 0 ]; then
	apt-get -y -o Dpkg::Options::="--force-confnew" install "${pkgs[@]}"
fi

