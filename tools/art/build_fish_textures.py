#!/usr/bin/env python3
"""Mottled skin maps for the trench angler.

    python3 tools/art/build_fish_textures.py

Periodic and procedural: dark hide with pale speckles, a fine pore normal.
Applied triplanar in Godot, so the model needs no UVs.
"""
import argparse
import os

import numpy as np
from PIL import Image

from build_rock_textures import fbm


def to_rgb(a):
    if a.ndim == 2:
        a = np.repeat(a[..., None], 3, axis=2)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    n = np.stack([-dx * strength, dy * strength, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def build(out_dir, size=512):
    os.makedirs(out_dir, exist_ok=True)
    rng = np.random.default_rng(4)
    big = fbm(size, 11, octaves=4, base=0.006)
    mid = fbm(size, 23, octaves=6, base=0.03)
    fine = fbm(size, 37, octaves=5, base=0.12)
    speck = rng.random((size, size)).astype(np.float32)

    base = np.array([0.072, 0.098, 0.104], np.float32)
    pale = np.array([0.205, 0.240, 0.232], np.float32)
    dark = np.array([0.012, 0.020, 0.024], np.float32)

    tone = (big * 0.5 + mid * 0.35 + fine * 0.15)[..., None]
    col = base * (0.55 + 0.95 * tone)
    # Darker along the back, mottled pale blotches on the flanks.
    blotch = np.clip((mid - 0.58) * 3.0, 0, 1)[..., None]
    col = col * (1.0 - blotch * 0.55) + dark * blotch * 0.55
    fleck = (speck > 0.988).astype(np.float32)[..., None]
    col = col * (1.0 - fleck * 0.7) + pale * fleck * 0.7
    to_rgb(col).save(os.path.join(out_dir, "fish_albedo.png"))

    height = (fine * 0.5 + mid * 0.3 + big * 0.2)
    to_rgb(normal_from_height(height, 22.0)).resize(
        (size // 2, size // 2), Image.LANCZOS).save(
        os.path.join(out_dir, "fish_normal.png"))
    print("wrote fish_albedo, fish_normal")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="abyssal_frontier/assets/textures3d")
    a = ap.parse_args()
    build(a.out)


if __name__ == "__main__":
    main()
