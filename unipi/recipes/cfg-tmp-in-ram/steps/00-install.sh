#!/bin/bash

set -euo pipefail

RECIPE_PARAM_SIZE=${RECIPE_PARAM_SIZE:-"150m"}

cat <<EOF > "/etc/fstab"
tmpfs /tmp tmpfs nodev,size=${RECIPE_PARAM_SIZE} 0 0
EOF

