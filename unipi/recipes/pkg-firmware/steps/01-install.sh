#!/bin/bash

set -euo pipefail

RECIPE_PARAM_LED_PROXY=${RECIPE_PARAM_LED_PROXY:-"no"}

if [[ "$RECIPE_PARAM_LED_PROXY" == "y"* ]]; then
	apt-get -y install unipi-firmware-52
fi

RECIPE_PARAM_FWUPDATE_FORCE=${RECIPE_PARAM_FWUPDATE_FORCE:-"no"}

if [[ "$RECIPE_PARAM_FWUPDATE_FORCE" == "y"* ]]; then
	systemctl enable unipifwupdate.service || true
fi
