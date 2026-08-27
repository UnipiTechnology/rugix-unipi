#!/usr/bin/env sh
# shellcheck shell=sh
#
# Unipi BaseOS project bootstrapper.
#
# Usage:
#   curl -fsSL <url>/bootstrap.sh | sh
#   curl -fsSL <url>/bootstrap.sh | sh -s -- my-project
#   ./bootstrap.sh [project-name]
#
# Creates a self-contained Rugix Bakery project that builds an Unipi BaseOS
# image (the Docker-enabled edge example). The shared recipe repositories
# (unipi, unipi-extra, baseos, rugix-extra) are pulled in automatically by
# Rugix Bakery on the first build — you do NOT need to clone this repository
# yourself. The generated project is your own; put it under your version
# control and customize freely.

set -eu

PROJECT_NAME="${1:-unipi-project}"
RECIPE_URL="${RECIPE_URL:-https://github.com/UnipiTechnology/unipi-images-rugix.git}"
RECIPE_BRANCH="${RECIPE_BRANCH:-main}"
RUGIX_EXTRA_BRANCH="${RUGIX_EXTRA_BRANCH:-v0.9}"

need() { command -v "$1" >/dev/null 2>&1 || { echo "error: required command not found: $1" >&2; exit 1; }; }
need curl
need git
need unzip

PROJECT_DIR="$PROJECT_NAME"
if [ -e "$PROJECT_DIR" ]; then
    echo "error: '$PROJECT_DIR' already exists" >&2
    exit 1
fi

echo ">>> Bootstrapping Unipi BaseOS project '$PROJECT_DIR'"

mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

# The GitHub archive endpoint is the fast path, but it only exists for GitHub
# URLs; anything else (e.g. a local checkout) is cloned with git directly.
src=""
case "$RECIPE_URL" in
    *://github.com/*)
        slug=${RECIPE_URL#*://github.com/}
        slug=${slug%.git}
        zurl="https://github.com/${slug}/archive/refs/heads/${RECIPE_BRANCH}.zip"
        echo ">>> downloading template..."
        if curl -fsSL "$zurl" -o "$tmp/template.zip" 2>/dev/null \
            && unzip -q "$tmp/template.zip" -d "$tmp" 2>/dev/null; then
            src=$(ls -d "$tmp"/*/ 2>/dev/null | head -n1)
        fi
        ;;
esac

if [ -z "$src" ]; then
    echo ">>> falling back to git clone --depth 1..."
    git clone --quiet --depth 1 --branch "$RECIPE_BRANCH" "$RECIPE_URL" "$tmp/repo" >/dev/null
    src="$tmp/repo"
fi

if [ -z "$src" ] || [ ! -d "$src/examples" ]; then
    echo "error: could not locate 'examples/' in the fetched template" >&2
    exit 1
fi

echo ">>> copying example layers and recipes..."
cp -R "$src/examples/layers"  ./layers
cp -R "$src/examples/recipes" ./recipes

RUN_BUILDER_URL="${RUN_BUILDER_URL:-https://raw.githubusercontent.com/UnipiTechnology/unipi-images-rugix/refs/heads/main/baseos/run-builder}"
echo ">>> downloading run-builder wrapper..."
curl -fsSL "$RUN_BUILDER_URL" -o run-builder
chmod +x run-builder

cat > rugix-bakery.toml <<EOF
# Rugix Bakery project configuration.
#
# The shared recipe repositories below are fetched automatically by Rugix
# Bakery on the first build (into .rugix/). The layers and recipes under
# ./layers and ./recipes are part of this project — edit them freely.

[repositories]
rugix-extra = { git = "https://github.com/rugix/rugix-extra.git", branch = "$RUGIX_EXTRA_BRANCH" }
unipi = { git = "$RECIPE_URL", branch = "$RECIPE_BRANCH", dir = "unipi" }
unipi-extra = { git = "$RECIPE_URL", branch = "$RECIPE_BRANCH", dir = "unipi-extra" }
baseos = { git = "$RECIPE_URL", branch = "$RECIPE_BRANCH", dir = "baseos" }

[systems.baseos-docker-edge]
layer = "docker-edge"
architecture = "arm64"
target = "bsp"
# Add "swu" to get the update bundle
packagings = []
EOF

cat > .gitignore <<'EOF'
build/
.rugix/
EOF

echo ">>> initializing git repository..."
git init -q
git add -A
git commit -q -m "Initial commit: Unipi BaseOS rugix template" 2>/dev/null \
    || echo "    (git commit skipped — configure your user.name/user.email and commit manually)"


cat <<EOF

>>> Done. Created '$PROJECT_DIR'.

Next steps:
  cd $PROJECT_DIR
  ./run-builder build baseos-docker-edge
EOF
