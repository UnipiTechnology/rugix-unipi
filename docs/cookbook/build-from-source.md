# Build software from source

`add-software.md` covers package-based installs. This recipe covers source
builds — e.g. software with no apt package, or a module that needs a specific
target kernel.

The worked example here is **`unipi-kernel-modules`**
(https://github.com/UnipiTechnology/unipi-kernel-modules), Unipi's out-of-tree
kernel modules (`unipi-mfd`, `unipi-rfkill`), built against the kernel tree.
The full internal reference for this pattern is the private
`unipi-internal/kernel-build` rule (private repo, not published).

## The pattern, in three parts

```
rules/build-kernel-modules/
├── rule.toml          # inputs, execution, outputs
└── build.sh            # the actual build

envs/kernel-modules/
└── Dockerfile          # tooling environment

recipes/install-kernel-modules/
├── recipe.toml         # declares the .ko inputs
└── steps/00-install.sh # installs the .ko files into the rootfs

layers/<name>.toml      # binds rule outputs into the recipe
```

### 1. Tooling environment

`envs/kernel-modules/Dockerfile` — Debian trixie with a cross-compiler and
build tools (adapted from the internal kernel environment):

```dockerfile
FROM debian:trixie
RUN apt-get update && apt-get -y install \
    build-essential git bc libssl-dev flex bison \
    gcc-aarch64-linux-gnu kmod rsync
WORKDIR /work
```

### 2. The rule

`rules/build-kernel-modules/rule.toml`:

```toml
description = "Build unipi-kernel-modules out-of-tree"

[inputs.modules]
kind = "directory"
description = "unipi-kernel-modules source tree"

[inputs.kernel-tree]
kind = "directory"
description = "Target kernel source tree to build modules against"

[execution]
type = "run"
env = "kernel-modules"
command = ["/bin/sh", "/run/rugix/bakery/work/rule/build.sh"]

[execution.outputs.modules]
kind = "directory"
description = "Built kernel modules (all .ko files)"
path = "modules"
```

`rules/build-kernel-modules/build.sh` — make against the kernel tree, copy
the resulting `.ko` files as rule outputs (paths must match the
`[execution.outputs.*]` declarations):

```sh
#!/bin/sh
set -eu
WORK=/run/rugix/bakery/work
IN=$WORK/inputs
OUT=$WORK/outputs

cp -r "$IN/modules" modules
# The out-of-tree modules in `modules/<name>/` build against a kernel source
# tree. (The internal flow additionally cleans prebuilt artifacts checked
# into the module repositories before building.)
(cd modules/unipi-mfd    && make ARCH=arm64 CCPREFIX=aarch64-linux-gnu- LINUX_DIR_PATH="$IN/kernel-tree" all)
(cd modules/unipi-rfkill && make ARCH=arm64 CCPREFIX=aarch64-linux-gnu- LINUX_DIR_PATH="$IN/kernel-tree" all)

# Collect every .ko into the modules output directory.
mkdir -p "$OUT/modules"
find modules -name '*.ko' -exec cp {} "$OUT/modules/" \;
```

### 3. The recipe

`recipes/install-kernel-modules/recipe.toml`:

```toml
description = "Install unipi kernel modules"

[inputs.modules]
kind = "directory"
```

`recipes/install-kernel-modules/steps/00-install.sh`:

```sh
#!/bin/sh
set -eu
KREL=$(uname -r)
install -d "/lib/modules/$KREL/extra"
install -m 0644 "$RECIPE_INPUTS_DIR"/modules/*.ko "/lib/modules/$KREL/extra/"
depmod -a "$KREL" 2>/dev/null || true
```

Recipe inputs are read through `RECIPE_INPUTS_DIR` — one file per declared
input.

### 4. The layer wiring

`layers/custom.toml`:

```toml
parent = "unipi/baseos-edge"

recipes = [
    "install-kernel-modules",
]

[rules.build-modules]
uses = "build-kernel-modules"
inputs.modules    = { path = "src/unipi-kernel-modules/" }
inputs.kernel-tree = { path = "src/unipi-kernel/" }

[inputs.install-kernel-modules]
modules = { rule = { node = "build-modules", output = "modules" } }
```

The recipe stays generic; the layer binds both the rule and the input. This
is the same shape as the internal `demos/mervis-qbee` layer — it is the
authoritative example. Note the real `unipi-mfd` Makefile
produces **11 `.ko` files** — collect every `.ko` into the directory output
rather than naming individual ones.

## Standalone invocation

The rule can also be run without a system — see
[rule-invocations.md](rule-invocations.md):

```toml
# build-modules.toml
uses = "build-kernel-modules"
inputs.modules = { path = "src/unipi-kernel-modules/" }
inputs.kernel-tree = { path = "src/unipi-kernel/" }
```

```sh
./run-bakery bake rule build-modules.toml build/modules
```

## Notes and caveats

- **The kernel tree is a prerequisite, not something to rebuild.** Building
  the target kernel from source (the full internal `kernel-build` flow) is
  postponed here — that is a multi-hour, private-repository pipeline. This
  recipe documents the modules-against-a-tree pattern, which is what you
  need for *custom kernel modules*.
- **Version lock.** The shipped `.ko` files are tied to the kernel tree they
  were built against. A `uname -r` at bake time does not necessarily match
  the rootfs kernel; ship the version-locked `.deb` (like the internal
  repo does) or verify the krel at install time.
- **Structural completeness.** The modules above assume the `modules/*/src`
  layout from `unipi-kernel-modules`. If the repo changes its Makefile
  interface, adjust `build.sh` accordingly.
- For more complex cases (multiple module outputs, versioned debs, DKMS),
  read `demos/mervis-qbee/layers/system-edge.toml` in the internal repo —
  that is exactly this pattern, scaled up.
