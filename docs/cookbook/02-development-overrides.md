# Development variants

Use a mixin for a variant that needs structure or configuration without another
full layer definition. The common case is an SSH-capable development image
next to the production image, with no change to the shared BaseOS layer.

The [`cookbook-ssh-mixin`](../../templates/cookbook-ssh-mixin/) template is a
complete example. Replace its demonstration password and placeholder key
before deploying; the placeholder key cannot authenticate.

## Define and select a mixin

`mixins/ssh.toml` adds the default-user recipe with an explicit development
password:

`mixins/ssh.toml`:

```toml
recipes = ["unipi/cfg-default-user"]

[parameters."unipi/cfg-default-user"]
username = "unipi"
factory_default_password = "no"
password = "<development-password>"
authorized_keys = "ssh-ed25519 <your-public-key> <comment>"
```

`factory_default_password = "no"` prevents this recipe run from installing
first-boot password provisioning. With the default `yes`, the factory password
is provisioned at first boot and expired, forcing a change at first login. An
explicit `password` is set directly and is non-expiring. The two modes are
mutually exclusive: a non-empty `password` together with the factory flow is an
error, so set `factory_default_password = "no"` explicitly.

Replace the development password and public key before deployment, and never
commit a real password. Deployment public keys are generally fine in VCS; the
placeholder key provides no access.

The mixin is selected on the system rather than added to the shared layer:

`rugix-bakery.toml`:

```toml
[systems.my-edge]
layer = "unipi/baseos-edge"
architecture = "arm64"
mixins = ["ssh"]
```

Alternatively, omit `mixins = ["ssh"]` from the system declaration and enable
the mixin for one bake:

```sh
./run-bakery bake system my-edge --release-version 0.0.0-dev --enable-mixin ssh
```

`--enable-mixin` adds to any mixins configured on the system.

Build:

```sh
./run-bakery bake system my-edge --release-version 0.0.0-dev
```

The resulting image contains `/home/unipi/.ssh/authorized_keys`, owned by
`unipi`. SSH keys and the password are independent mechanisms; an authorized
key never replaces the password flow.

## Understand mixin semantics

A mixin is a later layer fragment. Its recipes run after the preceding layer
and receive the built rootfs.

Each fragment resolves recipe parameters independently in this order:

1. `--param-file` values, if supplied;
2. parameters in the current fragment (layer or mixin);
3. recipe defaults.

Repeating a recipe runs it again on the resulting rootfs, with previous
filesystem changes still in place. Supply every value the recipe needs; a value
not provided by the parameter file or current fragment uses its recipe default.

> **Warning:** A later run does not clean up changes from an earlier run. For
> example, differently named `/etc/systemd/system/sshd.service.d/10-dev.conf`
> and `20-debug.conf` drop-ins can both remain installed instead of one
> replacing the other. Explicitly remove or rewrite stale configuration when
> parameters change.

This is useful for last-stage policies too. For example, enabling
`unipi/img-cleanup` after the software mixins removes package indexes and
other build-time content at the end:

```sh
./run-bakery bake system my-edge \
  --release-version 0.0.0-dev \
  --enable-mixin unipi/img-cleanup
```

Cleanup should not run before other recipes that need APT metadata. The
official BaseOS release definitions enable this mixin; development templates
do not.

## Choose a mixin, layer parameter, or parameter file

| Mechanism | Appropriate use |
|---|---|
| Layer parameter | A value that every image derived from the layer should share. |
| Mixin | Structure or configuration for one system, enabled by default in that system. |
| Parameter file | A value supplied for one bake without editing the project. |

Pass a parameter file with `--param-file parameters.toml`. It takes precedence
over both layer and mixin values. For the default-user recipe its namespace is:

```toml
["unipi/cfg-default-user"]
password = "<development-password>"
factory_default_password = "no"
authorized_keys = "ssh-ed25519 <your-public-key> <comment>"
```

Authorized SSH keys are public keys, not private credentials. Deployment
public keys are generally fine to include in VCS; the placeholder provides no
access.

> The `password` value in this example is a plain recipe parameter, not a
> secret input: it lives wherever the parameters are written down. For
> genuinely private recipe inputs, use the appropriate secret-input mechanism
> rather than a mixin or parameter-file value; for password examples, use a
> parameter file kept private and out of version control.
