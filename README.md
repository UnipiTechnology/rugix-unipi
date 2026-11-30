# Unipi Rugix Recipes

Build custom system images for Unipi controllers with
[Rugix Bakery](https://rugix.org/docs/bakery).

The repository contains reusable BaseOS layers and recipes, ready-made image
projects, and the definitions for building the official Unipi BaseOS releases.

## Build your first custom image

Start with the `bootstrap-edge` template. It adds an example recipe to Unipi
Edge BaseOS and publishes a raw image, a CycloneDX SBOM, and a VEX file.

You need Docker or Podman and network access. If your machine is not arm64,
cross-architecture execution must be available.

> For general Bakery concepts, see the [official Rugix Bakery documentation](https://rugix.org/docs/bakery).
> The guides below focus on composing images with the help of Unipi's repositories.

```sh
mkdir my-project && cd my-project

curl -sfSL https://github.com/rugix/rugix-bakery/releases/latest/download/run-bakery > run-bakery
chmod +x run-bakery

# Required for current template initialization and Unipi's core image rules.
export RUGIX_BAKERY_IMAGE=ghcr.io/unipitechnology/rugix-bakery:branch-unipi-downstream

./run-bakery init --template-repo https://github.com/UnipiTechnology/rugix-unipi.git bootstrap-edge
./run-bakery bake system edge --release-version 0.0.0-dev
```

The resulting files are in `build/edge/`:

- `system-edge.img`
- `sbom-edge.cdx.json`
- `sbom-edge.vex.json`

Omit the template name during `init` to list all available templates.

### Make your first change

Open `recipes/example/steps/00-packages` and replace `vim` with `htop`, then
re-run the same bake command. The second project file,
`recipes/example/steps/01-install.sh`, writes a small file at
`/etc/image_name`.

This illustrates the important roles:

- A **recipe** adds packages, files, or configuration to a root filesystem.
- A **layer** composes recipe work on top of another layer. Your project layer
  only needs to describe the new software; BaseOS supplies the base system.
- A **system** combines a layer, architecture, and image-building instructions.
- A **release rule** assembles and publishes the final artifacts. It is not a
  recipe step, and an artifact is published only when selected in the system's
  outputs.

Add an update bundle to this example by adding one entry to its existing
`[systems.edge.outputs]` table:

```toml
"update-edge.zip" = { rule = { node = "release", output = "update.zip" } }
```

Run `bake system` again to produce `build/edge/update-edge.zip`.

For the next operations, see the [cookbook](docs/cookbook/README.md):
development SSH keys, additional build outputs, and the advanced source-build
and image-graph examples.

### Development and final images

BaseOS layers do not run `img-cleanup` implicitly. This preserves package
metadata while you customize them. To obtain a compact final image, opt into
the finalization mixin after your other customizations:

```sh
./run-bakery bake system edge \
  --release-version 0.0.0-dev \
  --enable-mixin unipi/img-cleanup
```

The official BaseOS system definitions enable this mixin themselves. The
customization templates leave the choice to you.

## Product lines

| Product | Base layer | Disk layout | Official release artifacts |
|---|---|---|---|
| Edge | `unipi/baseos-edge` | MBR, single boot | image, update ZIP, SBOM/VEX |
| G1 (Gate) | `unipi/baseos-gate` | GPT with raw boot blobs | image, update ZIP, SBOM/VEX |
| Patron | `unipi/baseos-patron` | GPT with raw boot blobs | image, update ZIP, SBOM/VEX |
| Neuron | `unipi/baseos-neuron` | MBR, single boot | release ZIP with image and SBOMs, SBOM/VEX |

## Repository map

- `unipi/` — reusable recipes, layers, mixins, and image rules; also the
  official BaseOS build project.
- `templates/` — projects discoverable with `run-bakery init --template-repo`.
- `rugix-templates.toml` — the template registry.
- `docs/cookbook/` — beginner operations followed by advanced examples.

## Building the official BaseOS images

Unlike a template project, the official project uses the local `unipi/`
repository directly. Download the launcher there and select the downstream
Bakery image before baking:

```sh
curl -sfSL https://github.com/rugix/rugix-bakery/releases/latest/download/run-bakery > unipi/run-bakery
chmod +x unipi/run-bakery
cd unipi
export RUGIX_BAKERY_IMAGE=ghcr.io/unipitechnology/rugix-bakery:branch-unipi-downstream
./run-bakery bake system edge --release-version <version>
```

This produces `build/edge/system-edge.img`, `update-edge.zip`,
`sbom-edge.cdx.json`, and `sbom-edge.vex.json`. Replace `edge` with `gate`,
`patron`, or `neuron` for the other systems. Neuron publishes
`release-neuron.zip` instead of a separate raw image and update ZIP.

Rule-specific implementation details live alongside the rules under
`unipi/rules/`.

## Maintainers

[Miroslav Ondra](mailto:ondra@unipi.technology)
[Matous Hybl](mailto:matous.hybl@unipi.technology)

## License

Apache License 2.0 Copyright 2026 Unipi Technology s.r.o., see [LICENSE.txt](./LICENSE.txt)
