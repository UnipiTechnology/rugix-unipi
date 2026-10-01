# Unipi Rugix Recipes

Recipes, layers and rules for building system images for Unipi controllers with [Rugix Bakery](https://rugix.org/docs/bakery).

This repository serves two purposes:

- **A reusable Rugix repository** — board support and BaseOS recipes used by
  custom image projects. Reference it from your project's `rugix-bakery.toml`
  with `[repositories] unipi = { git = "...", branch = "main", dir = "unipi" }`.
- **An upstream project** — the `unipi/` directory itself builds the Unipi
  BaseOS system images and release artifacts.

The goal is to help customers build their own images with their own software.
For that, see the [cookbook](docs/cookbook/README.md).

## Quick start

Create a project from a template. Templates live in `templates/` and are
installed by copying them (Rugix Bakery has no external `--template-repo`
flag — see the init note below):

```sh
# 1. Create a project directory
mkdir my-project && cd my-project
# 2. Fetch run-bakery (latest released version):
curl -sfSL https://github.com/rugix/rugix-bakery/releases/latest/download/run-bakery > run-bakery
chmod +x run-bakery

# 2. Seed a project from a template:
# Use downstream unipi bakery - temporary until latest changes are merged.
export RUGIX_BAKERY_IMAGE=ghcr.io/unipitechnology/rugix-bakery:branch-unipi-downstream
./run-bakery init --template-repo https://github.com/UnipiTechnology/rugix-unipi.git bootstrap-edge

# 3. Build the project
./run-bakery bake system edge --release-version 0.0.0-dev
```

Expected output: `build/edge/` with
`edge.img`, `update-edge.zip`, `sbom-edge.cdx.json` and `sbom-edge.vex.json`.

The cookbook walks through every step in depth and documents common use-cases and problems.
[docs/cookbook/README.md](docs/cookbook/README.md).

## Product lines

| System | Layout | Base layer | Release artifacts |
|---|---|---|---|
| Edge | MBR (single-boot) | `unipi/baseos-edge` | `system-edge.img` + `update-edge.zip` + SBOM |
| G1 (gate) | GPT + raw-blobs | `unipi/baseos-gate` | `system-gate.img` + `update-gate.zip` + SBOM |
| Patron | GPT + raw-blobs | `unipi/baseos-patron` | `system-patron.img` + `update-patron.zip` + SBOM |
| Neuron | MBR (single-boot) | `unipi/baseos-neuron` | `release-neuron.zip` + SBOM (no altboot — raw image product) |

See `unipi/rugix-bakery.toml` for the authoritative system declarations and
the `[systems.*]` release-rule wiring.

## Repository layout

- `unipi/` — Unipi repository and upstream project:
  - `unipi/layers/` — `baseos-{system,user,edge,gate,neuron,patron}` layers
  - `unipi/layouts/` — disk geometry (`ImageLayout`) docs per system
  - `unipi/recipes/` — board support and BaseOS recipes (apt-repo, platform-*,
    cfg-*, img-*, svc-*)
  - `unipi/rules/` — packaging rules: `release-baseos`, `bundle-swu`,
    `image-raw`, `img-info`, `sbom-enriched-cdx`, `zip`, `image-archive`
    (each with its own README)
  - `unipi/envs/` — tooling environments for the packaging rules
- `templates/` — project templates (`docker-edge`, `node-red`, ...)
- `rugix-templates.toml` — template registry consumed by
  `run-bakery init` with an external (share-dir) template
- `docs/cookbook/` — ordered, copy-pasteable recipes for common operations

## Building Unipi BaseOS itself

From the `unipi/` directory:

```sh
./run-bakery bake system edge --release-version <version>
```

`bake system` produces `build/edge/` with the raw image, the SWUpdate
`update.zip`, and the SBOM (cdx + vex). The same pattern applies to `gate`,
`patron`, and `neuron` (note: Neuron ships a `release.zip`, not a raw image).
Rule details live in the per-rule READMEs under `unipi/rules/`.

## Maintainers

[Miroslav Ondra](mailto:ondra@unipi.technology)
[Matous Hybl](mailto:matous.hybl@unipi.technology)

## License

Apache License 2.0 Copyright 2026 Unipi Technology s.r.o., see [LICENSE.txt](./LICENSE.txt)

[Rugix Bakery]: https://rugix.org/docs/bakery
