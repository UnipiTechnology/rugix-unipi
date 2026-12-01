# Advanced: write build metadata into the rootfs

Use this technique when a file in the target rootfs must contain bake-time
values such as `--release-version` or `--release-id`.

For a static `/etc/` file, use a normal recipe instead. For Rugix's standard
build identity alone, no custom rule is necessary: Bakery already writes
`/etc/rugix/system-build-info.json` in the rootfs, and publishing it is an
explicit output selection (see the outputs block below).

> Supply additional metadata through inputs declared by the rule that consumes
> it, and bind those inputs in the system configuration. Values outside the
> native `context` are not supplied automatically.

## Resolve the identity

```sh
./run-bakery bake system my-edge --release-version 1.2.3 --release-id abc123
```

The native build information contains the system name (`my-edge`), version
(`1.2.3`), and release ID (`abc123`). If the ID is omitted, it defaults to
`<system>@<version>`; if the version is omitted, Bakery derives one from a
timestamp.

The graph input named `context` exposes these resolved values along with the
system and architecture. Bakery also publishes it as `build-context.json`.
Use this shared source rather than re-parsing command-line values separately in
recipes and packaging rules.

## Transform a writable copy of the rootfs

A customization rule receives the layer-built `rootfs` and `context`:

```toml
[systems.my-edge.rules.rootfs-metadata]
uses = "rootfs-metadata"
inputs.tree = { input = "rootfs" }
inputs.context = { input = "context" }
```

The essential script operations are:

```sh
install -d "$OUT/tree"
cp --archive --reflink=auto "$IN/tree/." "$OUT/tree/"
install -D -m 0644 "$IN/context" "$OUT/tree/etc/example-release.json"
touch -d "@${SOURCE_DATE_EPOCH:-0}" "$OUT/tree/etc/example-release.json"
```

`IN` and `OUT` refer to `/run/rugix/bakery/work/inputs` and `outputs`.
Inputs must be treated as read-only. The complete script and the rule's
`tree` output are in
[`templates/cookbook-rootfs-metadata/rules/rootfs-metadata/`](../../templates/cookbook-rootfs-metadata/rules/rootfs-metadata/).
The timestamp is set explicitly to keep the new file reproducible.

## Feed the transformed tree into the image

`rootfs-metadata` alone writes the file into a new tree; it does not change
the image graph's input. Bind that input to the transformed tree:

```toml
[systems.my-edge.rules.image]
uses = "unipi/default-image"
rules.default-layout.parameters.product = "edge"
inputs.rootfs = { rule = { node = "rootfs-metadata", output = "tree" } }
```

The transformed tree must feed the shared graph so layout sizing, partition
population, and disk assembly all operate on the new content. This example
selects `product = "edge"` from the default provider. Override it inside the
image rule binding scope with another product or `unipi/file-layout` only when
you need a different layout.

The separate Unipi SBOM rule must scan the same transformed tree (the shared
graph deliberately omits SBOMs):

```toml
[systems.my-edge.rules.sbom]
uses = "unipi/sbom-enriched-cdx"
<!-- <review> -->
<!-- we have our own sbom recipe, let's use those everywhere in docs. -->
<!-- </review> -->
inputs.rootfs = { rule = { node = "rootfs-metadata", output = "tree" } }
```

The final custom image does not inherit automatic raw-image and SBOM
publications — select them explicitly through `[systems.my-edge.outputs]`:

```toml
[systems.my-edge.outputs]
"system.img" = { rule = { node = "image", output = "image" } }
"sbom.vex.json" = { rule = { node = "sbom", output = "sbom.vex.json" } }
"sbom.cdx.json" = { rule = { node = "sbom", output = "sbom.cdx.json" } }
"system-build-info.json" = { select = { source = { input = "rootfs" }, path = "etc/rugix/system-build-info.json", kind = "file" } }
```

To verify the stamped file without mounting the disk, select it directly from
the transformed tree:

```toml
[systems.my-edge.outputs]
"example-release.json" = { select = { source = { rule = { node = "rootfs-metadata", output = "tree" } }, path = "etc/example-release.json", kind = "file" } }
```

Start from the complete [`cookbook-rootfs-metadata`](../../templates/cookbook-rootfs-metadata/)
project for the full configuration.

## When Unipi legacy identity files are required

Some Unipi software expects files below `/usr/share/unipi-info` with relative
symlinks under `/etc`. Those are separate from Rugix's generic build identity.

`unipi/img-info` stamps that legacy interface from the same context and an
`image-name` parameter. `unipi/release-baseos` already invokes it, so you do
not need another independent version-stamping recipe unless your software has a
different metadata contract.
