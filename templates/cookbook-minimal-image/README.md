# Minimal Edge

An Edge image built from an explicit root-layer recipe selection rather than
BaseOS inheritance.


See [Slim an image](../../docs/cookbook/52-minimal-system.md) for the root-layer
approach and maintenance trade-offs.


## Build

```sh
./run-bakery bake system minimal-edge --release-version 0.0.0-dev
```

Outputs in `build/minimal-edge/`: `system.img`, `system-build-info.json`,
`sbom.spdx.json`, and `sbom.cdx.json`.
