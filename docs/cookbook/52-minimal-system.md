# Advanced: slimming an image

Slimming a BaseOS-derived image means changing its **composition**, not just
adding another child layer. You need a deliberate root-layer recipe selection
and the maintenance that comes with it.

Use the complete [`cookbook-minimal-image`](../../templates/cookbook-minimal-image/)
template as the runnable example. It omits the radio configuration recipe while
retaining the components needed for an Edge image.

## Build the image

The template's `minimal-edge` system supplies arm64 and selects `edge` from
`unipi/product-layout`. The shared `unipi/default-image` graph supplies the
Edge MBR layout, so no inline layout block is needed.

```sh
./run-bakery bake system minimal-edge --release-version 0.0.0-dev
```

Expected files include `build/minimal-edge/system.img`,
`system-build-info.json`, `sbom.vex.json`, and `sbom.cdx.json`.

## Why excluding a parent recipe does not work

A parent layer is already built when the next layer starts. New recipes in a
child receive that baked rootfs; they cannot undo the parent's installations or
configuration.

`exclude` filters recipes in the fragment where it is used. It is not a way to
remove work from an inherited layer archive. This also means that an empty
`recipes = []` child is not a minimal BaseOS system: Bakery requires local work
in a project layer and reports `layer must have recipes`.

For ordinary additions, keep using `parent = "unipi/baseos-<product>"` with your
recipe. If there are no additions to make, select that parent directly. Do not
create an empty child just to express a system name.

## What a root layer owns

`layers/minimal-edge.toml` in the template starts with `root = true`. No parent
is applied, so the layer supplies the complete rootfs recipe set instead of
adding to BaseOS:

- Debian bootstrap, sources, and runtime prerequisites;
- networking, time synchronization, user, and service configuration;
- Edge kernel, bootloader, firmware, and hardware support;
- Unipi release support and final image preparation.

Compare the selection with `unipi/layers/unipi-bootstrap.toml`,
`baseos-system.toml`, `baseos-user.toml`, and `baseos-edge.toml` when adapting
it. Removing a named variation such as `cfg-radio` is straightforward. Removing
platform or support components can make the image unbootable or leave required
services unconfigured.

The template also has an early `base-runtime` recipe with priority 5,000,000.
It installs `passwd` and `systemd-sysv` before account and service configuration
runs. A bare bootstrap does not supply everything later recipes assume; base
runtime packages must be selected and ordered just like application packages.

## Keep cleanup optional

The template does not enable `unipi/img-cleanup` implicitly. Add
`--enable-mixin unipi/img-cleanup` after any custom software mixins if you want
to remove package indexes, documentation, and other finalization targets. The
official Unipi BaseOS release definitions enable this policy themselves.

## Trade-off

Prefer extending BaseOS unless you specifically need to own the foundation.
A root layer trades inheritance and upstream maintenance for precise control
of the image's composition.

A successful bake proves only that the recipe and graph composition worked.
Validate booting, networking, and the hardware support you require on the
target device before calling the result a minimal supported system.
