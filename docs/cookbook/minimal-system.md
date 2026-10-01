# Minimal system: trim BaseOS, or start from scratch

BaseOS is opinionated. If you want a smaller/different footprint, you have
two paths: **exclude recipes from BaseOS** (quick), or **build a root layer
from scratch** (control).

## Path A: trim via `exclude`

BaseOS layers themselves use recipes; most of them are optional. A layer
configured with `exclude` removes recipes from the parent:

```toml
# layers/minimal-edge.toml
parent = "unipi/baseos-edge"

recipes = [
    # project-local additions only
]

exclude = [
    "cfg-radio",         # no-radio image
    "platform-rpi",      # no-console getty
    "pkg-firmware",      # no firmware-installation helpers
    "img-password-generator-web",
]
```

`exclude` lists recipes that the parent would add but you don't want. Only
list recipes that are actually in the parent's `recipes` (see
`unipi/layers/baseos-edge.toml`).

Important: excludes only remove recipe *executions*, not their side effects
once added to the graph — but this is the supported way to trim.

System:

```toml
[systems.minimal-edge]
layer = "minimal-edge"
architecture = "arm64"
```

## Path B: root layer from scratch

A root layer starts from nothing:

```toml
# layers/root-edge.toml
root = true

recipes = [
    "unipi/debian-bootstrap",   # or core/debian-bootstrap
]

[parameters."unipi/debian-bootstrap"]
suite = "trixie"
```

A minimal system typically adds its own platform recipes on top. Note the
`root = true` flag — it disables the parent so the layer bootstraps a fresh
Debian rootfs. You are now responsible for every recipe the edge layer
performs (apt-repo, platform-rpi, pkg-altboot, etc.).

This is closer to "building your own image" than "trimming BaseOS". More
upkeep, but no BaseOS vocabulary.

## Which one

| | `exclude` | root layer |
|---|---|---|
| Time | Minutes | Days |
| Upkeep | Small (stay on BaseOS) | Large |
| Risk | Low — BaseOS still works | You own the platform bringup |
| When | Adding footprints, not rewriting | Different foundation, different kernel, different OS |

## Expected outcome

Either path gives you `build/<system>/system-<system>.img`. Validate the minimal
system on hardware before calling it done — the excluded recipes may
cascade (e.g. no getty, no radio, no boot-time provisioning).
