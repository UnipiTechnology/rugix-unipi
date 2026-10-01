# Cookbook

Ordered, copy-pasteable recipes for common operations. Every file assumes you
have a project created from a template (see the [README quick start](../../README.md))
or by hand-copying the `unipi` repository as your reference.

> **Build environment:** the `unipi/release-baseos` graph needs core rules
> that only Unipi's downstream bakery image carries. Bake with
> `RUGIX_BAKERY_IMAGE=ghcr.io/unipitechnology/rugix-bakery:branch-unipi-downstream ./run-bakery ...`
> (the upstream `ghcr.io/rugix/rugix-bakery` image fails at
> `core/image-populate-partitions`).

## Workflow order

1. [add-software.md](add-software.md) — add your own package-based software
   (a project-local recipe).
2. [new-layer-system.md](new-layer-system.md) — bind your recipe into a layer
   and declare a system with it.
3. [rule-outputs.md](rule-outputs.md) — bake the image, and later the bundle
   and releases (`bake system` / `bake bundle`, `release-baseos`).
4. [rule-invocations.md](rule-invocations.md) — run a rule standalone, e.g. for
   one-off builds not wired into a system.

## Advanced recipes

- [build-from-source.md](build-from-source.md) — build software from source
  (unipi-kernel-modules pattern).
- [metadata.md](metadata.md) — supply the release identity (image name,
  version) to the built image.
- [ssh-key-mixin.md](ssh-key-mixin.md) — add SSH keys via a system mixin.
- [minimal-system.md](minimal-system.md) — build a minimal system by trimming
  BaseOS, or start from scratch.

## Reference

* The example templates in `templates/` are the runnable demonstration of the first three workflow steps.
