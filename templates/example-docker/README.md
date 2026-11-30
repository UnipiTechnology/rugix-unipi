# Docker on Edge

Unipi Edge BaseOS plus Podman and its Docker compatibility symlink.

See [Customize a BaseOS image](../../docs/cookbook/00-customize-baseos-image.md)
for the common recipe and layer customization flow.

## Build

```sh
./run-bakery bake system docker-edge --release-version <version>
```

Outputs in `build/docker-edge/`: `system-docker-edge.img`,
`update-docker-edge.zip`, and SBOMs.
