# Advanced: build software from source

[00-customize-baseos-image.md](00-customize-baseos-image.md) covers
package-based installs. This example builds a package from source instead, then
installs the resulting Debian packages into an image.

The worked example is [`unipi-tools`](https://github.com/UnipiTechnology/unipi-tools) — C sources with upstream packaging under `debian/`. Debian's `debian/rules` takes care of autoreconf, configure, compilation, staging and splitting the binaries into:

- `unipi-tools-libs` — shared library, required by the other tools,
- `unipi-modbus-tools` — Modbus TCP server,
- `unipi-firmware-tools` — firmware update utilities,
- `unipi-tools-dev` — headers and development files.

The pattern is a **rule → package artifacts → recipe inputs → installation step**. No custom binary staging duplicating upstream's `debian/` packaging.

The [`cookbook-pkg-source-build`](../../templates/cookbook-pkg-source-build/) template implements
this flow with a checksum-verified upstream release download. The local source
checkout below is the variant to use while modifying the source yourself.

## 1. Tooling environment

The following example targets **arm64 from an amd64 builder**. It uses an actual Debian cross toolchain plus arm64 library dependencies.

`envs/unipi-tools/Dockerfile`:

```dockerfile
FROM debian:trixie

RUN dpkg --add-architecture arm64 && \
    apt-get update && apt-get install -y --no-install-recommends \
        build-essential debhelper dh-autoreconf devscripts \
        crossbuild-essential-arm64 pkg-config systemd-dev \
        libmodbus-dev:arm64 libsystemd-dev:arm64 \
        libmhash-dev:arm64 libi2c-dev:arm64 && \
    rm -rf /var/lib/apt/lists/*

# Prefer arm64 library metadata while retaining native shared metadata,
# including systemd.pc from the systemd-dev package.
ENV PKG_CONFIG_PATH=/usr/lib/aarch64-linux-gnu/pkgconfig

WORKDIR /work
```

The target library list comes from `debian/control`'s `Build-Depends`.
Debian Trixie's `systemd-dev` package additionally supplies the native,
architecture-independent `systemd.pc` queried by upstream's configure script.
Upstream's README also lists `./autogen.sh`, configure and make, but
`debian/rules` already invokes the build system for you.

## 2. Build the Debian packages

`rules/build-tools/rule.toml`:

```toml
description = "Build the Debian packages from a unipi-tools source tree"

[inputs.source]
kind = "directory"
description = "unipi-tools checkout"

[execution]
type = "run"
env = "unipi-tools"
command = ["/bin/sh", "/run/rugix/bakery/work/rule/build.sh"]

[execution.outputs.packages]
kind = "directory"
path = "packages"
description = "Debian packages produced by dpkg-buildpackage"
```

`rules/build-tools/build.sh`:

```sh
#!/bin/sh
set -eu

WORK=/run/rugix/bakery/work
IN=$WORK/inputs
OUT=$WORK/outputs
ARCH=arm64

cp -r "$IN/source" source
cd source

# Upstream intentionally ignores debian/changelog, so provide a local one.
UPSTREAM_VERSION=$(git describe --tags --always --abbrev=6 2>/dev/null || cat version)
cat > debian/changelog <<EOF
unipi-tools (${UPSTREAM_VERSION}+local.1) unstable; urgency=medium

  * Local build with dpkg-buildpackage.

 -- Packager <packager@localhost>  $(date -R)
EOF

# The environment above already supplies the target dependencies. -d avoids
# asking dpkg-buildpackage to resolve them against the wrong architecture.
dpkg-buildpackage -us -uc -b -a "$ARCH" -t aarch64-linux-gnu -d

PKG_VERSION=$(dpkg-parsechangelog -S Version)
install -d "$OUT/packages"
cp ../*_"${PKG_VERSION}_${ARCH}.deb" "$OUT/packages/"
```

Retaining `.git` in the source checkout is not required: `./autogen.sh` and the packaging build work from the source tree. The version uses the last tag, current commit, or the upstream `version` file as its source.

`-t aarch64-linux-gnu` supplies the host GNU triple used by configure and dh_auto_configure. If the builder itself is arm64, build natively instead — remove `-t` and use native unqualified `libmodbus-dev`, `libsystemd-dev`, `libmhash-dev` and `libi2c-dev` in the environment.

## 3. Install the produced artifacts

`recipes/install-tools/recipe.toml`:

```toml
description = "Install locally built Unipi tools"

[inputs.packages]
kind = "directory"
description = "unipi-tools Debian packages"
```

`recipes/install-tools/steps/00-install.sh`:

```sh
#!/bin/sh
set -eu

# apt-get, rather than raw dpkg -i, resolves runtime dependencies.
apt-get update -y
apt-get install -y --allow-downgrades "$RECIPE_INPUTS_DIR"/packages/*.deb
dpkg -L unipi-firmware-tools
```

`RECIPE_INPUTS_DIR` is read-only. Do not derive the input collection by executing against the host root so nothing leaks from the builder into the target rootfs.

The wildcard installs all generated packages, including `unipi-tools-dev`; the final `dpkg -L` command only lists the installed files as a check. A pinned local package can be older than its repository counterpart, so `--allow-downgrades` explicitly permits that replacement. To exclude development headers from the image, select only the required `.deb` files in the recipe or filter the package output directory.

## 4. Bind the build into a layer

`layers/custom.toml`:

```toml
parent = "unipi/baseos-edge"

recipes = [
    "install-tools",
]

[rules.build-tools]
uses = "build-tools"
inputs.source = { path = "src/unipi-tools/" }

[inputs.install-tools]
packages = { rule = { node = "build-tools", output = "packages" } }
```

The local rule name is `build-tools`; the source tree at `src/unipi-tools/` must contain `configure.ac` and `debian/rules`. Bootstrapping such a tree with `git clone https://github.com/UnipiTechnology/unipi-tools src/unipi-tools` keeps source management in the project, not in an opaque build script.

The layer binds a directory of build artifacts to a named recipe input. Changing the source tree invalidates the build rule; changing the recipe invalidates later image work. Upstream `debian/*` defines which packages and files exist.

The remaining image configuration lives in the template and `unipi/default-image`; these subsections focus on building the packages and passing them into the layer without duplicating the image graph.

## Standalone invocation

To verify just package construction, invoke the rule directly:

```toml
# build-tools.toml
uses = "build-tools"
inputs.source = { path = "src/unipi-tools/" }
```

```sh
./run-bakery bake rule build-tools.toml build/tools
```

Expected output: Debian files under `build/tools/packages/`. This still needs the `unipi-tools` environment, just not an entire system image or hardware device.

## Notes and caveats

- `debian/changelog` is not an upstream static file. Supply a generated changelog and a deliberate package-version policy; a moving source branch by itself is not reproducible output versioning.
- Build dependencies belong in the environment, not the final image. The runtime dependencies are installed into the rootfs by the local `.deb` metadata and `apt-get`.
- The four package subsets are an upstream packaging decision; use them instead of copying `.so` binaries and utilities manually.
- The example does not rebuild a kernel or need kernel headers. It is an ordinary Debian cross/package-build example.
- Adapt the `-a/-t` flags if building another architecture; `aarch64-linux-gnu` is specifically for arm64.
