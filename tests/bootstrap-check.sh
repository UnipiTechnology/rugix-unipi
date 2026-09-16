#!/bin/bash
# End-to-end bootstrap check.
#
# Verifies that a project can be bootstrapped from this repository with
# `bootstrap.sh` and then built with rugix-bakery, exactly as an external user
# would get it. Run by .github/workflows/bootstrap-check.yml; also runnable by
# hand from the repository root.
#
# The bake is run against a throwaway copy of *this* checkout whose repository
# manifests have been retargeted to it (RECIPE_URL + RECIPE_BRANCH), so the check
# exercises the revision under test — a pull request branch, or `main` — rather
# than whatever `main` currently contains.
#
# Usage: tests/bootstrap-check.sh [project-dir]     (default: ci-project)
#
# Environment:
#   RUGIX_BAKERY_IMAGE  bakery container image (default: the downstream ghcr image)
#   RECIPE_BRANCH       branch of this repository to bake (default: main). CI sets
#                       it to the pull request branch (or `main` on pushes) so the
#                       whole source graph resolves to the revision under test.
#                       The manifests are retargeted to it; see below.
#   SYSTEM              example system to build (default: baseos-docker-edge)
#   DOCKER              container runtime (default: rootless podman, falling
#                       back to docker; with docker the check must run as root)
#
# Requires: rootless podman (preferred) or docker (run as root), git, tar.

set -euo pipefail

cd "$(dirname "$0")/.."

PROJECT="${1:-ci-project}"
SYSTEM="${SYSTEM:-baseos-docker-edge}"
RECIPE_BRANCH="${RECIPE_BRANCH:-main}"
RUGIX_BAKERY_IMAGE="${RUGIX_BAKERY_IMAGE:-ghcr.io/unipitechnology/rugix-bakery:branch-unipi-downstream}"
export RUGIX_BAKERY_IMAGE RECIPE_BRANCH

# Prefer rootless podman
if [ -z "${DOCKER:-}" ]; then
    if command -v podman >/dev/null 2>&1; then
        DOCKER=podman
    else
        DOCKER=docker
    fi
fi
export DOCKER

if ! command -v "$DOCKER" >/dev/null 2>&1; then
    echo "error: $DOCKER not found — the bootstrap check bakes the project in the bakery container" >&2
    exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM
recipe_src="$tmp/recipes"
mkdir -p "$recipe_src"
# The bake resolves our repository from the copy, not from GitHub: everything the
# check needs is in this checkout.
RECIPE_URL="$recipe_src"
export RECIPE_URL

echo ">>> preparing the recipe source under test..."
# Copy the working tree (minus VCS metadata and build output) rather than using
# `git archive`, so locally uncommitted changes are exercised too.
tar -C "$PWD" --exclude=.jj --exclude=.git --exclude=build --exclude=.rugix -cf - . \
    | tar -C "$recipe_src" -xf -

# process repository urls to match the local checkout
recipe_url_esc=$(printf '%s' "$RECIPE_URL" | sed 's/[&#\\]/\\&/g')
recipe_branch_esc=$(printf '%s' "$RECIPE_BRANCH" | sed 's/[&#\\]/\\&/g')
manifest="$recipe_src/baseos/rugix-repository.toml"
if [ "$(grep -c 'git = "https://github\.com/UnipiTechnology/unipi-images-rugix\.git", branch = "main"' "$manifest")" -eq 0 ]; then
    echo "error: no 'branch = \"main\"' declaration of our repository in" >&2
    echo "       baseos/rugix-repository.toml — cannot retarget it to" >&2
    echo "       ${RECIPE_URL} (branch ${RECIPE_BRANCH})" >&2
    exit 1
fi
sed -i -E \
    "s#git = \"https://github\.com/UnipiTechnology/unipi-images-rugix\.git\", branch = \"main\"#git = \"${recipe_url_esc}\", branch = \"${recipe_branch_esc}\"#g" \
    "$manifest"

# Make the copy a Git repository on a branch named after RECIPE_BRANCH; both
# bootstrap.sh and the bakery container clone it by that branch name.
git -C "$recipe_src" init -q
generated() {
    git -C "$recipe_src" -c user.name=bootstrap-check -c user.email=bootstrap-check@invalid \
        -c commit.gpgsign=false "$@"
}
generated add -A
generated commit -qm "recipe source under test"
git -C "$recipe_src" branch -M "$RECIPE_BRANCH"

# Point the bootstrap at the copy. run-builder only bind-mounts the project
# directory, so mount the copy at the same absolute path to make it reachable
# from inside the bakery container (which resolves the source with git).
DOCKER_FLAGS="${DOCKER_FLAGS:-} -v $recipe_src:$recipe_src"
export DOCKER_FLAGS

rm -rf "$PROJECT"

# Rootless podman already maps the invoking user to root inside the container,
# so no --user is needed and the build output stays owned by the invoking user.
# The container needs a real chroot (euid 0); as non-root, docker would silently
# fall back to fakechroot and fail, so refuse that combination up front.
if [ "$DOCKER" = docker ] && [ "$(id -u)" != 0 ]; then
    echo "error: docker builds require root — the container needs a real chroot." >&2
    echo "       Use rootless podman, or run this script under sudo." >&2
    exit 1
fi

# Use the run-builder of *this* checkout rather than the copy published on the
# default branch, so a broken wrapper is caught before it reaches users.
RUN_BUILDER_URL="file://$(pwd)/baseos/run-builder"
export RUN_BUILDER_URL

echo ">>> Bootstrapping project '${PROJECT}' from ${RECIPE_URL} (branch ${RECIPE_BRANCH})..."
sh ./bootstrap.sh "$PROJECT"

echo ">>> Building system '${SYSTEM}' of '${PROJECT}'..."
( cd "$PROJECT" && ./run-builder build "$SYSTEM" )

# The generated example project declares no packagings, so the deliverable is the
# raw system.img. Accept a packaging directory too in case that changes, but
# require that *something* was produced.
BUILD_DIR="${PROJECT}/build/${SYSTEM}"
found=""
for candidate in "${BUILD_DIR}/packaging" "${BUILD_DIR}/system.img"; do
    if [ -e "$candidate" ]; then
        echo "    found ${candidate}"
        found="$candidate"
    fi
done
if [ -z "$found" ]; then
    echo "error: no build output under ${BUILD_DIR} — the bake did not produce an image" >&2
    exit 1
fi

echo ">>> Bootstrap check passed."
