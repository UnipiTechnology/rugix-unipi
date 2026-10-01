# SWUpdate Bundle Rule

Assembles the Unipi altboot **full-install** SWUpdate zip from baked system
artifacts (the port of `packaging/swu` onto the Rugix Bakery rule contract,
RFD-0002). Declared for a system via:

```toml
[systems.<system>.bundle]
uses = "unipi/swu-bundle"
```

`bake bundle <system>` then produces `build/<system>/update.zip` instead of
the standard Rugix Ctrl bundle — export under the conventional name with:

```sh
./run-bakery bake bundle baseos-edge /path/baseos-edge.zip
```

## Behavior

The zip layout is a **frozen public interface** (fleet tooling depends on it):
a flat archive of the `/boot/altboot` rescue payload plus `archive.swu`
(+ `uboot.swu` on U-Boot blob platforms), with `.swu` members stored
uncompressed and member order pinned under `LC_ALL=en_US.UTF-8`.

A **single-boot** format: A/B systems (multiple partitions with
`root = "system"`) are refused — they use the RAUC bundle rule instead.

Mechanics: sw-description rendering, per-artifact `sha256` injection and the
.swu cpio packaging are delegated to Debian's **`swugenerator`** (≥ 0.4;
rendered by `prep-swu.py`, which supplies the per-partition loop the tool
cannot express). Partition images are pre-compressed with pigz under the
frozen `partition-<n>.<fs>.gz` member names and passed `--no-compress`, so
the tool hashes and packs them without renaming. The `.swu` containers are
cpio archives (the tool writes the `070702` CRC variant; SWUpdate reads both
via libarchive) and always lead with `sw-description` — asserted by the rule.
The added per-artifact `sha256` attributes are an integrity improvement over
the pre-port format; member names and order are unchanged.

Inputs bind from the assembly scope by name:

| input | content |
|---|---|
| `image` | assembled disk image — partition geometry (`sfdisk -J`) |
| `filesystems` | baked `partition-<n>.img` / `.tar` artifacts |
| `layer` | layer tree — U-Boot raw blobs at their `image-layout.toml` `file` paths |
| `layout` | plain Rugix `ImageLayout` TOML — the same file `core/image-layout` and `core/image-populate-partitions` consume (`[[partitions]]`, `[[raw-blobs]]`) |
| `context` | build context — system name, release version |

Parameters: `platform` (optional; default: the system name after the first
dash, `baseos-edge` to `edge`), `hardware-compatibility` (optional;
comma-separated; default `1.0`), `mmcdev` (required, e.g. `/dev/mmcblk0` —
caller-bound via the `bundle` rule-parameter of `unipi/release-baseos`).

The bundle is unsigned by design (SWUpdate encrypt/verify is not part of the
Unipi flow; altboot recovery gates the install) — the rule declares no
secrets.
