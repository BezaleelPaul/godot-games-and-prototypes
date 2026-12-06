# 3D slice (branch `3d`)

A playable proof of the 3D direction: one trench sector, third-person NEREID,
analytic tunnel collision. The 2D game on `main` is untouched.

## Run

```sh
godot --path abyssal_frontier res://scenes3d/Dive3D.tscn
```

Controls: WASD thrust (camera-relative), mouse aim/turn, LMB torpedo,
Shift boost, F lights, Esc release mouse, R restart.

## What is in it

| Piece | File | Notes |
| --- | --- | --- |
| Trench field | `scripts3d/trench_field.gd` | Union of tapered capsule corridors; branches and a shard chamber |
| Rock shell | `scripts3d/trench_view.gd` | Faceted, displaced tubes, rims stitched at every node, caps on dead ends |
| Sub | `scripts3d/sub3d.gd` | Camera-relative thrust, hull clamping, headlamp, torpedoes |
| Slice | `scripts3d/dive3d.gd` | Environment, lighting, chase camera, shard/gate loop, HUD |
| Model | `assets/models/nereid.glb` | Exported by `tools/art/build_nereid.py` (~8.2k tris) |

Collision is a distance query against the corridor field, not mesh physics. The
hull is pushed back to the nearest valid point and the outward velocity is
removed, so sliding is automatic and the sub cannot wedge.

## Rebuild the model

```sh
blender -b --factory-startup --python tools/art/build_nereid.py -- \
  --out abyssal_frontier/assets/models/nereid.glb
```

Blender axes: bow +Y. glTF maps +Y to -Z, so the boat faces Godot forward.

## Not yet

- Enemies and damage (the current creature sets are 2D sprite sheets).
- Sector generation beyond the single test trench.
- Menu entry and save/progression wiring.
- Full HUD port (the slice has hull/O2/power, objective, depth, crosshair).
- Performance pass on the Intel/Compatibility target.
