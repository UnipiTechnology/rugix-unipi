#!/bin/bash

set -euo pipefail

install -m 644 -D "${RECIPE_DIR}/files/unipi.asc" "/usr/share/keyrings/unipi_next.asc"

PRODUCT="${RECIPE_PARAM_PRODUCT}"

COMPONENTS="main"

if [ -n "$PRODUCT" ]; then
	COMPONENTS="$COMPONENTS $PRODUCT-main"

	if [ "$PRODUCT" = "neuron" ]; then
		COMPONENTS="$COMPONENTS unimodules-main"
	fi
fi

gen_source() {
	components=$1
	cat <<EOF
Types: deb
URIs: https://repo.unipi.technology/debian
Suites: trixie
Components: $components
Signed-By: /usr/share/keyrings/unipi_next.asc
EOF
}

install -m 644 -D <(gen_source "$COMPONENTS") "/etc/apt/sources.list.d/unipi.sources" 


RECIPE_PARAM_NON_FREE=${RECIPE_PARAM_NON_FREE:-"no"}

if [[ "$RECIPE_PARAM_NON_FREE" == "y"* ]]; then
install -Dm 644 "${RECIPE_DIR}/files/debian-nonfree.sources" "/etc/apt/sources.list.d/debian-nonfree.sources" 
fi

apt-get update -y
