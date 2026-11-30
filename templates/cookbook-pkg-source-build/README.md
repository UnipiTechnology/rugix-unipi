# Source-built software on Edge

Build pinned `unipi-tools` 2.36 sources into arm64 Debian packages and install
them on Unipi Edge BaseOS.

See [Build software from source](../../docs/cookbook/50-build-from-source.md)
for the build environment, source configuration, and local-checkout variant.

## Build only the packages

```sh
./run-bakery bake rule build-tools.toml build/tools
```

Packages are written to `build/tools/packages/`.

## Build the image

```sh
./run-bakery bake system source-build --release-version 0.0.0-dev
```

Image and build artifacts are written to `build/source-build/`.
