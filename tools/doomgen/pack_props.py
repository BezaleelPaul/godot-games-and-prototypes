#!/usr/bin/env python3
"""Pack rendered props into the 8 x 4 decor atlas the baker expects."""
import argparse, os, sys
from PIL import Image

DESIGNS = 8  # bones, lava, eggs, glow, rock, coral, kelp, crystal
OVERRIDES = {12: (3, 0), 13: (3, 1), 15: (2, 0)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    cell = 96
    atlas = Image.new("RGBA", (DESIGNS * cell, 4 * cell), (0, 0, 0, 0))
    for slot in range(32):
        design, variant = OVERRIDES.get(slot, (slot % DESIGNS, slot // DESIGNS))
        path = os.path.join(a.src, f"p_{design}_{variant}.png")
        if not os.path.exists(path):
            sys.exit(f"pack_props: missing {path}")
        atlas.paste(Image.open(path).convert("RGBA"), ((slot % DESIGNS) * cell, (slot // DESIGNS) * cell), Image.open(path).convert("RGBA"))
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    atlas.save(a.out)
    print(f"PROPS_PACKED {a.out} {atlas.width}x{atlas.height}")


if __name__ == "__main__":
    main()
