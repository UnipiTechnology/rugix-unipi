# Add your own software (package-based)

The canonical way to add software to a Unipi edge image: a project-local
*recipe* installed through a layer.

## 1. Recipe directory

Create `recipes/<name>/` in your project:

```
recipes/<name>/
├── recipe.toml
└── steps/
    └── 00-install.sh
```

`recipe.toml`:

```toml
description = "Install <package>"

[parameters]
# Always define parameters with defaults; they default from layer
# configurations or parameter files.
version = { default = "" }
```

`steps/00-install.sh`:

```sh
#!/bin/sh
set -eu

apt-get update -y
apt-get install -y <package>

# Step scripts see their recipe parameters via RECIPE_PARAM_<NAME>:
# RECIPE_PARAM_VERSION="${RECIPE_PARAM_VERSION:-}"
```

Requirements:

- Parameters become environment variables `RECIPE_PARAM_<PARAM_NAME>` with
  the name uppercased and `-` replaced by `_`.
- Steps run inside the rootfs image; use absolute paths.
- Installing packages requires working `apt` — the `apt-repo` recipe (already
  in the Unipi BaseOS layers) provides the sources.
- Name your files `NN-<verb>.sh` so they run in order.

Multiple `steps/*.sh` run in lexical order; `steps/00-install.sh` reads
parameters and runs after dependencies.

## 2. Wire into a layer

`layers/<name>.toml`:

```toml
parent = "unipi/baseos-edge"

recipes = [
    "<your-recipe>",
]

[parameters."<your-recipe>"]
version = ""   # or leave the default
```

Layer parameters resolve to the layer's recipes by recipe name; for
repository recipes use the `repo/recipe` form, e.g. `[parameters."unipi/cfg-radio"]`.

## 3. Declare the system

```toml
[systems.<name>]
layer = "<your-layer>"
architecture = "arm64"
```

## 4. Bake

```sh
./run-bakery bake system <name> --release-version 0.0.0-dev
```

Expected output: `build/<name>/system-<name>.img` (plus `update-<name>.zip` and the SBOMs).

## Parameter files

For per-build parameter overrides without editing the layer, create
`parameters.toml`:

```toml
["<your-recipe>"]
version = "1.2.3"
```

and pass it to the bake:

```sh
./run-bakery bake system <name> --release-version 0.0.0-dev --param-file parameters.toml
```

See [new-layer-system.md](new-layer-system.md) for the full system-binding
example, [ssh-key-mixin.md](ssh-key-mixin.md) for the parameter-vs-mixin
choice, and the `node-red` template in `templates/node-red/` for a runnable
reference implementation.
