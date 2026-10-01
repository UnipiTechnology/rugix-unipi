#!/bin/bash

set -euo pipefail

USERNAME="${RECIPE_PARAM_USERNAME:-unipi}"
FACTORY_DEFAULT_PASSWORD="${RECIPE_PARAM_FACTORY_DEFAULT_PASSWORD:-yes}"
PASSWORD="${RECIPE_PARAM_PASSWORD:-}"
AUTHORIZED_KEYS="${RECIPE_PARAM_AUTHORIZED_KEYS:-}"

# A build-time `password` and first-boot `factory_default_password` provisioning
# are mutually exclusive: the factory flow expects a locked account to overwrite.
if [[ "$FACTORY_DEFAULT_PASSWORD" == y* ]] && [ -n "$PASSWORD" ]; then
    echo "error: `password` and `factory_default_password` are mutually exclusive" >&2
    echo "       (a build-time password would be clobbered by the first-boot factory flow)" >&2
    exit 1
fi

# --- Account ---------------------------------------------------------------

# Create the user (idempotent). --disabled-password leaves the account locked.
adduser --disabled-password --gecos "" "$USERNAME" 2>/dev/null || true

# Hardware access groups (Unipi conventions); tolerate pre-existing ones.
for g in i2c spi gpio dialout; do
    groupadd -r "$g" 2>/dev/null || true
done

usermod -a -G i2c,spi,gpio,dialout,sudo "$USERNAME" || true

# Passwordless sudo for the user.
install -D -m440 /dev/stdin "/etc/sudoers.d/${USERNAME}" <<EOF
${USERNAME} ALL=(ALL) ALL
EOF

# Optional build-time password.
if [ -n "$PASSWORD" ]; then
    if printf '%s' "$PASSWORD" | grep -q '^|[[:digit:]]|'; then
        # Pre-hashed crypt: convert the |<n>| prefix to $<n>$.
        PW=$(printf '%s' "$PASSWORD" | sed 's/|/$/g')
        printf '%s:%s\n' "$USERNAME" "$PW" | chpasswd -e
    else
        # Plaintext: let chpasswd hash with the system default method.
        printf '%s:%s\n' "$USERNAME" "$PASSWORD" | chpasswd
    fi
fi

# Optional authorized SSH keys.
if [ -n "$AUTHORIZED_KEYS" ]; then
    install -d -m700 "/home/${USERNAME}/.ssh"
    printf '%s\n' "$AUTHORIZED_KEYS" > "/home/${USERNAME}/.ssh/authorized_keys"
    chown -R "${USERNAME}:${USERNAME}" "/home/${USERNAME}/.ssh"
fi

# --- Factory default password (first-boot provisioning from GPP) -----------

if [[ "$FACTORY_DEFAULT_PASSWORD" == y* ]]; then
    install -D -m755 "${RECIPE_DIR}/files/unipi-defpass" /usr/lib/unipi/unipi-defpass
    install -D -m644 "${RECIPE_DIR}/files/unipi-default-password.service" \
        /etc/systemd/system/unipi-default-password.service

    # `unipicheck.path` waits for the factory data to appear (provided by
    # `unipi-os-configurator` from the BSP layer); ship it if the package
    # didn't already, otherwise just enable it.
    if [ -f "/usr/lib/systemd/system/unipicheck.path" ]; then
        systemctl enable unipicheck.path
    else
        install -D -m644 "${RECIPE_DIR}/files/unipicheck.path" \
            /etc/systemd/system/unipicheck.path
    fi

    systemctl enable unipi-default-password.service
fi
