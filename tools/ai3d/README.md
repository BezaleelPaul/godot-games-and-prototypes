# Free 3D generation (no paid API)

The models below are open source and free to run. The catch is hardware: they
need an **NVIDIA GPU with CUDA**. This laptop has an Intel HD 620 and 7.6 GB RAM,
so it cannot run them locally — but you can run the same repos on a free cloud
GPU, which is what the notebook in this folder is for.

## Options

| Repo | Task | VRAM | Notes |
| --- | --- | --- | --- |
| [Stability-AI/stable-fast-3d](https://github.com/Stability-AI/stable-fast-3d) | image → textured mesh | ~7 GB | Fast, good textures, works on a free Colab T4 |
| [VAST-AI-Research/TripoSR](https://github.com/VAST-AI-Research/TripoSR) | image → mesh | ~6 GB | Very fast, untextured by default |
| [Tencent/Hunyuan3D-2](https://github.com/Tencent/Hunyuan3D-2) | image/text → textured mesh | 12–24 GB | Best quality, heaviest |
| [microsoft/TRELLIS](https://github.com/microsoft/TRELLIS) | image → textured mesh | ~16 GB | Strong geometry and PBR |
| [TencentARC/InstantMesh](https://github.com/TencentARC/InstantMesh) | image → mesh | ~8 GB | Multi-view reconstruction |
| [openai/shap-e](https://github.com/openai/shap-e) | text → mesh | ~6 GB | Lighter quality; easy to try |

Licences differ per repo and per weight set (MIT, Apache, or a community
licence). Check before shipping an asset commercially.

## Free routes, in order of reliability

### 1. Free Colab / Kaggle GPU (recommended)

Open `StableFast3D_Colab.ipynb`, set the runtime to **T4 GPU**, run it. It
clones the repo, installs it, takes an uploaded image, generates, and hands back
a zip with the GLB.

Colab's free T4 has ~16 GB and sessions are time-limited; Kaggle gives ~30 h a
week on a P100/T4 and is steadier for batch work.

### 2. Public Hugging Face Spaces

`hf_generate.py` calls a public Space with `gradio_client` (no GPU, no account):

```sh
pip install gradio_client
python3 tools/ai3d/hf_generate.py --image concept.png --provider hunyuan
```

Be aware: anonymous ZeroGPU quota is short. Hunyuan3D needs more GPU time than
anonymous users get (it asks for HF PRO), and public Spaces break or queue
often. Treat this as a convenience, not a pipeline.

### 3. Your own NVIDIA machine

Clone the repo, install `requirements.txt`, run it. This is the actual "fully
local" option and the only one that works offline.

## After generation

AI meshes usually arrive at the wrong scale, with loose pieces and too many
triangles. Run the importer:

```sh
blender -b --factory-startup --python tools/ai3d/import_model.py -- \
  --input /tmp/ai3d/model.glb \
  --out abyssal_frontier/assets/models/asset.glb \
  --size 3.0 --faces 6000 --origin bottom
```

It joins the pieces, scales the largest dimension to `--size` metres, decimates
to a triangle budget, fixes normals, drops the origin to the floor and exports a
GLB facing the same way as the existing models.

## What this project already has

The procedural Blender pipeline (`tools/art/`) remains the default: it is free,
offline, deterministic and game-ready, and it produced the NEREID, the angler
and the rock textures. Use AI generation for hero assets where procedural
geometry is weakest — a leviathan, a wreck, coral formations — and keep the
procedural path as the fallback.
