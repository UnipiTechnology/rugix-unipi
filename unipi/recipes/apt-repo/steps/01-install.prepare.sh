#!/bin/bash

set -euo pipefail

install -d /etc/apt/apt.conf.d

# speeds up install a bit
cat >/etc/apt/apt.conf.d/99-qemu-speed <<'EOF'
Acquire::Languages "none";
Acquire::PDiffs "false";
Acquire::CompressionTypes::Order:: "zstd::gz::xz";
EOF

cat >/etc/apt/apt.conf.d/99-no-recommends <<'EOF'
APT::Install-Recommends "false";
APT::Install-Suggests "false";
EOF

# Always take the package maintainer's version of a conflicting conffile.
cat >/etc/apt/apt.conf.d/99-dpkg-options <<'EOF'
Dpkg::Options {
   "--force-confnew";
};
EOF

apt-get update -y
