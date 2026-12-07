# Blender setup for Abyssal Frontier

Everything below is installed on this machine already. `install.sh` reproduces it
on another Blender 5.x install.

## What is installed

**Core add-ons enabled**

| Add-on | Use |
| --- | --- |
| Rigify | humanoid/creature rigs from a metarig |
| Node Wrangler | fast shader and texture node work |
| Pose Library | save and reuse poses |
| UV Layout | export UV layouts for texturing |

**Extensions (Blender 5 no longer bundles the old ones)**

| Extension | Use |
| --- | --- |
| PolyQuilt Fork | retopology by drawing quads |
| Real Time Paths | motion paths, onion skin, animation helpers |
| Anim Curve Sorter | organise and clean animation curves |
| SMEAR | smear frames for stylised motion |
| VAT (Vertex Animation Toolkit) | bake an animation to a texture — cheap playback on weak GPUs |
| SimplyLoopy | edge-loop tools |
| Grid Layout | UV atlas layout |
| Mesh2Rig | transfer simulation/shape keys to a rig |

Note: LoopTools, F2, Bool Tool, Sapling and Cell Fracture are not part of
Blender 5 and are not on the official extension repo. The built-in Boolean
modifier covers most of Bool Tool; SimplyLoopy covers the common LoopTools use.

**Custom add-on — Abyssal Game Pipeline** (`tools/blender_addons/game_pipeline`)

Adds a **Game** tab in the 3D Viewport sidebar (press **N**):

| Button | What it does |
| --- | --- |
| Setup Game Scene | metric units, 30 fps, 1024², AgX, EEVEE, key + rim light |
| Export Game Asset | duplicates, joins, scales, decimates, fixes normals, origin to floor, exports GLB |
| Creature Swim Rig | builds a 4–12 bone spine along the body, skins it with axis weights, bakes a looping swim action |
| Export for Mixamo | clean FBX upload for mixamo.com auto-rigging |
| Import Mixamo FBX | imports the animated FBX and names the action |

## The animation workflow for a non-animator

**Creatures / fish / the Warden**
1. Model it. Keep it one mesh, facing +Y.
2. Select it → **Creature Swim Rig** (6 bones, 60 frames by default).
3. Press play. If the bend is too strong, lower *Swim amplitude*; to change the
   speed, change *Swim frames*.
4. Select the mesh → **Export Game Asset**. Because it is rigged, the exporter
   keeps the armature and the `Swim` action in the GLB.

**Humanoids**
1. Select the mesh → **Export for Mixamo**.
2. Upload the FBX at mixamo.com, auto-rig it, pick an animation, download FBX.
3. **Import Mixamo FBX**, then rename/trim the action if needed.

**Props** (sub, rocks, coral): no rig. Model → Export Game Asset.

## Recommended paid upgrades (not installed)

| Tool | Why |
| --- | --- |
| Auto-Rig Pro | much better auto-rigging and retargeting than Rigify for characters |
| Quad Remesher | clean quads from a dense or AI mesh |
| UVPackmaster | fast, tight UV packing |
| HardOps + BoxCutter | hard-surface modelling speed for the sub and hulls |

## Install on a new machine

```sh
bash tools/blender_addons/install.sh
```

It copies the custom add-on into the Blender 5 user add-ons folder, enables the
core add-ons, and installs the extensions from extensions.blender.org.
