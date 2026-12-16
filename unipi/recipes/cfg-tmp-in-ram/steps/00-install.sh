#!/bin/bash

set -euo pipefail

RECIPE_PARAM_SIZE=${RECIPE_PARAM_SIZE:-"150m"}

touch /etc/fstab
fstab_tmp="$(mktemp)"
trap 'rm -f "$fstab_tmp"' EXIT

awk 'NF == 0 || $1 ~ /^#/ || $2 != "/tmp"' /etc/fstab > "$fstab_tmp"
cat "$fstab_tmp" > /etc/fstab

cat >> /etc/fstab <<EOF
tmpfs /tmp tmpfs nodev,size=${RECIPE_PARAM_SIZE} 0 0
EOF

