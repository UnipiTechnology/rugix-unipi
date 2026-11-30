# Node-RED on Edge

Unipi Edge BaseOS plus Node-RED installed from npm.

See [Customize a BaseOS image](../../docs/cookbook/00-customize-baseos-image.md)
for the common recipe and layer customization flow. Set the `version` parameter
in `layers/node-red.toml` to pin Node-RED; an empty value installs the latest.

## Build

```sh
./run-bakery bake system node-red --release-version <version>
```

Outputs in `build/node-red/`: `system-node-red.img`, `update-node-red.zip`, and
SBOMs.
