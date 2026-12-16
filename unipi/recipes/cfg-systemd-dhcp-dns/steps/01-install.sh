#!/bin/bash

set -euo pipefail

systemctl enable systemd-networkd.service
systemctl enable systemd-resolved.service


for i in $(find "/lib/systemd/network" -name \*.template -printf "%P\n") ; do
    name=${i%.template}
    TMP=$(mktemp)
    (
    sed '/^#/d' "/lib/systemd/network/$i"
    cat <<EOF
[Network]
DHCP=yes
MulticastDNS=yes
LinkLocalAddressing=fallback

[DHCPv4]
ClientIdentifier=mac
UseHostname=no
EOF
    )  > "$TMP"
    install -D -m644 "$TMP" "/etc/systemd/network/20-$name.network"
    rm "$TMP"
done

install -D -m644 "$RECIPE_DIR/files/50-fallback.network" "/etc/systemd/network/50-fallback.network"

# Route DNS through systemd-resolved.
rm -f /etc/resolv.conf
ln -s /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
