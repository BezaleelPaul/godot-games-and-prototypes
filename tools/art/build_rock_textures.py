#!/usr/bin/env python3
"""Generate the PBR map set for the 3D trench.

    python3 tools/art/build_rock_textures.py --out abyssal_frontier/assets/textures3d

Everything is built from periodic (FFT-filtered) noise, so every map tiles
seamlessly under triplanar projection.

Outputs
    rock_albedo.png     1024  base colour, cracks, mineral patches
    rock_normal.png     1024  tangent-space normal from the same height field
    rock_ao.png         1024  cavity darkening (crevices), multiplied at runtime
    rock_rough.png       512  roughness variation
    sediment_albedo.png 1024  silt for up-facing surfaces
    sediment_normal.png 1024
    silt.png             512  soft decal atlas

No source imagery: the whole set is procedural, so it is safe to ship and can be
regenerated at any resolution.
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageFilter


# ---------------------------------------------------------------- noise


def spectral_noise(size: int, cutoff: float, seed: int) -> np.ndarray:
    """Periodic smooth noise: white noise low-passed in frequency space."""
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


def lowpass(h: np.ndarray, cutoff: float) -> np.ndarray:
    """Periodic blur via FFT, used for cavity AO."""
    spec = np.fft.fft2(h)
    size = h.shape[0]
    fy = np.fft.fftfreq(size)[:, None]
    fx = np.fft.fftfreq(size)[None, :]
    filt = np.exp(-(fx * fx + fy * fy) / (2.0 * cutoff * cutoff))
    out = np.real(np.fft.ifft2(spec * filt)).astype(np.float32)
    lo, hi = float(out.min()), float(out.max())
    return (out - lo) / max(1e-6, hi - lo)


# ---------------------------------------------------------------- maps


def normal_map(height: np.ndarray, strength: float) -> np.ndarray:
    """Tangent-space normal from a height field, wrapped for tiling."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5
    # Flip Y: images run top-down, normal maps expect +Y up.
    n = np.stack([-dx * strength, dy * strength, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def ao_map(height: np.ndarray, strength=0.62) -> np.ndarray:
    """Cavity AO: deeper where the height sits below its local average."""
    broad = lowpass(height, 0.014)
    mid = lowpass(height, 0.05)
    cavity = np.clip((broad - height) * 5.0, 0.0, 1.0) * 0.75
    cavity += np.clip((mid - height) * 3.0, 0.0, 1.0) * 0.25
    ao = 1.0 - np.clip(cavity, 0.0, 1.0) * strength
    return ao


def to_rgb(arr: np.ndarray) -> Image.Image:
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, axis=2)
    return Image.fromarray((np.clip(arr, 0.0, 1.0) * 255.0).astype(np.uint8))


# ---------------------------------------------------------------- build


def build(out_dir: str, size: int = 1024) -> None:
    os.makedirs(out_dir, exist_ok=True)
    rng = np.random.default_rng(7)

    # Shared fields: albedo, height and AO all come from these, so the cracks
    # in the colour line up with the dents in the normal map.
    macro = fbm(size, 11, octaves=5, base=0.0035)
    strata = fbm(size, 17, octaves=4, base=0.008)
    mid = fbm(size, 23, octaves=6, base=0.018)
    fine = fbm(size, 41, octaves=5, base=0.085)
    veins = ridged(size, 57, octaves=4)
    grain = rng.random((size, size)).astype(np.float32)

    # --- height ----------------------------------------------------------
    height = (macro * 0.34 + strata * 0.22 + mid * 0.24 + fine * 0.14
              + veins * 0.06)
    height = (height - height.min()) / max(1e-6, height.max() - height.min())

    # --- albedo ----------------------------------------------------------
    base = np.array([0.150, 0.180, 0.190], np.float32)
    warm = np.array([0.300, 0.238, 0.168], np.float32)
    dark = np.array([0.038, 0.050, 0.055], np.float32)
    pale = np.array([0.360, 0.380, 0.370], np.float32)

    tone = (macro * 0.50 + strata * 0.28 + mid * 0.16 + fine * 0.06)[..., None]
    col = base * (0.52 + 0.62 * tone)

    # Iron-ochre blooms in the strata.
    patch = np.clip((strata - 0.54) * 3.4, 0.0, 1.0)[..., None]
    col = col * (1.0 - patch * 0.52) + warm * patch * 0.52

    # Fracture seams: the ridged field's peaks become dark, slightly warm cuts.
    crack = np.clip((veins - 0.74) * 5.0, 0.0, 1.0)[..., None]
    col = col * (1.0 - crack * 0.86) + dark * crack * 0.86

    # Rare pale mineral flecks and fine grain.
    fleck = (grain > 0.9935).astype(np.float32)[..., None]
    col = col * (1.0 - fleck * 0.55) + pale * fleck * 0.55
    col *= 0.90 + 0.20 * grain[..., None]

    # Slight dehydration on exposed highs.
    high = np.clip((height - 0.72) * 2.2, 0.0, 1.0)[..., None]
    col *= 1.0 - 0.10 * high

    to_rgb(col).save(os.path.join(out_dir, "rock_albedo.png"))

    # --- normal / AO / roughness -----------------------------------------
    Image.fromarray((normal_map(height, 42.0) * 255).astype(np.uint8)).resize(
        (size // 2, size // 2), Image.LANCZOS).save(
        os.path.join(out_dir, "rock_normal.png"))
    ao_small = (ao_map(height) * 255).astype(np.uint8)
    Image.fromarray(ao_small).resize((size // 2, size // 2), Image.LANCZOS).save(
        os.path.join(out_dir, "rock_ao.png"))

    rough = np.clip(0.90 + mid * 0.07 - fleck[..., 0] * 0.30
                    - crack[..., 0] * 0.10, 0.0, 1.0)
    to_rgb(rough).resize((size // 2, size // 2), Image.LANCZOS).save(
        os.path.join(out_dir, "rock_rough.png"))

    # --- sediment --------------------------------------------------------
    s_macro = fbm(size, 71, octaves=4, base=0.0028)
    s_mid = fbm(size, 83, octaves=6, base=0.026)
    s_fine = fbm(size, 97, octaves=5, base=0.11)
    ripple = 0.5 + 0.5 * np.sin((s_mid * 22.0 + s_macro * 7.0) * np.pi * 2.0)

    s_height = (s_macro * 0.4 + s_mid * 0.38 + s_fine * 0.12 + ripple * 0.10)
    s_height = (s_height - s_height.min()) / max(1e-6, s_height.max()
                                                 - s_height.min())

    s_col = np.array([0.245, 0.232, 0.196], np.float32)
    sed = s_col * (0.58 + 0.60 * (s_macro * 0.4 + s_mid * 0.4
                                  + s_fine * 0.2)[..., None])
    sed *= 0.94 + 0.09 * ripple[..., None]
    to_rgb(sed).save(os.path.join(out_dir, "sediment_albedo.png"))
    Image.fromarray((normal_map(s_height, 18.0) * 255).astype(np.uint8)).resize(
        (size // 2, size // 2), Image.LANCZOS).save(
        os.path.join(out_dir, "sediment_normal.png"))

    # --- silt decal ------------------------------------------------------
    clump = fbm(size, 113, octaves=5, base=0.009)
    alpha = np.clip((clump - 0.44) * 2.2, 0.0, 1.0)
    a_img = Image.fromarray((alpha * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(1.2))
    rgba = np.zeros((size, size, 4), np.uint8)
    rgba[..., 0] = 34
    rgba[..., 1] = 38
    rgba[..., 2] = 33
    rgba[..., 3] = np.asarray(a_img)
    Image.fromarray(rgba).resize((512, 512), Image.LANCZOS).save(
        os.path.join(out_dir, "silt.png"))

    print("wrote rock_albedo, rock_normal, rock_ao, rock_rough,",
          "sediment_albedo, sediment_normal, silt")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="abyssal_frontier/assets/textures3d")
    ap.add_argument("--size", type=int, default=1024)
    a = ap.parse_args()
    build(a.out, a.size)


if __name__ == "__main__":
    main()
