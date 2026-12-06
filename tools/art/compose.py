#!/usr/bin/env python3
"""Post-process Blender renders into finished Abyssal Frontier key art.

The raw EEVEE frames are deliberately flat: this pass supplies the look —

    bloom -> god rays -> depth fog -> grade -> vignette
          -> chromatic bleed -> grain -> scanlines

and for character portraits a full archive-scan treatment (duotone, tape
banding, tracking marks). Everything is deterministic for a given seed.

    python3 tools/art/compose.py --src /tmp/opencode/cut --dst /tmp/opencode/cut_out
    python3 tools/art/compose.py --single shot.png --recipe trench --out out.png
"""
import argparse
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

LUMA = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)


# ---------------------------------------------------------------- basics

def load(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0


def save(arr, path):
    arr = np.clip(arr, 0.0, 1.0)
    Image.fromarray((arr * 255.0 + 0.5).astype(np.uint8)).save(path)


def blur(arr, radius):
    if radius <= 0:
        return arr
    im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    im = im.filter(ImageFilter.GaussianBlur(radius))
    return np.asarray(im, dtype=np.float32) / 255.0


def screen(a, b):
    return 1.0 - (1.0 - a) * (1.0 - b)


def luma(a):
    return (a @ LUMA)[..., None]


def resize(arr, w, h):
    im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    im = im.resize((w, h), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


# ---------------------------------------------------------------- effects

def add_bloom(a, threshold=0.60, radius=26, strength=0.55, tint=(0.75, 0.92, 1.0)):
    l = luma(a)
    mask = np.clip((l - threshold) / max(1e-3, 1.0 - threshold), 0, 1)
    bright = a * mask
    b = blur(bright, radius)
    b *= np.array(tint, dtype=np.float32)
    return screen(a, b * strength), b


def add_god_rays(a, origin=(0.5, 0.03), strength=0.45, tint=(0.62, 0.86, 1.0),
                 steps=26, spread=0.40, radius=18):
    h, w, _ = a.shape
    l = luma(a)[..., 0]
    mask = np.clip((l - 0.52) / 0.48, 0, 1)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = origin[0] * w, origin[1] * h
    dx, dy = xx - cx, yy - cy
    acc = np.zeros_like(mask)
    for i in range(steps):
        s = 1.0 + spread * (i / steps)
        xs = np.clip(cx + dx * s, 0, w - 1).astype(np.int32)
        ys = np.clip(cy + dy * s, 0, h - 1).astype(np.int32)
        acc += mask[ys, xs]
    acc /= steps
    acc = blur(acc[..., None].repeat(3, axis=2), radius) * np.array(tint)
    return screen(a, acc * strength)


def add_fog(a, color=(0.02, 0.09, 0.11), strength=0.30, from_top=True):
    """Darken toward the far edge of the frame to fake water depth."""
    h, w, _ = a.shape
    t = np.linspace(0, 1, h, dtype=np.float32)[:, None, None]
    if not from_top:
        t = t[::-1]
    t = np.clip((t - 0.45) / 0.55, 0, 1) ** 1.4
    fog = np.array(color, dtype=np.float32)
    return a * (1 - t * strength) + fog * (t * strength)


def grade(a, contrast=1.12, pivot=0.46, sat=0.88,
          shadow=(0.0, 0.035, 0.05), high=(1.03, 1.0, 0.96),
          shadow_w=0.55, high_w=0.35, gain=1.0):
    a = (a - pivot) * contrast + pivot
    l = luma(a)
    a = l + (a - l) * sat
    s_w = np.clip(1.0 - l * 2.0, 0, 1) * shadow_w
    h_w = np.clip(l * 2.0 - 1.0, 0, 1) * high_w
    a = a + np.array(shadow, dtype=np.float32) * s_w
    a = a + np.array(high, dtype=np.float32) * h_w * 0.25
    return a * gain


def add_vignette(a, strength=0.42, power=2.2, cx=0.5, cy=0.5, aspect=None):
    h, w, _ = a.shape
    if aspect is None:
        aspect = w / float(h)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = (xx / (w - 1) - cx) * aspect / 1.777
    ny = (yy / (h - 1) - cy)
    r = np.sqrt(nx * nx + ny * ny)
    v = np.clip(1.0 - strength * (r ** power), 0, 1)[..., None]
    return a * v


def add_chroma(a, px=2.0, edge_only=True):
    if px < 0.5:
        return a
    h, w, _ = a.shape
    out = a.copy()
    k = int(round(px))
    out[..., 0] = np.roll(a[..., 0], k, axis=1)
    out[..., 2] = np.roll(a[..., 2], -k, axis=1)
    if edge_only:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        nx = (xx / (w - 1) - 0.5) * 2
        ny = (yy / (h - 1) - 0.5) * 2
        r = np.clip(np.sqrt(nx * nx + ny * ny), 0, 1)[..., None]
        out = a * (1 - r) + out * r
    return out


def add_grain(a, amount=0.014, seed=1, chroma=0.25):
    rng = np.random.default_rng(seed)
    h, w, _ = a.shape
    g = rng.normal(0.0, 1.0, (h, w, 1)).astype(np.float32)
    gc = rng.normal(0.0, 1.0, (h, w, 3)).astype(np.float32)
    n = g * (1 - chroma) + gc * chroma
    return a + n * amount


def add_scanlines(a, strength=0.035, period=3):
    h, w, _ = a.shape
    yy = np.arange(h, dtype=np.float32)
    row = 1.0 - strength * (0.5 + 0.5 * np.cos(2 * np.pi * yy / period))
    return a * row[:, None, None]


def add_snow(a, count=220, size=1.6, seed=3, color=(0.68, 0.86, 0.92),
             strength=0.30, blur_r=1.2):
    h, w, _ = a.shape
    rng = random.Random(seed)
    layer = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(layer)
    for _ in range(count):
        x = rng.uniform(0, w)
        y = rng.uniform(0, h)
        s = rng.uniform(0.4, 1.0) * size
        d.ellipse([x - s, y - s, x + s, y + s], fill=rng.randint(60, 160))
    m = np.asarray(layer.filter(ImageFilter.GaussianBlur(blur_r)),
                   dtype=np.float32)[..., None] / 255.0
    return a + m * np.array(color, dtype=np.float32) * strength


def soft_clip(a, knee=0.82):
    """Optional gentle highlight rolloff for the brightest speculars."""
    over = np.maximum(a - knee, 0.0)
    a = np.where(a > knee, knee + (1.0 - knee) * np.tanh(over / (1 - knee)), a)
    return a


# ---------------------------------------------------------------- recipes

RECIPES = {
    "trench": dict(
        bloom=dict(threshold=0.58, radius=30, strength=0.55, tint=(0.70, 0.90, 1.0)),
        rays=dict(origin=(0.52, 0.02), strength=0.55, spread=0.5),
        fog=dict(color=(0.02, 0.10, 0.12), strength=0.38),
        grade=dict(contrast=1.20, sat=0.82, shadow=(0.0, 0.05, 0.07),
                   high=(1.0, 0.92, 0.78), shadow_w=0.6),
        vignette=dict(strength=0.50), chroma=2.0, grain=0.013,
        scanlines=0.030, snow=None,
    ),
    "beacon": dict(
        bloom=dict(threshold=0.55, radius=24, strength=0.65, tint=(1.0, 0.55, 0.45)),
        rays=dict(origin=(0.50, 0.32), strength=0.22, spread=0.25,
                  tint=(1.0, 0.55, 0.45), radius=10),
        fog=dict(color=(0.03, 0.08, 0.09), strength=0.30),
        grade=dict(contrast=1.22, sat=0.90, shadow=(0.01, 0.04, 0.05),
                   high=(1.05, 0.95, 0.82), shadow_w=0.55),
        vignette=dict(strength=0.55), chroma=2.4, grain=0.015,
        scanlines=0.034, snow=dict(count=120, seed=21, strength=0.16),
    ),
    "shard": dict(
        bloom=dict(threshold=0.52, radius=22, strength=0.70, tint=(1.0, 0.72, 0.42)),
        rays=dict(origin=(0.50, 0.42), strength=0.30, spread=0.30,
                  tint=(1.0, 0.70, 0.40), radius=12),
        fog=dict(color=(0.02, 0.07, 0.08), strength=0.26),
        grade=dict(contrast=1.24, sat=0.92, shadow=(0.0, 0.04, 0.05),
                   high=(1.06, 0.96, 0.80), shadow_w=0.55),
        vignette=dict(strength=0.52), chroma=2.2, grain=0.016,
        scanlines=0.032, snow=dict(count=150, seed=31, strength=0.18),
    ),
    "ship": dict(
        bloom=dict(threshold=0.55, radius=26, strength=0.55, tint=(1.0, 0.72, 0.48)),
        rays=None,
        fog=dict(color=(0.02, 0.08, 0.10), strength=0.34),
        grade=dict(contrast=1.18, sat=0.85, shadow=(0.0, 0.045, 0.06),
                   high=(1.02, 0.90, 0.75), shadow_w=0.6),
        vignette=dict(strength=0.52), chroma=2.0, grain=0.014,
        scanlines=0.032, snow=dict(count=160, seed=41, strength=0.16),
    ),
    "eye": dict(
        bloom=dict(threshold=0.50, radius=34, strength=0.48, tint=(0.55, 0.92, 0.95)),
        rays=None,
        fog=dict(color=(0.01, 0.06, 0.08), strength=0.22),
        grade=dict(contrast=1.34, sat=0.92, shadow=(0.0, 0.045, 0.06),
                   high=(0.95, 1.0, 0.98), shadow_w=0.65, gain=0.82),
        vignette=dict(strength=0.60), chroma=2.6, grain=0.017,
        scanlines=0.036, snow=dict(count=90, seed=51, strength=0.12),
    ),
    "vote": dict(
        bloom=dict(threshold=0.62, radius=18, strength=0.42, tint=(1.0, 0.85, 0.65)),
        rays=None,
        fog=dict(color=(0.02, 0.05, 0.06), strength=0.24),
        grade=dict(contrast=1.20, sat=0.76, shadow=(0.0, 0.035, 0.05),
                   high=(1.0, 0.95, 0.86), shadow_w=0.55),
        vignette=dict(strength=0.55), chroma=2.0, grain=0.020,
        scanlines=0.050, snow=None,
    ),
    "warden": dict(
        bloom=dict(threshold=0.55, radius=30, strength=0.55, tint=(0.45, 0.92, 1.0)),
        rays=dict(origin=(0.50, 0.30), strength=0.28, spread=0.34,
                  tint=(0.40, 0.90, 1.0), radius=16),
        fog=dict(color=(0.01, 0.06, 0.08), strength=0.34),
        grade=dict(contrast=1.28, sat=0.80, shadow=(0.0, 0.04, 0.055),
                   high=(0.95, 1.0, 1.0), shadow_w=0.62),
        vignette=dict(strength=0.58), chroma=2.4, grain=0.016,
        scanlines=0.034, snow=dict(count=150, seed=71, strength=0.16),
    ),
    "dawn": dict(
        bloom=dict(threshold=0.50, radius=40, strength=0.75, tint=(0.85, 0.96, 1.0)),
        rays=dict(origin=(0.50, 0.28), strength=0.85, spread=0.55,
                  tint=(0.80, 0.94, 1.0), radius=26),
        fog=dict(color=(0.06, 0.14, 0.17), strength=0.18),
        grade=dict(contrast=1.10, sat=0.80, shadow=(0.0, 0.05, 0.07),
                   high=(1.0, 1.0, 1.0), shadow_w=0.5),
        vignette=dict(strength=0.48), chroma=2.0, grain=0.012,
        scanlines=0.028, snow=dict(count=180, seed=81, strength=0.20),
    ),
    "title": dict(
        bloom=dict(threshold=0.48, radius=40, strength=0.85, tint=(1.0, 0.55, 0.45)),
        rays=dict(origin=(0.52, 0.02), strength=0.50, spread=0.5,
                  tint=(0.62, 0.86, 1.0), radius=22),
        fog=dict(color=(0.02, 0.09, 0.11), strength=0.34),
        grade=dict(contrast=1.22, sat=0.88, shadow=(0.0, 0.045, 0.06),
                   high=(1.0, 0.90, 0.78), shadow_w=0.6),
        vignette=dict(strength=0.55), chroma=2.4, grain=0.010,
        scanlines=0.0, snow=None,
    ),
    "sever": dict(
        bloom=dict(threshold=0.55, radius=26, strength=0.62, tint=(1.0, 0.35, 0.28)),
        rays=dict(origin=(0.50, 0.32), strength=0.30, spread=0.30,
                  tint=(1.0, 0.30, 0.24), radius=12),
        fog=dict(color=(0.01, 0.035, 0.045), strength=0.34),
        grade=dict(contrast=1.24, sat=0.72, shadow=(0.0, 0.03, 0.045),
                   high=(1.02, 0.86, 0.80), shadow_w=0.62),
        vignette=dict(strength=0.60), chroma=2.2, grain=0.018,
        scanlines=0.036, snow=dict(count=140, seed=91, strength=0.14),
    ),
}


def apply_recipe(a, name, res=(1280, 720)):
    r = RECIPES[name]
    a = add_fog(a, **r["fog"])
    a, _ = add_bloom(a, **r["bloom"])
    if r.get("rays"):
        a = add_god_rays(a, **r["rays"])
    a = grade(a, **r["grade"])
    a = add_vignette(a, **r["vignette"])
    a = add_chroma(a, px=r.get("chroma", 2.0))
    if r.get("snow"):
        a = add_snow(a, **r["snow"])
    a = add_grain(a, amount=r.get("grain", 0.014),
                  seed=sum(ord(c) * (i + 1) for i, c in enumerate(name)) % 9973)
    a = add_scanlines(a, strength=r.get("scanlines", 0.03))
    a = soft_clip(a)
    if res:
        a = resize(a, *res)
    return a


# ---------------------------------------------------------------- portraits

def archive_scan(a, seed=7, duotone=((0.012, 0.030, 0.034), (0.62, 0.86, 0.84)),
                 contrast=1.25, tracking=0.5):
    """Degraded black-box recording: duotone, tape bands, scanlines, grain."""
    h, w, _ = a.shape
    l = luma(a)
    l = np.clip((l - 0.5) * contrast + 0.5, 0, 1)
    dark = np.array(duotone[0], dtype=np.float32)
    light = np.array(duotone[1], dtype=np.float32)
    out = dark + (light - dark) * l

    rng = np.random.default_rng(seed)
    # Horizontal tape bands of varying opacity.
    bands = rng.integers(0, h, size=max(3, h // 60))
    band_len = np.maximum(4, (h * rng.uniform(0.004, 0.03, size=bands.size)).astype(int))
    mult = np.ones((h, 1, 1), dtype=np.float32)
    for y, ln in zip(bands, band_len):
        mult[y:y + ln] *= rng.uniform(0.80, 1.10)
    out *= mult

    # One bright tracking streak.
    if tracking > 0:
        y = int(rng.uniform(0.1, 0.9) * h)
        ln = max(2, int(h * rng.uniform(0.004, 0.010)))
        out[y:y + ln] = out[y:y + ln] * 0.55 + 0.30 * tracking

    out = add_chroma(out, px=2.5, edge_only=False)
    out = add_scanlines(out, strength=0.10, period=3)
    out = add_vignette(out, strength=0.55)
    out = add_grain(out, amount=0.030, seed=seed, chroma=0.5)
    out = blur(out, 0.4)
    return np.clip(out, 0, 1)


def tape_glitch(a, seed=3, bands=6, max_shift=28):
    """Offset horizontal strips — a recording losing tracking."""
    rng = np.random.default_rng(seed)
    h = a.shape[0]
    out = a.copy()
    for _ in range(bands):
        y = int(rng.integers(0, max(1, h - 20)))
        ln = int(rng.integers(4, 26))
        sh = int(rng.integers(-max_shift, max_shift))
        out[y:y + ln] = np.roll(a[y:y + ln], sh, axis=1)
    return out


# ---------------------------------------------------------------- cli

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="/tmp/opencode/cut")
    ap.add_argument("--dst", default="/tmp/opencode/cut_out")
    ap.add_argument("--motif", default="all")
    ap.add_argument("--single")
    ap.add_argument("--recipe")
    ap.add_argument("--out")
    ap.add_argument("--width", type=int, default=1280)
    ap.add_argument("--height", type=int, default=720)
    args = ap.parse_args()

    if args.single:
        a = load(args.single)
        name = args.recipe or "trench"
        if name == "portrait":
            a = archive_scan(a)
        else:
            a = apply_recipe(a, name, (args.width, args.height))
        save(a, args.out or "/tmp/opencode/composed.png")
        print("wrote", args.out or "/tmp/opencode/composed.png")
        return

    os.makedirs(args.dst, exist_ok=True)
    names = list(RECIPES) if args.motif == "all" else [n.strip() for n in
                                                       args.motif.split(",")]
    for n in names:
        p = os.path.join(args.src, f"{n}.png")
        if not os.path.exists(p):
            print("skip missing", p)
            continue
        a = apply_recipe(load(p), n, (args.width, args.height))
        out = os.path.join(args.dst, f"{n}.png")
        save(a, out)
        print("wrote", out)


if __name__ == "__main__":
    main()
