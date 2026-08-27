#!/bin/bash

set -euo pipefail

apt-get update -y

RECIPE_PARAM_RUNTIME=${RECIPE_PARAM_RUNTIME:-"podman"}
if [[ "$RECIPE_PARAM_RUNTIME" == "podman" ]]; then
    apt-get install -y podman podman-docker
fi
