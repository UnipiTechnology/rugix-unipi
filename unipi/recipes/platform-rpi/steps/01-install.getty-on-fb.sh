#!/bin/bash

set -euo pipefail

RECIPE_PARAM_GETTY_ON_FB=${RECIPE_PARAM_GETTY_ON_FB:-"yes"}

if [[ "$RECIPE_PARAM_GETTY_ON_FB" == "y"* ]]; then
	install -D -m644 "${RECIPE_DIR}/files/getty-on-fb.override.conf" /etc/systemd/system/getty@tty1.service.d/override.conf
fi

