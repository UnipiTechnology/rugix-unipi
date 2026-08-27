#!/bin/bash

set -euo pipefail

# Disable systemd's predictable interface naming -> keep kernel ethX names.
install -d /etc/systemd/network
ln -sf /dev/null /etc/systemd/network/99-default.link
# Also restore ethX names for USB network cards (by default named by MAC).
ln -sf /dev/null /etc/systemd/network/73-usb-net-by-mac.link
