#!/usr/bin/env bash
# Regenerate Doom-style turntable sprites with Blender.
#
#   ./tools/doomgen/build.sh                    # every creature
#   CREATURE=jelly ./tools/doomgen/build.sh     # one creature
#   CREATURE=eel ANGLES=16 FRAMES=6 ./tools/doomgen/build.sh
#
# Renders in Blender (CPU, headless), packs each creature into a single atlas
# and writes it into the game's texture folder. Re-run verify afterwards.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BLENDER="${BLENDER_BIN:-blender}"
CREATURE="${CREATURE:-all}"
SIZE="${SIZE:-128}"
SAMPLES="${SAMPLES:-32}"

command -v "$BLENDER" >/dev/null 2>&1 || {
  echo "doomgen: blender not found (set BLENDER_BIN)" >&2
  exit 127
}
command -v python3 >/dev/null 2>&1 || {
  echo "doomgen: python3 not found" >&2
  exit 127
}

# The sub's propeller needs more frames than a swim cycle.
frames_for() {
  case "$1" in
    sub) echo "${FRAMES:-8}" ;;
    *)   echo "${FRAMES:-4}" ;;
  esac
}

build_one() {
  local name="$1"
  local frames
  frames="$(frames_for "$name")"
  local work
  work="$(mktemp -d "${TMPDIR:-/tmp}/doomgen.XXXXXX")"
  echo "rendering $name: ${ANGLES:-8} angles x $frames frames at ${SIZE}px..."
  "$BLENDER" -b --factory-startup \
    --python "$ROOT/tools/doomgen/build_creature.py" -- \
    --creature "$name" \
    --angles "${ANGLES:-8}" --frames "$frames" --size "$SIZE" --samples "$SAMPLES" \
    --out "$work" >"$work/render.log" 2>&1 || {
      echo "doomgen: $name render failed, see $work/render.log" >&2
      tail -20 "$work/render.log" >&2
      exit 1
    }
  python3 "$ROOT/tools/doomgen/pack_sheet.py" --src "$work" \
    --out "$ROOT/abyssal_frontier/assets/textures/${name}_doom.png"
  rm -rf "$work"
}

if [ "$CREATURE" = "all" ]; then
  for name in angler jelly eel sub; do
    build_one "$name"
  done
else
  build_one "$CREATURE"
fi

echo "done. next: ./tools/verify.sh"
