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
| Rock shell | `scripts3d/trench_view.gd` | Wider-than-tall irregular passages with non-planar rings, outward-only displacement, stitched rims and capped dead ends |
| Sub | `scripts3d/sub3d.gd` | Camera-relative thrust, hull clamping, headlamp, torpedoes |
| Slice | `scripts3d/dive3d.gd` | Environment, lighting, chase camera, shard/gate loop, HUD |
| NEREID model | `assets/models/nereid.glb` | Exported by `tools/art/build_nereid.py` (~8.2k tris) |
| Angler model | `assets/models/angler3d.glb` | Jaw/tail/lure nodes for procedural animation; `tools/art/build_angler3d.py` |
| Creatures | `scripts3d/creature3d.gd` | Patrol, chase when lit, bite, two torpedo hits to kill |

Collision is a distance query against the corridor field, not mesh physics. The
hull is pushed back to the nearest valid point and the outward velocity is
removed, so sliding is automatic and the sub cannot wedge.

## Rebuild the model

```sh
blender -b --factory-startup --python tools/art/build_nereid.py -- \
  --out abyssal_frontier/assets/models/nereid.glb
```

Blender axes: bow +Y. glTF maps +Y to -Z, so the boat faces Godot forward.

## Combat

- The trench is a network: a main descent, two branches (one holding the
  shard chamber), chambers that widen the passage, and a loop corridor.
- Wall boulders, ceiling stalactites and floor rubble are placed on the actual
  shell surface, not floating in the corridor.
- Distance haze is applied in the rock shader so passages recede instead of
  ending in black.
- Four anglers patrol the trench, each anchored to a stretch of tunnel.
- They wander with a lure glow, chase the sub when it is within 30m and lit,
  and bite inside 3.6m for 9 hull.
- Two torpedo hits kill one; the kill count and contact count are on the HUD.
- Damage flashes the screen red; zero hull shows HULL BREACH and R restarts.

## Not yet

- Sector generation beyond the single test trench.
- Menu entry and save/progression wiring.
- Sector variety beyond the single test trench.
- Full HUD port (the slice has hull/O2/power, objective, depth, crosshair).
- Performance pass on the Intel/Compatibility target.
