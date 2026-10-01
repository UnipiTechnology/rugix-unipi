# Rule invocations (standalone rule runs)

A rule invocation is a small TOML file that binds a rule's inputs, parameters
and secrets so it can be run directly — without a project system or layer.

## Pattern

Save it as `build-rule.toml` (name is free) and run:

```sh
./run-bakery bake rule build-rule.toml build/result
```

```toml
uses = "unipi/<rule>"           # or a local rule, e.g. rules/my-rule/rule.toml

inputs.<name> = { path = "..." } # file/directory source
inputs.<name> = { tree = {} }    # tree that provides no extra entries
inputs.<name> = { rule = { node = "...", output = "..." } }  # rule output source
parameters.<name> = "..."
secrets.<name> = { path = "..." }
```

Outputs land in `build/result/`.

## When to use

- **One-off work** not meant to be a system artifact, e.g. rebuild an SBOM,
  regenerate an image-layout-dependent file.
- **Ad-hoc evaluation** of a rule's behavior before wiring it into a system.
- **`bake rule` is cache-friendly** — output caching and cache reuse are
  identical to the graph path; unchanged inputs skip the work.

## Worked example — SBOM regeneration

The `sbom-enriched-cdx` rule scans a baked rootfs and generates the enriched trivy CycloneDX SBOM + VEX. To run it standalone against a rootfs tree (e.g. a fresh build output):

```toml
uses = "unipi/sbom-enriched-cdx"
inputs.rootfs = { path = "<path-to-rootfs-tree>" }
```

```sh
./run-bakery bake rule build-rule.toml build/sbom
```

The script entry points to `prep-swu.py`-style helpers for the bundle rule
and `enrich-cdx.py` for the SBOM rule — see the respective rule READMEs.

## Notes

- The output path argument is relative to the project directory.
- Secrets are bound via `secrets.<name> = { path = "..." }` exactly the same
  as in systems — the invocation does not need to flow through a system.
- Rules with a graph (`image-raw`, `release-baseos`) require their whole
  graph to be bound; in a plain invocation that means binding every input
  the graph declares. Prefer system-level wiring for graph rules.
- `unipi/sbom-enriched-cdx` is a good standalone example;
  `release-baseos` is not a good standalone invocation.
