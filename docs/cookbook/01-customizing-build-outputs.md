# Add another build output

The [`cookbook-custom-outputs`](../../templates/cookbook-custom-outputs/)
template is a complete example of the rules and outputs below.

Setting `target` or `[systems.<name>.image]` enables Bakery's predefined image
pipeline and its reserved rule node `target`; `target.image` is the assembled
disk image. That pipeline already publishes `system.img`,
`system-build-info.json`, `sbom.spdx.json`, and `sbom.cdx.json`. A duplicate
`system.img` entry in your outputs table is an error, not an override.

Additional outputs fall into two cases:

- **Publish an existing artifact under another file name** — no new rule. An
  outputs entry selects the artifact under the new name.
- **Transform an artifact** — e.g. ZIP the image. This needs a rule.

## Example: publish a ZIP and a second raw-image name

> The sections below do not include the already-existing system declaration
> and disk layout.

```toml
[systems.custom-outputs-edge.rules.image-archive]
uses = "unipi/zip"

[systems.custom-outputs-edge.rules.image-archive.inputs.tree.tree]
"system.img" = { rule = { node = "target", output = "image" } }

[systems.custom-outputs-edge.outputs]
"system.img.zip" = { rule = { node = "image-archive", output = "archive" } }
"system.raw" = { rule = { node = "target", output = "image" } }
```

Build it:

```sh
./run-bakery bake system custom-outputs-edge --release-version 0.0.0-dev
```

The `image-archive` rule is `unipi/zip`; its `tree` input gives the archive
its member name and source. The `tree` mapping selects the image from the
reserved `target` node, and the separate `archive` output of `unipi/zip` is
published as `system.img.zip`. The `system.raw` outputs entry selects the same
underlying `target.image` artifact under a second file name.

> Publishing an existing artifact under another file name — like `system.raw` —
> needs only an entry in `[systems.<name>.outputs]`. No new rule is needed.

The result is:

```text
build/custom-outputs-edge/
├── system.img
├── system.img.zip
├── system.raw
├── sbom.spdx.json
├── sbom.cdx.json
└── ...
```

## Details

- `target = "unknown"` has no built-in layout, so give
  `[systems.<name>.image.layout]`. The template supplies the Edge MBR layout;
  use the same layout you need for your hardware.
- Additional entries in `[systems.<name>.outputs]` add publications; they do
  not remove or replace the predefined ones.

## Apply the same pattern to your rule

`target.image` is simply an artifact reference. Any custom rule accepting an
assembled image can receive it through an input binding:

```toml
inputs.image = { rule = { node = "target", output = "image" } }
```

Additional files can go into the same `zip` input tree with an entry per file.
Use a project-local rule only when the generic ZIP and publication mappings do
not provide the transformation you need.

## Custom graphs

Custom graphs are different: without the predefined pipeline, their
`[systems.<name>.outputs]` must explicitly select the desired artifacts. Merely
creating an output inside a rule does not automatically publish it. For
release pipelines such as `unipi/release-baseos`, check the rule's declared
output names rather than assuming they match `target`.
