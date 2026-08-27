#!/bin/bash

set -euo pipefail

RECIPE_PARAM_FWUPDATE_FORCE=${RECIPE_PARAM_FWUPDATE_FORCE:-"no"}

if [[ "$RECIPE_PARAM_FWUPDATE_FORCE" == "y"* ]]; then
	systemctl enable unipifwupdate.service || true
fi

