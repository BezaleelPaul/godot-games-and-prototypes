#!/usr/bin/env bash
# Switch a Godot project's renderer safely.
#
#   ./tools/set_renderer.sh compatibility [project]
#   ./tools/set_renderer.sh mobile [project]
#   ./tools/set_renderer.sh forward_plus [project]
#
# compatibility = OpenGL, lightest, best for 2D and Intel iGPUs.
# mobile        = Vulkan, 3D on low-end/mobile hardware.
# forward_plus  = Vulkan, desktop 3D features. Do not use on integrated GPUs.
set -euo pipefail

MODE="${1:-}"
PROJECT="${2:-abyssal_frontier}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

case "$MODE" in
  compatibility|gl_compatibility|gl) VALUE="gl_compatibility" ;;
  mobile) VALUE="mobile" ;;
  forward_plus|forward) VALUE="forward_plus" ;;
  -h|--help|"") sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  *) echo "set_renderer: unknown mode '$MODE' (compatibility|mobile|forward_plus)" >&2; exit 2 ;;
esac

FILE="$ROOT/$PROJECT/project.godot"
[ -f "$FILE" ] || { echo "set_renderer: no project.godot at $FILE" >&2; exit 2; }

if ! grep -q '^\[rendering\]' "$FILE"; then
  printf '\n[rendering]\n' >>"$FILE"
fi

set_key() {
  local key="$1"
  if grep -qE "^${key}=" "$FILE"; then
    sed -i -E "s|^${key}=.*|${key}=\"${VALUE}\"|" "$FILE"
  else
    sed -i -E "/^\[rendering\]/a ${key}=\"${VALUE}\"" "$FILE"
  fi
}

set_key 'renderer/rendering_method'
set_key 'renderer/rendering_method.mobile'

if ! grep -rqE 'type="(Node3D|MeshInstance3D|Camera3D|CharacterBody3D|WorldEnvironment)"' \
  "$ROOT/$PROJECT/scenes" "$ROOT/$PROJECT/tests" 2>/dev/null; then
  echo "note: $PROJECT has no 3D nodes; gl_compatibility is the right choice." >&2
fi

echo "$PROJECT -> $VALUE"
grep -nE '^renderer/rendering_method' "$FILE"
