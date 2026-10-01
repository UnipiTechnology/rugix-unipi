#!/bin/bash

set -euo pipefail

install -D -m644 "${RECIPE_DIR}/files/override.conf" \
    /etc/systemd/system/systemd-networkd-wait-online.service.d/override.conf
