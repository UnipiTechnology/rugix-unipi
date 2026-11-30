# Rootfs metadata on Edge

Write bake-time release information to `/etc/example-release.json` in a Unipi
Edge rootfs through a custom image graph.

See [Write build metadata into the rootfs](../../docs/cookbook/51-metadata.md)
for the implementation and image-graph requirements.

## Build

```sh
./run-bakery bake system my-edge --release-version 1.2.3 --release-id abc123
```

Outputs in `build/my-edge/` include `system.img`, `example-release.json`,
`system-build-info.json`, `build-context.json`, and SBOMs.
