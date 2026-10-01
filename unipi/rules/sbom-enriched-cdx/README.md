# SBOM Rule

Generates the image SBOM as an **enriched trivy CycloneDX** plus the adapted
kernel **VEX** and replaces the standard (syft-sourced) bakery SBOM.
Declared for a system via:

```toml
[systems.<system>.sbom]
uses = "unipi/sbom"
```

From then on, **every bake** (`bake image` and `bake bundle` alike) runs this
rule in place of the standard SBOM node and publishes its outputs directly
into `build/<system>/`:

| output | content |
|---|---|
| `sbom.cdx.json` | enriched trivy CycloneDX — **the canonical SBOM** consumed by CI/DependencyTrack |
| `sbom.vex.json` | kernel VEX adapted to the image BOM (possibly empty) |
| `sbom.zip` | `sbom/<system>.cdx.json` + `sbom/<system>.vex.json` (reference shape) |

Because the declared rule replaces the standard node, the syft
`sbom.cdx.json` and its `sbom.spdx.json` sibling never exist on declared
systems — there is nothing to overwrite or reconcile, no post-processing step,
and nothing for CI to remember to run. (Decision, with the accepted cost:
always-on — every dev bake pays the trivy scan, ~1–3 min; the rule cache
reuses results while the baked filesystem content is unchanged.)

The rule stays runnable standalone through `bake rule` with ad-hoc
invocations, e.g. for SBOM regeneration without a rebuild.

## Behavior

* extracts the baked root filesystem tar (the partition whose `root` contains
  every other partition's root, same locator as the raw rule),
* `trivy rootfs --offline-scan --pkg-types os,library --format cyclonedx`
  (flags pinned; output stable across trivy versions),
* `enrich-cdx.py` — component SBOM merge, CPE, pedigree, supplier rewrite,
  origin tagging (verbatim from the reference packaging; stdlib-only),
* `gen-vex.py` — rewrites `affects[].ref` from the kernel VEX
  (`/usr/share/doc/unipi-kernel/vex.cdx.json`) to the image SBOM's
  `metadata bom-ref` so DependencyTrack applies the suppressions (verbatim;
  emitted cleanly empty if the rootfs carries no kernel VEX),
* runs in the `trivy` environment (`unipi/envs/trivy`, upstream-pinned
  trivy — not in Debian apt) so the whole flow is reproducible inside the
  bake sandbox.

Inputs bind from the assembly scope by name:

| input | content |
|---|---|
| `rootfs` | tree to scan (`trivy rootfs` — a plain directory, not a tar): the assembled root filesystem |
| `context` | build context — system name for the archive members |

No parameters, no secrets: scanning is read-only and offline.
