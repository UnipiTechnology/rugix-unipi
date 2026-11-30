# Bootstrap Edge

BaseOS for Unipi Edge (arm64) plus an example recipe that installs Vim and
writes `/etc/image_name`.

See [Customize a BaseOS image](../../docs/cookbook/00-customize-baseos-image.md)
for the customization walkthrough.

## Build

```sh
./run-bakery bake system edge --release-version <version>
```

Outputs in `build/edge/`: `system-edge.img`, `sbom-edge.cdx.json`, and
`sbom-edge.vex.json`.
