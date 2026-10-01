# Raw Image Bundle Rule

Packages the baked raw disk image as a flashable **`system.raw.zip`** (the
port of `packaging/raw` onto the Rugix Bakery rule contract). Declared for a
system via:

```toml
[systems.<system>.bundle]
uses = "unipi/raw-image"
```

`bake bundle <system>` then publishes `build/<system>/system.raw.zip` instead
of the standard Rugix Ctrl bundle.

## Behavior

The bakery already assembles the complete raw disk image (`system.img`) — the
rule only repackages it: a flat zip whose sole member is the image, named
`system.raw` (no directory entries), byte-identical to the baked image.
Release tooling composes and renames the deliverable
(`<product>_<version>.raw.zip`, possibly alongside the SBOM bundle).

Wired only for `baseos-neuron`: Raspberry Pi based, no U-Boot/altboot update
path — the image is flashed, not updated. The flashable zip still goes through
`bake bundle` rather than attaching to every bake: gating on the explicit
command keeps `bake image` lean for interactive/CI development.

Env-less by design: runs with the bakery's own tools (`zip` ships in the
bakery image) and mounts the multi-GB image directly — it is hardlinked into
a staging directory when filesystems allow, copied otherwise.

Inputs bind from the assembly scope by name:

| input | content |
|---|---|
| `image` | assembled raw disk image (`system.img`) |

No parameters, no secrets.
