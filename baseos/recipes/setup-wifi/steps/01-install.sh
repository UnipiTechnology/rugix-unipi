#!/bin/bash

set -euo pipefail

install -D -m644 "${RECIPE_DIR}/files/wpa_supplicant@wlan0.service.d-override.conf" \
    /etc/systemd/system/wpa_supplicant@wlan0.service.d/override.conf

install -D -m600 "${RECIPE_DIR}/files/wpa_supplicant-wlan0.conf" \
    /etc/wpa_supplicant/wpa_supplicant-wlan0.conf

# Start wpa_supplicant tied to wlan0; disable the generic instance.
systemctl enable wpa_supplicant@wlan0
systemctl disable wpa_supplicant 2>/dev/null || true
