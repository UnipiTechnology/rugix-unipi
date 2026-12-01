#!/bin/bash
# Unipi fork of the core `debian-bootstrap` recipe.
#
# Differences from the core recipe: apt download tuning is applied from the
# first transaction, the apt lists are kept so downstream layers' `apt-get
# update` is a cheap conditional GET instead of a full re-download, and
# ca-certificates is installed up front so apt-repo can reach the HTTPS Unipi
# repository without a separate bootstrap-only update.

set -euo pipefail

case "${RUGIX_ARCH}" in
    "amd64")
        DEBIAN_ARCH="amd64"
        ;;
    "arm64")
        DEBIAN_ARCH="arm64"
        ;;
    "armv7")
        DEBIAN_ARCH="armhf"
        ;;
    "arm")
        DEBIAN_ARCH="armel"
        ;;
    *)
        echo "Unsupported architecture '${RUGIX_ARCH}'."
        exit 1
esac

OPTS=(
    # Keep the package lists: the product layers' system-cleanup removes them
    # from the final image, but while baking they let later layers skip the
    # 10 MB Debian `Packages` re-download.
    "--skip=check/qemu,cleanup/apt/lists"
    "--architectures=${DEBIAN_ARCH}"
    # Download tuning, applied from the first apt transaction.
    '--aptopt=Acquire::Languages "none"'
    '--aptopt=Acquire::PDiffs "false"'
    '--aptopt=Acquire::CompressionTypes::Order:: "zstd::gz::xz"'
    '--aptopt=APT::Install-Recommends "0"'
    '--aptopt=APT::Install-Suggests "0"'
    "--dpkgopt=path-exclude=/usr/share/man/*"
    # The Unipi repository is served over HTTPS; ca-certificates has to be
    # present before apt-repo adds it and runs `apt-get update`.
    # Unipi repo wiring is owned by recipes/apt-repo (product-component aware)
    # and locale defaults by mmdebstrap's native /etc/locale.conf — the
    # duplicate bootstrap-time customize hooks that used to run here only
    # added copies that lost that race, so they were removed.
    "--include=ca-certificates"
    "--include=zstd"
    "--include=login"
    "--include=polkitd"
    # TODO: removing this is a breaking change that should likely be announced or postponed to forky
    "--include=systemd-sysv"
    "--include=udev"
    "--variant=apt"
)
TARGET_MIRROR=""

if [ -n "${RECIPE_PARAM_SNAPSHOT}" ]; then
    TARGET_MIRROR="https://snapshot.debian.org/archive/debian/${RECIPE_PARAM_SNAPSHOT}/"
    OPTS+=("--aptopt=Acquire::Check-Valid-Until=false")
    OPTS+=("--aptopt=Apt::Key::gpgvcommand=/usr/libexec/mmdebstrap/gpgvnoexpkeysig")
    OPTS+=("--include=mmdebstrap")
elif [ -n "${RECIPE_PARAM_MIRROR}" ]; then
    TARGET_MIRROR="deb [trusted=yes] ${RECIPE_PARAM_MIRROR} ${RECIPE_PARAM_SUITE} ${RECIPE_PARAM_COMPONENTS}"
fi

mmdebstrap \
    "${OPTS[@]}" \
    "${RECIPE_PARAM_SUITE}" \
    "${RUGIX_ROOT_DIR}" \
    ${TARGET_MIRROR:+"$TARGET_MIRROR"}
