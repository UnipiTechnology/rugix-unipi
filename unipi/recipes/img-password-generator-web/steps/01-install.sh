#!/bin/bash

set -euo pipefail

FACTORY_DEFAULT_PASSWORD="${RECIPE_PARAM_FACTORY_DEFAULT_PASSWORD:-yes}"

if [[ "$FACTORY_DEFAULT_PASSWORD" == y* ]]; then
	install -D -m644 "${RECIPE_DIR}/files/password-generator.html" /boot/firmware/password-generator.html
fi
