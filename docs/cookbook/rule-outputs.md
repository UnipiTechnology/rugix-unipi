# Rule outputs: bake image, bundle, and releases

Baking a system produces artifacts through **rules**. `bake image` builds
the layer, assembles the disk image, and publishes the outputs; `bake bundle`
runs the same graph through a bundle rule (altboot update zip); the release
setup (`release-baseos`) additionally stamps metadata and assembles the SBOM.

## Bake the image

```sh
./run-bakery bake image <system>
```

Outputs land in `build/<system>/`. For a system with no release rule, the
image is the deliverable.

## Bake the bundle (update zip)

For a single-boot altboot target, the release-baseos rule assembles the
Flat-SWUpdate `update.zip` (altboot payload + `archive.swu`, sha256-injected,
frozen member order):

```sh
./run-bakery bake bundle <system>
```

Notes:

- Requires the `release` rule (or an equivalent) to be bound on the system —
  see [new-layer-system.md](new-layer-system.md).
- Refusing: multi-partition (A/B) systems are rejected by
  `unipi/bundle-swu` — those use RAUC instead.
- `mmcdev` (target device) is required — it is the sole source of
  `sw-description` devices.

## Release outputs

With the release rule bound, the published outputs include:

| output | content |
|---|---|
| `image` | assembled raw disk image |
| `update.zip` | SWUpdate zip (flat, altboot payload embedded) |
| `sbom.cdx.json` | enriched trivy CycloneDX SBOM |
| `sbom.vex.json` | kernel VEX adapted to the image BOM |
| `sbom.zip` | `sbom/<system>.cdx.json` + `sbom/<system>.vex.json` |
| `release.zip` | raw image + SBOM (Neuron shape; no altboot) |

```sh
./run-bakery bake system <system> --release-version <version> \
  --release-id <id>   # optional
```

See `unipi/rules/release-baseos/rule.toml` for the authoritative wiring and
`unipi/rules/image-raw/README.md` for the Neuron raw-image flow (bound via
`[systems.<system>.bundle] uses = "unipi/image-raw"`).

## Metadata stamping

The `img-info` node in the release graph stamps the release identity into the
rootfs on every bake (`/usr/share/unipi-info/...`, see
[metadata.md](metadata.md)). This is the single source of truth shared with
the bundle's sw-description — the rootfs files and the update bundle can
never disagree.

## Neuron exception

Neuron has no altboot update path (raw-image product). It ships
`release.zip` (system image + SBOM zip) via the release rule, with no raw
image published and no `update.zip`. See `unipi/layouts/neuron.toml` and the
neuron section in `unipi/rugix-bakery.toml`.
