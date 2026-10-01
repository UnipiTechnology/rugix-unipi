# Unipi Rugix Recipes

Recipes, layers and rules for building Unipi system images with [Rugix Bakery](https://rugix.org/docs/bakery).

This repository serves two purposes:

- **A reusable Rugix repository** — board support and BaseOS recipes used by
  custom image projects. Reference it from your project's `rugix-bakery.toml`
  with `[repositories] unipi = { git = "...", branch = "main", dir = "unipi" }`.
- **An upstream project** — the `unipi/` directory itself builds the Unipi
  BaseOS system images and release artifacts (also the source of every
  template in `templates/`).

The goal is to help people build their own images with their own software.
For that, see the [cookbook](docs/cookbook/README.md).

## Quick start

Create a project from a template. Templates live in `templates/` and register
through `rugix-templates.toml`:

```sh
curl -sfSO https://raw.githubusercontent.com/rugix/rugix-bakery/v0.9/container/run-bakery
chmod +x run-bakery

./run-bakery init \
  --template-repo https://github.com/UnipiTechnology/rugix-unipi \
  --template node-red   # or docker-edge, or edge-ab
```

Then bake your image from the new project directory:

```sh
./run-bakery bake image <system>
```

The cookbook walks through every step in depth:
[docs/cookbook/README.md](docs/cookbook/README.md).

## Product lines

| System | Layout | Base layer | Release vehicle |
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
- `templates/` — project templates (`docker-edge`, `node-red`, `edge-ab`)
- `rugix-templates.toml` — template registry consumed by
  `run-bakery init --template-repo`
- `docs/cookbook/` — ordered, copy-pasteable recipes for common operations

## Project templates

| Template | Description |
|---|---|
| `node-red` | Edge (arm64) with Node-RED — installed from a package, demonstrating the custom-software path |
| `docker-edge` | Docker (via Podman) on Edge — example layered on BaseOS |
| `edge-ab` | Edge A/B bringup layout (2 slots, switchboot), no update flow |

## Building Unipi BaseOS itself

From the `unipi/` directory:

```sh
./run-bakery bake system edge --release-version <version>
```

`bake system` produces `build/edge/` with the raw image, the SWUpdate
`update.zip`, and the SBOM (cdx + vex). The same pattern applies to `gate`,
`patron`, and `neuron` (note: Neuron ships a `release.zip`, not a raw image).
Rule details live in the per-rule READMEs under `unipi/rules/`.

## Naming note

The canonical name of this repository is **`rugix-unipi`**
(`github.com/UnipiTechnology/rugix-unipi`). The git remote and a few legacy
URLs inside template files still point at `unipi-images-rugix`; the rename is
pending and tracked outside this tree. Until then, `git clone` and
`--template-repo` URLs may need the actual origin.

[Rugix Bakery]: https://rugix.org/docs/bakery
