#!/usr/bin/env python3
"""Generate a 3D asset from a single concept image using a free public Space.

    python3 tools/ai3d/hf_generate.py --image concept.png --out /tmp/ai3d

No GPU, account or API key required: the model runs on Hugging Face's hardware.
Public Spaces are shared and rate-limited, so a job can queue for a while.

Providers:
    hunyuan     tencent/Hunyuan3D-2.1   (shape + texture, best quality)
    stablefast  stabilityai/stable-fast-3d (fast, lighter)

The output is a GLB/OBJ (sometimes zipped). Run the result through
tools/ai3d/import_model.py before it goes into the game.
"""
import argparse
import os
import shutil
import sys
import zipfile

from gradio_client import Client, handle_file

SPACES = {
    "hunyuan": "tencent/Hunyuan3D-2.1",
    "stablefast": "stabilityai/stable-fast-3d",
}


def save_outputs(items, out_dir):
    saved = []
    for item in items:
        if not isinstance(item, str) or not os.path.exists(item):
            continue
        ext = os.path.splitext(item)[1].lower()
        if ext == ".zip":
            with zipfile.ZipFile(item) as z:
                for name in z.namelist():
                    if name.lower().endswith((".glb", ".obj", ".fbx")):
                        z.extract(name, out_dir)
                        saved.append(os.path.join(out_dir, name))
            continue
        if ext in (".glb", ".obj", ".fbx"):
            dst = os.path.join(out_dir, os.path.basename(item))
            shutil.copy(item, dst)
            saved.append(dst)
    return saved


def generate_hunyuan(image, out_dir):
    client = Client(SPACES["hunyuan"], verbose=False)
    print("hunyuan: generating (this can take several minutes)…")
    result = client.predict(
        handle_file(image), None, None, None, None,
        30, 5.0, 1234, 256, True, 8000, False,
        api_name="/generation_all")
    return save_outputs(result, out_dir)


def generate_stablefast(image, out_dir, vertices=12000):
    client = Client(SPACES["stablefast"], verbose=False)
    print("stable-fast-3d: generating…")
    result = client.predict(
        handle_file(image), 0.85, "Triangle", vertices, 1024,
        api_name="/run_button")
    return save_outputs(result, out_dir)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--image", required=True, help="single-view concept image")
    ap.add_argument("--out", default="/tmp/ai3d")
    ap.add_argument("--provider", default="hunyuan", choices=sorted(SPACES))
    ap.add_argument("--vertices", type=int, default=12000,
                    help="stablefast remesh target")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    try:
        if a.provider == "hunyuan":
            saved = generate_hunyuan(a.image, a.out)
        else:
            saved = generate_stablefast(a.image, a.out, a.vertices)
    except Exception as exc:  # noqa: BLE001 - report and exit cleanly
        print("generation failed:", type(exc).__name__, exc)
        print("Public Spaces are shared; retry later or use the Colab notebook.")
        return 1
    if not saved:
        print("no mesh returned (Space may be rate-limited)")
        return 1
    for path in saved:
        print("wrote", path, os.path.getsize(path), "bytes")
    print("next: blender -b --factory-startup --python tools/ai3d/import_model.py"
          " -- --input %s --out abyssal_frontier/assets/models/asset.glb" % saved[0])
    return 0


if __name__ == "__main__":
    sys.exit(main())
