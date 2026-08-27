#!/bin/bash

set -euo pipefail


install -D -m644 "${RECIPE_DIR}/files/storage-volatile.conf" /etc/systemd/journald.conf.d/00-storage-volatile.conf
