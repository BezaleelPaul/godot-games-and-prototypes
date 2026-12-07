#!/usr/bin/env python3
"""Painted-metal PBR set for the NEREID hull.

    python3 tools/art/build_hull_textures.py

Periodic and procedural, so it tiles under the triplanar hull shader and can be
regenerated at any size. Reads as a working research submersible: off-white
paint, panel seams, chipped paint over bare metal, rust weeping from the seams
and grime in the corners.

Outputs (assets/textures3d)
    hull_albedo.png  1024
    hull_normal.png   512
    hull_rough.png    512
    hull_metal.png    512
    hull_ao.png       512
"""
import argparse
import math
import os

import numpy as np
from PIL import Image

from build_rock_textures import fbm, spectral_noise


def to_rgb(arr):
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, axis=2)
    return Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0).astype(np.uint8))


def to_gray(arr, size):
    return Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0).astype(np.uint8)).resize(
        (size, size), Image.LANCZOS)


def grid_distance(size, cells):
    """Distance in pixels to the nearest cell edge, wrapping."""
    idx = np.arange(size, dtype=np.float32)
    spacing = size / float(cells)
    f = np.mod(idx, spacing)
    return np.minimum(f, spacing - f)


def vertical_streaks(size, seed, spread=48):
    """Periodic noise averaged along Y, so features stretch downward."""
    base = spectral_noise(size, 0.02, seed)
    acc = np.zeros_like(base)
    steps = 0
    for k in range(0, spread, 4):
        acc += np.roll(base, k, axis=0)
        steps += 1
    acc /= steps
    acc -= acc.min()
    return acc / max(1e-6, acc.max())


def normal_from_height(height, strength):
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5
    n = np.stack([-dx * strength, dy * strength, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def crack_overlay(path, size=1024, seed=5):
    """Shattered-viewport overlay: radial cracks from an impact point."""
    import random
    from PIL import ImageDraw

    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(seed)
    cx, cy = size * 0.52, size * 0.44
    tau = 6.283185

    def crack(x, y, ang, length, width, depth):
        for step in range(length):
            nx = x + math.cos(ang) * 9.0
            ny = y + math.sin(ang) * 9.0
            d.line([x, y, nx, ny], fill=(215, 236, 250, 172), width=width)
            x, y = nx, ny
            ang += rng.uniform(-0.22, 0.22)
            if depth > 0 and rng.random() < 0.14:
                crack(x, y, ang + rng.choice((-1, 1)) * rng.uniform(0.5, 1.1),
                      int(length * 0.5), max(1, width - 1), depth - 1)

    d.ellipse([cx - 26, cy - 26, cx + 26, cy + 26],
              outline=(225, 240, 252, 150), width=3)
    for i in range(10):
        crack(cx, cy, tau * i / 16.0 + rng.uniform(-0.12, 0.12),
              rng.randint(14, 26), 2, 2)
    for r in (58, 96):
        d.arc([cx - r, cy - r, cx + r, cy + r], rng.randint(0, 90),
              rng.randint(180, 340), fill=(210, 228, 246, 45), width=1)
    img.save(path)


def build(out_dir, size=1024):
    os.makedirs(out_dir, exist_ok=True)
    detail = size // 2

    macro = fbm(size, 21, octaves=4, base=0.004)
    mottle = fbm(size, 33, octaves=6, base=0.02)
    fine = fbm(size, 45, octaves=5, base=0.10)
    orange = fbm(size, 59, octaves=4, base=0.20)
    rust_field = vertical_streaks(size, 71)
    grain = np.random.default_rng(9).random((size, size)).astype(np.float32)

    # --- panel seams ------------------------------------------------------
    du = grid_distance(size, 6)
    dv = grid_distance(size, 4)
    seam_u = np.clip(1.0 - du / 2.6, 0.0, 1.0)[None, :]
    seam_v = np.clip(1.0 - dv / 2.6, 0.0, 1.0)[:, None]
    seam = np.maximum(seam_u, seam_v)
    # A brighter lip on one side of each seam reads as a stamped plate edge.
    lip_u = np.clip(1.0 - (du - 3.2) / 2.0, 0.0, 1.0)[None, :]
    lip_v = np.clip(1.0 - (dv - 3.2) / 2.0, 0.0, 1.0)[:, None]
    lip = np.maximum(lip_u, lip_v) * (1.0 - seam)

    # --- paint, chips, rust ----------------------------------------------
    paint = np.array([0.520, 0.548, 0.520], np.float32)
    paint_dark = np.array([0.300, 0.335, 0.330], np.float32)
    bare = np.array([0.140, 0.150, 0.155], np.float32)
    rust = np.array([0.360, 0.170, 0.080], np.float32)
    scum = np.array([0.190, 0.215, 0.190], np.float32)

    tone = (macro * 0.6 + mottle * 0.4)[..., None]
    albedo = paint * (0.62 + 0.62 * tone)
    albedo = albedo * (1.0 - 0.42 * mottle[..., None]) + paint_dark * 0.42

    # Chipped paint: tight clusters of high-frequency noise.
    chip_mask = np.clip((fine - 0.60) * 6.0, 0.0, 1.0)
    chip_mask *= np.clip((mottle - 0.35) * 3.0, 0.0, 1.0)
    albedo = albedo * (1.0 - chip_mask[..., None]) + bare * chip_mask[..., None]

    # Rust weeps from the seams and from chips, stretching vertically.
    rust_mask = np.clip((rust_field - 0.48) * 3.6, 0.0, 1.0)
    rust_mask *= np.clip(seam * 1.4 + chip_mask * 0.8, 0.0, 1.0)
    albedo = albedo * (1.0 - rust_mask[..., None] * 0.85) \
        + rust * rust_mask[..., None] * 0.85

    # Grime settles in the low, shaded areas; seams stay dark.
    grime = np.clip((mottle - 0.5) * 2.4, 0.0, 1.0)[..., None]
    albedo = albedo * (1.0 - grime * 0.28) + scum * grime * 0.28
    albedo *= (1.0 - seam[..., None] * 0.55) + lip[..., None] * 0.06
    albedo *= 0.94 + 0.12 * grain[..., None]

    to_rgb(albedo).save(os.path.join(out_dir, "hull_albedo.png"))

    # --- height / normal --------------------------------------------------
    height = (0.55 * (1.0 - seam) + 0.12 * (1.0 - chip_mask)
              + 0.10 * orange + 0.08 * (1.0 - rust_mask) + 0.10 * fine)
    height = (height - height.min()) / max(1e-6, height.max() - height.min())
    to_gray(normal_from_height(height, 12.0), detail).save(
        os.path.join(out_dir, "hull_normal.png"))

    # --- roughness / metal / ao ------------------------------------------
    rough = 0.44 + 0.22 * grime[..., 0] + 0.20 * rust_mask + 0.26 * chip_mask
    rough = np.clip(rough + 0.06 * orange, 0.0, 1.0)
    to_gray(rough, detail).save(os.path.join(out_dir, "hull_rough.png"))

    metal = np.clip(chip_mask * 1.0 + rust_mask * 0.15, 0.0, 1.0)
    to_gray(metal, detail).save(os.path.join(out_dir, "hull_metal.png"))

    ao = 1.0 - 0.55 * seam - 0.30 * grime[..., 0] - 0.18 * chip_mask
    to_gray(np.clip(ao, 0.0, 1.0), detail).save(
        os.path.join(out_dir, "hull_ao.png"))

    crack_overlay(os.path.join(out_dir, "crack_overlay.png"), 1024)
    print("wrote hull_albedo, hull_normal, hull_rough, hull_metal, hull_ao,",
          "crack_overlay")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="abyssal_frontier/assets/textures3d")
    ap.add_argument("--size", type=int, default=1024)
    a = ap.parse_args()
    build(a.out, a.size)


if __name__ == "__main__":
    main()
