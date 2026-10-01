#!/bin/sh

set -eu

IMAGE_VERSION=${RECIPE_PARAM_IMAGE_VERSION:-"0.0"}
IMAGE_NAME=${RECIPE_PARAM_IMAGE_NAME:-"unknown"}

UNIPI_INFO_DIR="/usr/share/unipi-info"
mkdir -p "${UNIPI_INFO_DIR}"

UNIPI_IMG_VER_FILE="${UNIPI_INFO_DIR}/unipi_image_version"
UNIPI_IMG_NAME_FILE="${UNIPI_INFO_DIR}/unipi_image_name"


echo "${IMAGE_VERSION}" > "${UNIPI_IMG_VER_FILE}"
echo "${IMAGE_NAME}" > "${UNIPI_IMG_NAME_FILE}"

rm -f "/etc/unipi_image_version" "/etc/unipi_image_name"

ln -s "..$UNIPI_IMG_VER_FILE" "/etc/unipi_image_version"
ln -s "..$UNIPI_IMG_NAME_FILE" "/etc/unipi_image_name"
