#!/bin/bash

set -euo pipefail

RECIPE_PARAM_GETTY_ON_FB=${RECIPE_PARAM_GETTY_ON_FB:-"yes"}

if [[ "$RECIPE_PARAM_GETTY_ON_FB" == "y"* ]]; then
	install -D -m644 "${RECIPE_DIR}/files/getty-on-fb.override.conf" /etc/systemd/system/getty@tty1.service.d/override.conf
	install -D -m644 "${RECIPE_DIR}/files/99-systemd-fb0.rules" /etc/udev/rules.d/99-systemd-fb0.rules
	install -d /etc/systemd/system/dev-fb0.device.wants
	ln -sfn /usr/lib/systemd/system/getty@.service \
		/etc/systemd/system/dev-fb0.device.wants/getty@tty1.service
	rm -f /etc/systemd/system/getty.target.wants/getty@tty1.service
fi

