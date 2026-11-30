#!/usr/bin/env python3
import json
import tomllib
from pathlib import Path

root = Path(__file__).resolve().parent.parent
with (root / "rugix-templates.toml").open("rb") as registry_file:
    registry = tomllib.load(registry_file)

matrix = []
for template, entry in registry.items():
    with (root / entry["path"] / "rugix-bakery.toml").open("rb") as config_file:
        config = tomllib.load(config_file)
    systems = config.get("systems", {})
    if len(systems) != 1:
        raise ValueError(f"{template}: expected exactly one system, found {len(systems)}")
    matrix.append({"template": template, "system": next(iter(systems))})

print(json.dumps({"template": matrix}, separators=(",", ":")))
