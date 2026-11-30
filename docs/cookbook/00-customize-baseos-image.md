# Customize a BaseOS image

Start with `bootstrap-edge`, rather than writing the image-building
configuration by hand. It contains a usable system, disk layout, and release
pipeline, so your first changes can stay focused on the root filesystem.

Initialize the template and build it once as shown in the
[README quick start](../../README.md#build-your-first-custom-image).

## Find the customization points

```text
recipes/example/steps/00-packages    → package installation
recipes/example/steps/01-install.sh  → writes /etc/image_name
layers/customized.toml              → BaseOS plus your recipe
rugix-bakery.toml                   → system and published artifacts
```

The local layer needs only the following content:

```toml
parent = "unipi/baseos-edge"
recipes = ["example"]
```

It is not an empty wrapper around the parent. `example` is the additional work
performed by this layer. The parent has already been built when this work runs.

## Change a package

`recipes/example/steps/00-packages`:

```text
htop
```

Bake the project again:

```sh
./run-bakery bake system edge --release-version 0.0.0-dev
```

Package steps run `apt-get install`; they do not refresh repository indexes
implicitly.

> Refresh APT indexes before package installation when necessary. If the
> parent layer may not provide usable indexes, use an install step that
> refreshes them first:

`recipes/example/steps/01-install.sh`:

```sh
#!/bin/sh
set -eu
apt-get update
apt-get install -y htop
```

## Add a file or configuration

The example install script already writes a file in the image:

`recipes/example/steps/01-install.sh`:

```sh
echo "custom OS" > /etc/image_name
```

Install steps run inside the target rootfs. Use absolute paths and make scripts
executable:

```sh
chmod +x recipes/example/steps/*.sh
```

Bakery uses the step filename to select the operation:

- `NN-packages` accepts package names separated by any whitespace, including
  newlines; one package per line is conventional.
- `NN-install.sh` runs inside the target rootfs on its target architecture.
- `NN-run.sh` runs in the builder's environment, without exposing the built
  disk image, which does not exist yet.

The `NN` prefix determines execution order. Static configuration belongs here,
not in a release rule. Use a later image-graph transformation only when the
file needs bake-time values such as a release ID; see [51-metadata.md](51-metadata.md).

For per-build or per-system overrides without changing this layered example,
see [02-development-overrides.md](02-development-overrides.md).

## Understand the outputs

The template yields `build/edge/system-edge.img`, `sbom-edge.cdx.json`, and
`sbom-edge.vex.json`.

These are selected explicitly by `[systems.edge.outputs]` in
`rugix-bakery.toml`. `unipi/release-baseos` can also produce an update ZIP, but
an available rule output is not published automatically. To add it, put this
entry in that existing outputs table:

```toml
"update-edge.zip" = { rule = { node = "release", output = "update.zip" } }
```

After rebuilding, the update bundle is `build/edge/update-edge.zip`.

For adding a second form of the raw image through the predefined image
pipeline, continue to [01-customizing-build-outputs.md](01-customizing-build-outputs.md).

## Keep cleanup optional

The inherited BaseOS layer does not remove package indexes or documentation.
Those operations belong to finalization, not platform support.

Use `--enable-mixin unipi/img-cleanup` once your other customizations are
complete if you want the compact version. Add it after your other mixins:
applying it earlier would undermine package installation in later fragments.

The official Unipi release definitions enable it themselves; this project
template deliberately does not.

## When another layer is not the answer

Use [02-development-overrides.md](02-development-overrides.md) for temporary
development variants. Use [52-minimal-system.md](52-minimal-system.md) when
you need to own the recipe selection from its root. A child layer with
`exclude` cannot erase recipe work that already ran in its parent.
