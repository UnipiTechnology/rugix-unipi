# Metadata: release identity into the built image

Every baked image carries a release identity in its rootfs. The identity is
**not** a recipe step — it is stamped by the `img-info` rule inside the
`release-baseos` graph. That guarantees the in-image files and the bundle's
sw-description can never disagree.

## What gets stamped

```sh
ls /usr/share/unipi-info/
# unipi_image_name
# unipi_image_version

ls -l /etc/unipi_image_name /etc/unipi_image_version
# relative symlinks pointing at the /usr/share/unipi-info files
```

Values come from:

- **image-name** — a `release-baseos` parameter (e.g. `my-edge`); static per
  system, declared in `rugix-bakery.toml`.
- **release-version** — the bake invocation (`--release-version`), carried
  through the build context (`build-context.json`) to the `img-info` rule.
- **release-id** — the bake invocation (`--release-id`), the same source of
  truth for the bundle's sw-description.

## Bake

```sh
./run-bakery bake system my-edge --release-version 1.2.3 --release-id abc123
```

Expected under `build/my-edge/`: `system-edge.img`, `update-edge.zip`,
`sbom-edge.cdx.json`, `sbom-edge.vex.json` — with the stamped files inside
the image's rootfs.

## Constraints

- The `release-baseos` graph requires `mmcdev` and `image-name` (parameters)
  and `layout` (an `ImageLayout` file) — see
  [new-layer-system.md](new-layer-system.md) and
  [rule-outputs.md](rule-outputs.md).
- Without the release rule bound, the image has no stamped identity — add the
  `img-info` rule yourself (via `bake rule`, see
  [rule-invocations.md](rule-invocations.md)) if you need it.
- A stamp is only as trustworthy as the bake invocation. Do not pass a
  `--release-version` that doesn't match your artifact naming conventions.

## Neuron note

Neuron ships a `release.zip` (system image + SBOM zip) instead of a raw
image + update zip. The `img-info` stamping flow is identical — the release
rule and the same rootfs identity files apply.
