#!/usr/bin/env python3
"""Pack rendered cave tiles into the game's autotile atlas.

Layout must match `CaveBaker`:
  columns = neighbour mask 0..15 (bit 1 up, 2 right, 4 down, 8 left)
  rows 0-7   = floor variants, mask = walls around the cell
  rows 8-15  = wall variants,  mask = floors around the cell

    python3 tools/doomgen/pack_tiles.py --src /tmp/opencode/tiles_final \
        --out abyssal_frontier/assets/textures/cave_tiles3.png
"""
import argparse
import os
import sys

from PIL import Image


def parse_args():
    p = argparse.ArgumentParser()
    p.add_argument("--src", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--variants", type=int, default=8, help="rows per block")
    return p.parse_args()


def main():
    args = parse_args()
    src_variants = 0
    while os.path.exists(os.path.join(args.src, f"f_m00_v{src_variants}.png")):
        src_variants += 1
    if src_variants == 0:
        sys.exit(f"pack_tiles: no f_m00_v*.png in {args.src}")

    with Image.open(os.path.join(args.src, "f_m00_v0.png")) as probe:
        cell = probe.size[0]

    atlas = Image.new("RGBA", (16 * cell, 16 * cell), (0, 0, 0, 255))
    for mask in range(16):
        for row in range(args.variants):
            v = row % src_variants
            f = Image.open(os.path.join(args.src, f"f_m{mask:02d}_v{v}.png")).convert("RGBA")
            w = Image.open(os.path.join(args.src, f"w_m{mask:02d}_v{v}.png")).convert("RGBA")
            atlas.paste(f, (mask * cell, row * cell))
            atlas.paste(w, (mask * cell, (8 + row) * cell))

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    atlas.save(args.out)
    print(f"TILES_PACKED {args.out} {atlas.width}x{atlas.height} cell={cell}")


if __name__ == "__main__":
    main()
