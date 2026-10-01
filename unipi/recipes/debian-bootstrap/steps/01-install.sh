#!/bin/bash
# Configure apt and dpkg so that package installation in subsequent layers and recipes are faster and the resulting taken-up space smaller.

set -euo pipefail

install -d /etc/apt/apt.conf.d

# speeds up install a bit
cat >/etc/apt/apt.conf.d/99-qemu-speed <<'EOF'
Acquire::Languages "none";
Acquire::PDiffs "false";
Acquire::CompressionTypes::Order:: "zstd::gz::xz";
EOF

cat >/etc/apt/apt.conf.d/99-no-recommends <<'EOF'
APT::Install-Recommends "0";
APT::Install-Suggests "0";
EOF

# Always take the package maintainer's version of a conflicting conffile.
cat >/etc/apt/apt.conf.d/99-dpkg-options <<'EOF'
Dpkg::Options {
   "--force-confnew";
};
EOF

# Explicit locale policy for these headless images: bare C. /etc/default/locale
# is shipped by Debian/mmdebstrap tooling as a symlink to /etc/locale.conf —
# without this write the symlink dangles (readers silently fall back to the
# built-in default, but keep every freedesktop-path consumer well-defined).
printf 'LANG=C\n' >/etc/locale.conf
