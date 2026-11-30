# Unipi Edge with development SSH access

Unipi Edge BaseOS with a per-system development mixin for user credentials and
SSH access.

See [Development variants](../../docs/cookbook/02-development-overrides.md) for
mixin semantics and per-build credential overrides.

> **Development only:** the template commits the public, non-expiring password
> `unipi` and a placeholder authorized key that cannot authenticate. Replace
> both before deployment; see the cookbook for parameter-file usage.

## Build

```sh
./run-bakery bake system my-edge --release-version 0.0.0-dev
```

Image and build artifacts are written to `build/my-edge/`.
