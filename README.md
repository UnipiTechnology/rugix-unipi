# Unipi Rugix Recipes

Recipes and layers for building Unipi system images with [Rugix Bakery].

## Quick start

```sh

curl -fSL https://github.com/rugix/rugix-bakery/releases/latest/download/run-bakery > run-bakery
chmod +x run-bakery
./run-bakery init --template-repo https://github.com/UnipiTechnology/unipi-rugix-recipes docker-edge
./run-bakery bake system docker-edge
```

## Layout

- `unipi/` — board support and core Unipi recipes
- `unipi/rules/` — packaging rules (SWU, raw image, RAUC, SBOM) for the Rugix
  Bakery rule engine — see each rule's README
- `unipi/envs/` — tooling environments for the packaging rules
- `templates/` — project templates, listed in `rugix-templates.toml` and usable
  through `rugix-bakery init --template-repo <this repository> --template <name>`;
  `templates/docker-edge/` is an example project (Docker on edge)



[Rugix Bakery]: https://rugix.org/docs/bakery
