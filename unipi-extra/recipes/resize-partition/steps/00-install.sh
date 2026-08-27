#!/bin/bash

set -euo pipefail

install -D -m755 "${RECIPE_DIR}/files/unipi-resize-partition.sh" "/usr/lib/unipi/unipi-resize-partition.sh"
install -D -m644 "${RECIPE_DIR}/files/unipi-resize-partition.service" "/etc/systemd/system/unipi-resize-partition.service"
install -D -m644 "${RECIPE_DIR}/files/populate@.service" "/etc/systemd/system/populate@.service"

systemctl enable unipi-resize-partition.service


