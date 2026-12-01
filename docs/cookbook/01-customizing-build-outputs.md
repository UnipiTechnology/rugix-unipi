# Add another build output

The [`cookbook-custom-outputs`](../../templates/cookbook-custom-outputs/)
template is the runnable example for the rules and outputs below.

A standalone system assembles its image through a shared graph:

- `rules.image` with `uses = "unipi/default-image"` — the disk graph
  (layout, partition population, disk assembly). It resolves the layout with
  `unipi/product-layout` by default, with the product specified explicitly.
  No inline layout or target declaration is needed.
- `rules.sbom` with `uses = "unipi/sbom-enriched-cdx"` — Unipi's enriched
  CycloneDX and VEX generation. This is separate from the disk graph.

The predefined pipeline's image and SBOM artifacts are no longer published
automatically. Select them in `[systems.<name>.outputs]`, including the base
`system.img`, `system-build-info.json`, and the SBOMs. Bakery still publishes
the standard build context separately.

Additional outputs fall into two cases:

- **Publish an existing artifact under another file name** — no new rule. An
  outputs entry selects the artifact under the new name (alias).
- **Transform an artifact** — e.g. ZIP the image. This needs a rule.

## Example: publish a ZIP and a second raw-image name

The snippet below is the rule and output part; keep the system declaration
(`layer`, `architecture`) alongside it. Declare the archive rule and its
nested input before any outputs that reference it:

```toml
[systems.custom-outputs-edge.rules.image]
uses = "unipi/default-image"
rules.default-layout.parameters.product = "edge"

[systems.custom-outputs-edge.rules.sbom]
uses = "unipi/sbom-enriched-cdx"
inputs.rootfs = { input = "rootfs" }

[systems.custom-outputs-edge.rules.image-archive]
uses = "unipi/zip"

[systems.custom-outputs-edge.rules.image-archive.inputs.tree.tree]
"system.img" = { rule = { node = "image", output = "image" } }

[systems.custom-outputs-edge.outputs]
"system.img" = { rule = { node = "image", output = "image" } }
"system-build-info.json" = { select = { source = { input = "rootfs" }, path = "etc/rugix/system-build-info.json", kind = "file" } }
"sbom.vex.json" = { rule = { node = "sbom", output = "sbom.vex.json" } }
"sbom.cdx.json" = { rule = { node = "sbom", output = "sbom.cdx.json" } }
"system.img.zip" = { rule = { node = "image-archive", output = "archive" } }
"system.raw" = { rule = { node = "image", output = "image" } }
```

Build it:

```sh
./run-bakery bake system custom-outputs-edge --release-version 0.0.0-dev
```

The `image-archive` rule is `unipi/zip`; its `tree` input gives the archive
its member name and source. The `tree` mapping selects the image from the
`image` node, and the separate `archive` output of `unipi/zip` is published as
`system.img.zip`. The `system.raw` entry selects the same underlying image
artifact under a second file name — an alias, not an override.

> Publishing an existing artifact under another file name — like `system.raw` —
> needs only an entry in `[systems.<name>.outputs]`. No new rule is needed.

The result is:

```text
build/custom-outputs-edge/
├── system.img
├── system.img.zip
├── system.raw
├── system-build-info.json
├── sbom.vex.json
├── sbom.cdx.json
└── ...
```

## Choosing the layout provider

The shared graph uses `unipi/product-layout` by default, but requires its
product explicitly. Select the Edge layout this way:

```toml
[systems.<name>.rules.image.rules.default-layout]
parameters.product = "edge"
```

For Gate, specify `product = "gate"` instead. The binding applies to the
selected provider inside the image rule's scope.

To use your own layout file instead — input path relative to the downstream
project — select the file provider:

```toml
[systems.<name>.rules.image.rules.default-layout]
uses = "unipi/file-layout"
inputs.layout = { path = "layouts/custom-edge.toml" }
```

Any other provider returning a layout file can replace it. The layout provider
is never inferred from the layer, system, or image name.

## Apply the same pattern to your rule

`image` output is simply an artifact reference. Any custom rule accepting an
assembled image can receive it through an input binding:

```toml
inputs.image = { rule = { node = "image", output = "image" } }
```

Additional files can go into the same `zip` input tree with an entry per file.
Use a project-local rule only when the generic ZIP and publication mappings do
not provide the transformation you need.

## Custom graphs

Standalone systems build explicitly — `[systems.<name>.outputs]` selects what
gets published, and creating an output inside a rule does not publish it. For
release-style pipelines such as `unipi/release-baseos`, check the rule's
declared output names (`layout`, `image`, `partitions` on the image graph, plus
the SBOM outputs) rather than assuming they match a reserved `target`.
