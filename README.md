# Unipi Rugix Recipes

Recipes and layers for building Unipi system images with [Rugix Bakery].

## Quick start

```sh
curl -fsSL https://raw.githubusercontent.com/UnipiTechnology/unipi-images-rugix/main/bootstrap.sh | sh
cd unipi-project
./run-builder build baseos-docker-edge
```

## Layout

- `unipi/` — board support and core Unipi recipes
- `unipi/packaging/` — support for generating outputs from the built image
- `unipi-extra/` — extra customization recipes
- `baseos/` — BaseOS layers and product-specific recipes
- `examples/` — example project (Docker on edge)

## Packaging

`run-builder build <system>` bakes the image and then runs the update archive
formats declared for that system in `rugix-bakery.toml`:

```toml
[systems.baseos-edge]
layer = "baseos-edge"
architecture = "arm64"
target = "bsp"
packagings = ["swu", "sbom"]
```

Each name maps to `packaging/<name>/make-<name>.sh`, searched in the project
directory and in every repository declared under `[repositories]`. The script is
invoked as `make-<name>.sh <system>` inside the rugix-bakery container, with
`RUGIX_PACKAGING_DIR` pointing at `build/<system>/packaging/`; it writes its
deliverables there. The `sbom` packaging is the exception: it runs on the host,
not in the container. `run-builder` then writes a `manifest.json` listing what
each packaging produced. A system that declares no packagings falls back to attaching
the raw `system.img`. A declared packaging whose script cannot be found fails the build.

Available packagings:

- `swu` — SWUpdate update archive (`<system>.zip`) for the U-Boot/altboot
  systems (`baseos-edge`, `baseos-gate`, `baseos-patron`).
- `raw` — raw disk image for systems without an update path (`baseos-neuron`):
  the image rugix-bakery already baked (`build/<system>/system.img`), shipped as
  `system.raw.zip` (containing `system.raw`).
- `sbom` — image SBOM, generated as a post-processing step from the baked root
  filesystem (the flow of the standalone unipi-image-builder's
  `packaging/sbom/`). `unipi/packaging/sbom/make-sbom.sh` extracts the root
  filesystem partition tar from `build/<system>/filesystems/`, runs
  `<system>.sbom.zip`. Requires trivy on the host; runs outside the container.

Use `./run-builder package <system> <name>` to (re)build a single packaging from
an existing image.


[Rugix Bakery]: https://rugix.org/docs/bakery
