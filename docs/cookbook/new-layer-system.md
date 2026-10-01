# Create a new layer and system

This is the umbrella recipe for "build my own image": layer on BaseOS,
declare a system, bake an image.

## Steps

### 1. Create the layer

`layers/my-edge.toml`:

```toml
parent = "unipi/baseos-edge"

recipes = [
    "pkg-tools",       # from the unipi repository, already used upstream
    "my-recipe",       # project-local recipe
]

[parameters.pkg-tools]
network_tools = "yes"

[parameters.my-recipe]
version = ""
```

`my-recipe` must exist as `recipes/my-recipe/recipe.toml` (see
[add-software.md](add-software.md)). Recipe references resolve like
dependencies: `unipi/<recipe>` for repository recipes, bare name for
project-local recipes.

### 2. Declare the system

`rugix-bakery.toml`:

```toml
[repositories]
unipi = { git = "https://github.com/UnipiTechnology/rugix-unipi.git", branch = "main", dir = "unipi" }

[systems.my-edge]
layer = "my-edge"
architecture = "arm64"
```

`architecture` is required (`arm64`/`amd64`/...). The layer name resolves to
`layers/my-edge.toml` in the project.

### 3. Bake

```sh
./run-bakery bake system my-edge --release-version 0.0.0-dev
```

Expected: `build/my-edge/system-my-edge.img`.

## Deriving release artifacts

For image + update zip + SBOM, add the release rule binding (see
[rule-outputs.md](rule-outputs.md)):

```toml
[systems.my-edge.rules.release]
uses = "unipi/release-baseos"
inputs.layout = { path = "layouts/edge.toml" }   # optional local geometry
parameters.image-name = "my-edge"
parameters.mmcdev = "/dev/mmcblk0"

[systems.my-edge.outputs]
"system-my-edge.img" = { rule = { node = "release", output = "image" } }
"update-my-edge.zip" = { rule = { node = "release", output = "update.zip" } }
```

You will need a `layouts/edge.toml` in your project — a plain `ImageLayout`
document. The simplest is to copy `unipi/layouts/edge.toml` (MBR, single
boot) into your project and adjust sizes.

## Notes

- Project-local layers always `parent = "unipi/baseos-edge"` — do NOT
  re-implement BaseOS. For a minimal footprint see
  [minimal-system.md](minimal-system.md).
- `exclude` (layer property) removes recipes from the parent. See
  [minimal-system.md](minimal-system.md).
- The layer's `recipes` list binds keys in `[parameters.*]` and
  `[inputs.*]` by recipe name; repository names go in quotes:
  `[parameters."unipi/apt-repo"]`.
