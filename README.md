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
packagings = ["swu"]
```

Each name maps to `packaging/<name>/make-<name>.sh`, searched in the project
directory and in every repository declared under `[repositories]`. The script is
invoked as `make-<name>.sh <system>` inside the rugix-bakery container, with
`RUGIX_PACKAGING_DIR` pointing at `build/<system>/packaging/`; it writes its
deliverables there. `run-builder` then writes a `manifest.json` listing what each
packaging produced. A system that declares no packagings falls back to attaching
the raw `system.img`. A declared packaging whose script cannot be found fails the
build.

Available packagings:

- `swu` — SWUpdate update archive (`<system>.zip`) for the U-Boot/altboot
  systems (`baseos-edge`, `baseos-gate`, `baseos-patron`).
- `raw` — reference-format raw disk image for systems without an update path
  (`baseos-neuron`). `unipi/packaging/raw/make-raw.sh` rebuilds the image from
  the BSP layout the way the standalone unipi-image-builder did: contiguous
  partitions from sector 2048, a FAT firmware partition at its declared size, an
  ext4 root filesystem preallocated at content + 10% and minimized with
  `resize2fs -M` (so it stays ~1.1x the content), `/boot/firmware` excluded
  from the root filesystem, and the image truncated to the end of the last
  partition plus 33 sectors. The result is shipped as `<system>.zip` containing
  `<system>.img`.
- `sbom` — image SBOM, generated as a post-processing step from the baked root
  filesystem (the flow of the standalone unipi-image-builder's
  `packaging/sbom/`). `unipi/packaging/sbom/make-sbom.sh` extracts the root
  filesystem partition tar from `build/<system>/filesystems/`, runs
  `trivy rootfs --pkg-types os,library`, enriches the CycloneDX with per-package
  provenance/CPE (`enrich-cdx.py`) and adapts the kernel VEX (`gen-vex.py`, both
  ported from the image builder). It overwrites the syft SBOM rugix-bakery emits
  during the bake (`build/<system>/sbom.cdx.json`, consumed by the CI
  DependencyTrack jobs) and ships `<system>.cdx.json`, `<system>.vex.json` and
  `<system>.sbom.zip`. Requires trivy on the host; runs outside the container.
  the BSP layout the way the standalone unipi-image-builder did. 
  The result is shipped as `<system>.zip` containing `<system>.img`.

Use `./run-builder package <system> <name>` to (re)build a single packaging from
an existing image.


[Rugix Bakery]: https://rugix.org/docs/bakery
