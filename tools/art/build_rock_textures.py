#!/usr/bin/env python3
"""Generate tileable rock and sediment textures for the 3D trench.

    python3 tools/art/build_rock_textures.py --out abyssal_frontier/assets/textures3d

Everything is generated with periodic (FFT-filtered) noise, so the maps tile
seamlessly under triplanar projection. Outputs albedo + roughness for rock,
and albedo for sediment.
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageFilter


def spectral_noise(size: int, cutoff: float, seed: int) -> np.ndarray:
    """Periodic smooth noise via a low-pass in frequency space."""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((size, size)).astype(np.float32)
    spec = np.fft.fft2(white)
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    filt = np.exp(-(fx * fx + fy * fy) / (2.0 * cutoff * cutoff))
    out = np.real(np.fft.ifft2(spec * filt)).astype(np.float32)
    out -= out.min()
    peak = out.max()
    return out / peak if peak > 1e-6 else out


def fbm(size: int, seed: int, octaves=6, base=0.006) -> np.ndarray:
    acc = np.zeros((size, size), np.float32)
    amp = 1.0
    total = 0.0
    for o in range(octaves):
        acc += spectral_noise(size, base * (2 ** o), seed + o * 71) * amp
        total += amp
        amp *= 0.55
    acc /= total
    acc -= acc.min()
    peak = acc.max()
    return acc / peak if peak > 1e-6 else acc


def ridged(size: int, seed: int, octaves=4) -> np.ndarray:
    acc = np.zeros((size, size), np.float32)
    amp = 1.0
    total = 0.0
    for o in range(octaves):
        n = spectral_noise(size, 0.01 * (2 ** o), seed + o * 37)
        acc += (1.0 - np.abs(n * 2.0 - 1.0)) * amp
        total += amp
        amp *= 0.5
    acc /= total
    acc -= acc.min()
    peak = acc.max()
    return acc / peak if peak > 1e-6 else acc


def to_img(rgb: np.ndarray) -> Image.Image:
    return Image.fromarray((np.clip(rgb, 0.0, 1.0) * 255.0).astype(np.uint8))


def build(out_dir: str) -> None:
    os.makedirs(out_dir, exist_ok=True)
    S = 1024
    rng = np.random.default_rng(7)

    # --- rock albedo -----------------------------------------------------
    big = fbm(S, 11, octaves=5, base=0.004)
    mid = fbm(S, 23, octaves=6, base=0.02)
    fine = fbm(S, 41, octaves=5, base=0.09)
    veins = ridged(S, 57, octaves=4)
    grain = rng.random((S, S)).astype(np.float32)

    base = np.array([0.255, 0.300, 0.310], np.float32)
    warm = np.array([0.330, 0.315, 0.285], np.float32)
    dark = np.array([0.120, 0.150, 0.160], np.float32)

    tone = (big * 0.55 + mid * 0.30 + fine * 0.15)[..., None]
    col = base * (0.55 + 0.75 * tone)
    # Warm mineral patches.
    patch = np.clip((mid - 0.58) * 3.2, 0.0, 1.0)[..., None]
    col = col * (1.0 - patch * 0.55) + warm * patch * 0.55
    # Cracks: thin dark seams where the ridged field peaks.
    crack = np.clip((veins - 0.80) * 6.0, 0.0, 1.0)[..., None]
    col = col * (1.0 - crack * 0.75) + dark * crack * 0.75
    # Mineral speckles.
    fleck = (grain > 0.995).astype(np.float32)[..., None]
    col = col + fleck * np.array([0.22, 0.24, 0.24], np.float32)
    # Fine grain.
    col *= (0.90 + 0.20 * grain[..., None])

    to_img(col).save(os.path.join(out_dir, "rock_albedo.png"))

    # --- rock roughness --------------------------------------------------
    rough = np.clip(0.86 + mid * 0.10 - fleck[..., 0] * 0.35, 0.0, 1.0)
    to_img(np.repeat(rough[..., None], 3, axis=2)).resize(
        (512, 512), Image.LANCZOS).save(os.path.join(out_dir, "rock_rough.png"))

    # --- sediment albedo --------------------------------------------------
    s_big = fbm(S, 71, octaves=4, base=0.003)
    s_mid = fbm(S, 83, octaves=6, base=0.03)
    s_fine = fbm(S, 97, octaves=5, base=0.12)
    ripple = 0.5 + 0.5 * np.sin((s_mid * 26.0 + s_big * 8.0) * np.pi * 2.0)
    s_grain = rng.random((S, S)).astype(np.float32)
    s_col = np.array([0.300, 0.285, 0.240], np.float32)
    sed = s_col * (0.62 + 0.55 * (s_big * 0.4 + s_mid * 0.4 + s_fine * 0.2)[..., None])
    sed *= (0.92 + 0.10 * ripple[..., None])
    sed *= (0.92 + 0.16 * s_grain[..., None])
    to_img(sed).save(os.path.join(out_dir, "sediment_albedo.png"))

    # --- silt decal atlas (soft clumps for the floor) ---------------------
    clump = fbm(S, 113, octaves=5, base=0.01)
    alpha = np.clip((clump - 0.45) * 2.2, 0.0, 1.0)
    a_img = Image.fromarray((alpha * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(1.2))
    rgba = np.zeros((S, S, 4), np.uint8)
    rgba[..., 0] = 40
    rgba[..., 1] = 44
    rgba[..., 2] = 38
    rgba[..., 3] = np.asarray(a_img)
    Image.fromarray(rgba).resize((512, 512), Image.LANCZOS).save(
        os.path.join(out_dir, "silt.png"))

    print("wrote rock_albedo.png, rock_rough.png, sediment_albedo.png, silt.png")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="abyssal_frontier/assets/textures3d")
    a = ap.parse_args()
    build(a.out)


if __name__ == "__main__":
    main()
