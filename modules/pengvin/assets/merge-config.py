"""Merge the Nix-managed PengVIn keys into the launcher-owned config.toml.

The launcher rewrites config.toml (profiles, pause-menu changes), so Home Manager cannot own the
file. Only the keys given here are set; every other key, comment and profile is kept.
"""

import json
import os
import sys

import tomlkit


def merge(table, values):
    for key, value in values.items():
        if isinstance(value, dict):
            if key not in table or not isinstance(table[key], dict):
                table[key] = tomlkit.table()
            merge(table[key], value)
            continue
        table[key] = value


config_path, managed_path = sys.argv[1], sys.argv[2]
with open(managed_path, encoding="utf-8") as managed_file:
    managed = json.load(managed_file)

document = tomlkit.document()
if os.path.exists(config_path):
    with open(config_path, encoding="utf-8") as config_file:
        document = tomlkit.parse(config_file.read())

merge(document, managed)

os.makedirs(os.path.dirname(config_path), exist_ok=True)
temporary_path = config_path + ".nix-tmp"
with open(temporary_path, "w", encoding="utf-8") as config_file:
    config_file.write(tomlkit.dumps(document))
os.replace(temporary_path, config_path)
