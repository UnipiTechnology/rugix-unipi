#!/bin/bash

set -euo pipefail

RECIPE_PARAM_LED_PROXY=${RECIPE_PARAM_LED_PROXY:-"no"}

if [[ "$RECIPE_PARAM_LED_PROXY" == "y"* ]]; then
	apt-get -y install unipi-firmware-52
fi
