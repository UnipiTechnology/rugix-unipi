#!/bin/sh
set -eu

apt-get update -y
apt-get install -y --allow-downgrades "$RECIPE_INPUTS_DIR"/packages/*.deb
dpkg -L unipi-firmware-tools
