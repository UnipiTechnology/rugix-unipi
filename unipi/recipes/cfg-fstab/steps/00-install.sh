#!/bin/bash

set -euo pipefail

touch /etc/fstab
fstab_tmp="$(mktemp)"
trap 'rm -f "$fstab_tmp"' EXIT

awk 'NF == 0 || $1 ~ /^#/ || ($2 != "/" && $2 != "/boot/firmware")' /etc/fstab > "$fstab_tmp"
cat "$fstab_tmp" > /etc/fstab

cat >> /etc/fstab <<'EOF'
/dev/root / ext4 noatime,nodiratime,discard,x-systemd.growfs 0 0
EOF

if [ -n "${RECIPE_PARAM_FIRMWARE_PARTITION:-}" ]; then
    cat >> /etc/fstab <<EOF
${RECIPE_PARAM_FIRMWARE_PARTITION} /boot/firmware vfat noatime,nodiratime,discard,noauto,x-systemd.automount 0 2
EOF
fi
