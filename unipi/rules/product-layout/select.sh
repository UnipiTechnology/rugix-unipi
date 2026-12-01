#!/bin/sh
set -eu

WORK=/run/rugix/bakery/work
product=$(jq -r '.product // ""' "$WORK/parameters.json")
if [ -z "$product" ]; then
    echo "product must be specified: expected edge, gate, patron or neuron" >&2
    exit 1
fi

case "$product" in
    edge|gate|patron|neuron) ;;
    *) echo "unsupported product '$product': expected edge, gate, patron or neuron" >&2; exit 1 ;;
esac

src="$WORK/inputs/layouts/$product.toml"
if [ ! -f "$src" ]; then
    echo "layout for product '$product' not found: $src" >&2
    exit 1
fi

mkdir -p "$WORK/outputs"
cp "$src" "$WORK/outputs/layout.toml"
