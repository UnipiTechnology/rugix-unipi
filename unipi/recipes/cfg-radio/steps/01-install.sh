#!/bin/bash

set -euo pipefail

WIFI="${RECIPE_PARAM_WIFI:-no}"
LTE="${RECIPE_PARAM_LTE:-no}"
BT="${RECIPE_PARAM_BLUETOOTH:-no}"

pkgs=()

if [[ "$WIFI" == y* ]]; then
    pkgs+=(wpasupplicant iw)
fi

if [[ "$LTE" == y* ]]; then
    pkgs+=(unipi-lte)
fi

if [[ "$BT" == y* ]]; then
    pkgs+=(bluez-firmware)
fi

if [ "${#pkgs[@]}" -gt 0 ]; then
    pkgs+=(wireless-regdb rfkill)
    apt-get install -y "${pkgs[@]}"

    if update-alternatives --get-selections  | grep -q -Pe '^regulatory.db\s+auto\s+'; then
        update-alternatives --set-selections <<< "regulatory.db manual /lib/firmware/regulatory.db-upstream"
    fi
fi

# needs to be ran after the install
if [[ "$WIFI" == y* ]]; then
    install -D -m644 "${RECIPE_DIR}/files/wpa_supplicant@wlan0.service.d-override.conf" \
        /etc/systemd/system/wpa_supplicant@wlan0.service.d/override.conf

    install -D -m600 "${RECIPE_DIR}/files/wpa_supplicant-wlan0.conf" \
        /etc/wpa_supplicant/wpa_supplicant-wlan0.conf

    # Start wpa_supplicant tied to wlan0; disable the generic instance.
    systemctl enable wpa_supplicant@wlan0
    systemctl disable wpa_supplicant 2>/dev/null || true
fi
