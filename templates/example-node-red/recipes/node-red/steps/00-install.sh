#!/bin/sh

set -eu

apt-get update -y
# Node.js + npm from Debian; Node-RED from npm (not packaged in Debian).
apt-get install -y nodejs npm

NODE_RED_VERSION="${RECIPE_PARAM_VERSION:-}"
if [ -n "$NODE_RED_VERSION" ]; then
    npm install -g "node-red@${NODE_RED_VERSION}"
else
    npm install -g node-red
fi
