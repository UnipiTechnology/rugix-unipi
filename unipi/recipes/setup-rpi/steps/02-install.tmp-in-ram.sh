#!/bin/bash

set -euo pipefail

RECIPE_PARAM_TMP_IN_RAM=${RECIPE_PARAM_TMP_IN_RAM:-"no"}

if [[ "$RECIPE_PARAM_TMP_IN_RAM" == "y"* ]]; then
	cat <<EOF > "/etc/fstab"
tmpfs /tmp tmpfs nodev,size=150m 0 0
EOF
fi

