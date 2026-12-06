#!/usr/bin/env python3
"""Pack rendered turntable frames into one atlas.

    python3 tools/doomgen/pack_sheet.py --src /tmp/opencode/sheet --out assets/textures/hunter.png

Reads <src>/frames.json (written by build_creature.py) and writes <out> as a
grid where row = facing angle and column = animation frame, plus a sibling
<out>.json describing the layout for the Godot node.
"""
import argparse
import json
import os
import sys

from PIL import Image


def parse_args():
    p = argparse.ArgumentParser()
    p.add_argument("--src", required=True, help="directory of aNN_fMM.png renders")
    p.add_argument("--out", required=True, help="output atlas PNG")
    p.add_argument("--meta", default=None, help="output JSON (default: <out>.json)")
    return p.parse_args()


def main():
    args = parse_args()
    with open(os.path.join(args.src, "frames.json"), encoding="utf-8") as fh:
        meta = json.load(fh)

    angles = meta["angles"]
    frames = meta["frames"]
    cell = meta["cell"]

    atlas = Image.new("RGBA", (cell * frames, cell * angles), (0, 0, 0, 0))
    missing = []
    for a in range(angles):
        for f in range(frames):
            path = os.path.join(args.src, f"a{a:02d}_f{f:02d}.png")
            if not os.path.exists(path):
                missing.append(os.path.basename(path))
                continue
            with Image.open(path) as im:
                if im.size != (cell, cell):
                    sys.exit(f"pack_sheet: {path} is {im.size}, expected {(cell, cell)}")
                atlas.paste(im.convert("RGBA"), (f * cell, a * cell))

    if missing:
        sys.exit("pack_sheet: missing frames: " + ", ".join(missing))

    out_dir = os.path.dirname(os.path.abspath(args.out))
    os.makedirs(out_dir, exist_ok=True)
    atlas.save(args.out)

    layout = {
        "texture": os.path.basename(args.out),
        "cell": cell,
        "columns": frames,
        "rows": angles,
        "hframes": frames,
        "vframes": angles,
        "order": "row = facing angle, column = animation frame",
    }
    meta_path = args.meta or os.path.splitext(args.out)[0] + ".json"
    with open(meta_path, "w", encoding="utf-8") as fh:
        json.dump(layout, fh, indent=2)

    print(f"PACKED {args.out} {atlas.width}x{atlas.height} ({angles} angles x {frames} frames)")
    print(f"LAYOUT {meta_path}")


if __name__ == "__main__":
    main()
