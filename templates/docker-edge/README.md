# Docker on Edge

Custom-software example: BaseOS for Unipi Edge (arm64) plus a project-local
recipe installing Podman with its Docker compatibility symlink.

## Files

- `rugix-bakery.toml` — system declaration
- `layers/docker-edge.toml` — layer: `unipi/baseos-edge` + the `pkg-docker` recipe
- `recipes/pkg-docker/` — recipe: `apt-get install podman podman-docker`

## Build

```sh
./run-bakery bake image docker-edge
```

Expected output: `build/docker-edge/system.img`.

## What this demonstrates

The standard custom-software path: project-local recipe → project-local layer
(parent = BaseOS) → system declaration. See the cookbook in the template
repository (`docs/cookbook/`) for the underlying recipes.
