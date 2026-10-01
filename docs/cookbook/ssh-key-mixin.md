# SSH access via a system mixin

A **mixin** is a small layer fragment that adds recipes and configuration
*after* the selected layer. It is the cleanest way to add a capability — e.g.
SSH access with a key — to a system without forking the whole layer.

## Steps

### 1. Define the mixin

`mixins/ssh.toml`:

```toml
recipes = [
    "unipi/cfg-default-user",
]

[parameters."unipi/cfg-default-user"]
username = "unipi"
authorized_keys = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI... user@example"
```

Notes:

- `unipi/cfg-default-user` (not `core/ssh`) is the recipe this repository
  uses: it manages the `unipi` account, sudo and authorized SSH keys, and its
  `authorized_keys` parameter takes newline-separated keys.
- Recipes in mixins run with the layer's parameters resolved; the mixin
  parameter block above overrides only what you care about.

### 2. Select it for the system

```toml
[systems.my-edge]
layer = "my-edge"
mixins = ["ssh"]
architecture = "arm64"
```

The system builds the layer, then applies the mixin, then assembles. The
mixin is not visible in the layer; it can be dropped per-system without
touching a second layer.

### 3. Bake

```sh
./run-bakery bake system my-edge --release-version 0.0.0-dev
```

Expected: `/home/unipi/.ssh/authorized_keys` in the image, owned by `unipi`,
containing the uploaded key.

## Alternatives and when to use each

| Option | Where | When |
|---|---|---|
| Mixin | `mixins/ssh.toml` + `mixins = ["ssh"]` | Per-system capability; separate dev/prod images |
| Layer parameters | `[parameters."unipi/cfg-default-user"]` in the layer | Same key baked into every image of the layer |
| `--param-file` | `parameters.toml` + `bake ... --param-file parameters.toml` | Per-build keys without editing any file |

`--param-file` values take precedence over layer and mixin parameters.

## Security notes

- `authorized_keys` is written into the image in cleartext — this is the
  intended mechanism for known-device deployments, not secret transport.
  Don't paste personal keys into git. Use a real deployment key provisioned
  per device, or `--param-file` for per-build overrides.
- The mixin file is part of the project; its keys show up in `git log`.
  If a mixin needs secrets, prefer the parameter-file flow and keep that
  file untracked.
