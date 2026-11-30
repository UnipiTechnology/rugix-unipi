# Advanced: write build metadata into the rootfs

Use this technique when a file in the target rootfs must contain bake-time
values such as `--release-version` or `--release-id`.

For a static `/etc/` file, use a normal recipe instead. For Rugix's standard
build identity alone, no custom rule is necessary: Bakery already writes
`/etc/rugix/system-build-info.json` in the rootfs and publishes it as
`system-build-info.json`.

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

This is the non-obvious part: adding the rule beside a predefined `target`
pipeline does not modify that pipeline's image. The predefined pipeline already
has its own rootfs input and will assemble that original tree.

Instead, construct an explicit image graph. Its layout calculation, partition
population, and SBOM scan must consume the transformed tree. For example,
`core/image-populate-partitions` gets its system root this way:

```toml
[systems.my-edge.rules.populate.inputs.roots.tree]
"system" = { rule = { node = "rootfs-metadata", output = "tree" } }
```

The template supplies the complete image-side chain:

```text
rootfs stamp → image layout → partition population → disk assembly
                                          ↘ SBOM generation
```

`core/image-layout` also sees the transformed tree so newly added content is
included when sizing the filesystem. The final custom image does not inherit
`target`'s automatic raw-image and SBOM publications; select them from these
rules through `[systems.my-edge.outputs]`.

To verify the stamped file without mounting the disk, the template also selects
it directly from the transformed tree:

```toml
[systems.my-edge.outputs]
"example-release.json" = { select = { source = { rule = { node = "rootfs-metadata", output = "tree" } }, path = "etc/example-release.json", kind = "file" } }
```

Start from the complete [`cookbook-rootfs-metadata`](../../templates/cookbook-rootfs-metadata/)
project for the remaining layout, population, assembly, and SBOM bindings.

## When Unipi legacy identity files are required

Some Unipi software expects files below `/usr/share/unipi-info` with relative
symlinks under `/etc`. Those are separate from Rugix's generic build identity.

`unipi/img-info` stamps that legacy interface from the same context and an
`image-name` parameter. `unipi/release-baseos` already invokes it, so you do
not need another independent version-stamping recipe unless your software has a
different metadata contract.
