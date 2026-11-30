# Custom outputs on Edge

A Unipi Edge image with an additional `system.img.zip` archive and a second
raw-image name, `system.raw`.

See [Add another build output](../../docs/cookbook/01-customizing-build-outputs.md)
for the rule and output configuration.

## Build

```sh
./run-bakery bake system custom-outputs-edge --release-version 0.0.0-dev
```

Outputs in `build/custom-outputs-edge/`: the default image and SBOMs,
`system.img.zip`, and `system.raw`.
