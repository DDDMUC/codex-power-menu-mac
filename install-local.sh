#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
marketplace_root="$HOME/.agents/plugins"
plugin_dir="$marketplace_root/chatgpt-power-menu"
marketplace_file="$marketplace_root/marketplace.json"

mkdir -p "$marketplace_root" "$plugin_dir"
rsync -a --delete \
  --exclude '/.git/' \
  --exclude '/node_modules/' \
  "$repo_root/" "$plugin_dir/"

python3 - "$marketplace_file" <<'PY'
import json
import os
import sys
import tempfile

marketplace_path = sys.argv[1]
plugin_name = "chatgpt-power-menu"
plugin_entry = {
    "name": plugin_name,
    "source": {"source": "local", "path": "./.agents/plugins/chatgpt-power-menu"},
    "policy": {"installation": "AVAILABLE", "authentication": "ON_INSTALL"},
    "category": "Productivity",
}

if os.path.exists(marketplace_path):
    with open(marketplace_path, "r", encoding="utf-8") as f:
        marketplace = json.load(f)
else:
    marketplace = {
        "name": "personal-local",
        "interface": {"displayName": "Personal local plugins"},
        "plugins": [],
    }

if not isinstance(marketplace, dict) or not isinstance(marketplace.get("plugins"), list):
    raise SystemExit(f"Unsupported marketplace format: {marketplace_path}")

plugins = marketplace["plugins"]
for index, existing in enumerate(plugins):
    if isinstance(existing, dict) and existing.get("name") == plugin_name:
        plugins[index] = plugin_entry
        break
else:
    plugins.append(plugin_entry)

fd, temporary_path = tempfile.mkstemp(prefix="marketplace.", suffix=".json", dir=os.path.dirname(marketplace_path))
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(marketplace, f, ensure_ascii=False, indent=2)
        f.write("\n")
    os.replace(temporary_path, marketplace_path)
except Exception:
    try:
        os.unlink(temporary_path)
    except OSError:
        pass
    raise
PY

printf '%s\n' "Installed local marketplace source at: $marketplace_file"
printf '%s\n' "Plugin package: $plugin_dir"
printf '%s\n' 'Restart ChatGPT Desktop once, then open Plugins > Personal local plugins and install ChatGPT Power Menu.'
