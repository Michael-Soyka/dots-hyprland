#!/usr/bin/env bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BLENDER_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/blender"
GENERATED_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/generated"

[[ -d "$BLENDER_CONFIG_DIR" && -f "$GENERATED_DIR/colors.json" ]] || exit 0

for version_dir in "$BLENDER_CONFIG_DIR"/*/; do
    version_dir="${version_dir%/}"
    [[ "$(basename "$version_dir")" =~ ^[0-9]+\.[0-9]+$ ]] || continue
    mkdir -p "$version_dir/scripts/startup"
    ln -sf "$SCRIPT_DIR/material_you_theme.py" "$version_dir/scripts/startup/material_you_theme.py"
done

# Atomic replace, Blender polls this file
mkdir -p "$GENERATED_DIR/blender"
cp "$GENERATED_DIR/colors.json" "$GENERATED_DIR/blender/colors.json.tmp"
mv "$GENERATED_DIR/blender/colors.json.tmp" "$GENERATED_DIR/blender/colors.json"
