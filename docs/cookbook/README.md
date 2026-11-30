# Cookbook

Task-oriented guides backed by runnable templates. Each guide is built around a
working template under `templates/`; start from that template, make one change
at a time, and bake. When the ordinary recipe/layer path is not enough, the
advanced examples cover the graph-level alternatives.

Complete the [README quick start](../../README.md#build-your-first-custom-image)
to install and configure Bakery before following a guide.

Each guide links to its corresponding runnable project. Initialize it with
`run-bakery init --template-repo` from within your new project, rather than
passing a template path outside the project into Bakery's isolated container.

## Getting started

1. [Customize a BaseOS image](00-customize-baseos-image.md) — change
   packages and files in `bootstrap-edge`, then select published artifacts.
2. [Add another build output](01-customizing-build-outputs.md) — ZIP an image
   or publish the same artifact under another name using the predefined
   `target` pipeline.
3. [Development variants](02-development-overrides.md) — configure an SSH
   development image with a mixin or an ephemeral parameter file. This guide
   also explains how final cleanup fits after customizations.

Additional application examples are [Docker](../../templates/example-docker/)
and [Node-RED](../../templates/example-node-red/).

## Advanced examples

- [Build software from source](50-build-from-source.md) — use Debian packaging
  in an isolated build environment and pass packages into an image through
  read-only recipe inputs. The `unipi-tools` build is a worked example, not a
  requirement to build that particular package.
- [Write rootfs metadata during assembly](51-metadata.md) — put release-derived
  information into `/etc` and feed the transformed rootfs into a custom image
  graph.
- [Slim an image](52-minimal-system.md) — own the complete recipe selection
  when inheriting BaseOS cannot produce the composition you need. This is an
  advanced maintenance trade-off, not a smaller quickstart.
