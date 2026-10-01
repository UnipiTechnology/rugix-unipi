# Node-RED on Edge

Tooling-agnostic Node-RED example: BaseOS for Unipi Edge (arm64) plus a
project-local recipe installing Node-RED from npm.

## Files

- `rugix-bakery.toml` — system declaration
- `layers/node-red.toml` — layer: `unipi/baseos-edge` + the `node-red` recipe
- `recipes/node-red/` — recipe: apt nodejs/npm + `npm install -g node-red`

## Build

```sh
./run-bakery bake system node-red --release-version <version>
```

Expected output: `build/node-red/system-node-red.img` (plus `update-node-red.zip` and the SBOMs).

## Parameters

`version` — pin a specific Node-RED version (`4.0.6` style). Empty (default)
installs the latest from npm. Set it in `layers/node-red.toml` parameters, or
per build with `--param-file parameters.toml`:

```toml
[node-red]
version = "4.0.6"
```
