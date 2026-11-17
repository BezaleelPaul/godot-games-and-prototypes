#!/usr/bin/env bash
# Launch Abyssal Frontier with the Godot 4 executable available on PATH.
set -e
cd "$(dirname "$0")"
if command -v godot >/dev/null 2>&1; then
  exec godot --path . "$@"
elif command -v godot4 >/dev/null 2>&1; then
  exec godot4 --path . "$@"
else
  echo "Godot 4 was not found on PATH. Open project.godot with the Godot editor instead." >&2
  exit 1
fi
