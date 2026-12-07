# 3D slice (branch `3d`)

A playable proof of the 3D direction: one trench sector, third-person NEREID,
analytic tunnel collision. The 2D game on `main` is untouched.

## Run

From the main menu: **05 — 3D DIVE**, or directly:

```sh
godot --path abyssal_frontier res://scenes3d/Dive3D.tscn
```

Controls: WASD thrust (camera-relative), mouse aim/turn, LMB torpedo,
Shift boost, F lights, Esc release mouse, R restart.

## What is in it

| Piece | File | Notes |
| --- | --- | --- |
| Trench field | `scripts3d/trench_field.gd` | Union of tapered capsule corridors; loads authored maps, generates the rest |
| Maps | `assets/maps/sector_XX.json` | Hand-designed layouts; `tools/maps/build_maps.py` authors, validates and previews them |
| Rock shell | `scripts3d/trench_view.gd` | Wider-than-tall irregular passages with non-planar rings, outward-only displacement, stitched rims and capped dead ends |
| Sub | `scripts3d/sub3d.gd` | Camera-relative thrust, hull clamping, headlamp, torpedoes |
| Slice | `scripts3d/dive3d.gd` | Environment, lighting, chase camera, nine-sector run, HUD |
| Cave kit | `assets/models/cave/` | Authored rooms and props, placed by `scripts3d/cave_assembler.gd` |
| Textures | `assets/textures3d/` | Procedural PBR set: albedo, normal, cavity AO, roughness, sediment; `tools/art/build_rock_textures.py` |
| Rock shader | `shaders/rock_triplanar.gdshader` | Triplanar albedo + normal + AO + roughness, sediment on up-facing rock, distance haze |
| Grade | `shaders/post_grade.gdshader` | Screen grade under the HUD: contrast, split-tone, edge aberration, vignette, grain |
| NEREID model | `assets/models/nereid.glb` | Crew sphere, equipment body, sail, twin ducted thrusters, tanks, landing frame and manipulator arm; `tools/art/build_nereid.py` (~13.7k tris) |
| Hull material | `shaders/hull_triplanar.gdshader` + `assets/textures3d/hull_*.png` | Painted metal with panel seams, chipped paint, rust weeps and a Fresnel rim; `tools/art/build_hull_textures.py` |
| Angler model | `assets/models/angler3d.glb` | Jaw/tail/lure nodes for procedural animation; `tools/art/build_angler3d.py` |
| Creatures | `scripts3d/creature3d.gd` | Lofted 2.6 m angler skinned to a six-bone spine; baked Swim/Bite actions, jaw and lure bones; patrol, chase when lit, bite, two torpedo hits |
| Fish skin | `assets/textures3d/fish_albedo.png` + `fish_normal.png` | Mottled hide, object-space triplanar; `tools/art/build_fish_textures.py` |

Collision is a distance query against the corridor field, not mesh physics. The
hull is pushed back to the nearest valid point and the outward velocity is
removed, so sliding is automatic and the sub cannot wedge.

## Authored maps

Three sectors are hand-designed; the other six still generate. A sector uses
`assets/maps/sector_XX.json` when it exists and falls back to the generator when
it does not, so adding maps is incremental and never breaks the run.

Layouts are edited as **waypoint lanes** in `tools/maps/build_maps.py`:

```python
{
  "id": "main",
  "points": [V(0, 0, 0), V(1, -2, -24), V(-4, -5, -46), ...],
  "radii":  [9.0, 9.5, 10.5, ...],
}
```

- **Forward is -Z, depth is -Y.** Waypoints are authored top-down, exactly as
  the plan render shows them.
- **Branches** attach to a parent lane and node: `"branch": ("main", 5)`.
- **Loops** close with `"rejoin": ("main", 7)`, so the cave is a network.
- **Markers** name the start, exit and shard as `(lane, node)` pairs.
- **Rooms** are `(kind, lane, node)`; enemies are `(lane, node)`.

The tool densifies lanes with a sine bulge between waypoints, so corridors sweep
instead of kinking, then validates:

| Check | Failure |
| --- | --- |
| junction radius ≥ 5.5 m | the hull cannot turn |
| segment length 8–34 m | unreadable or too long for the shell |
| start reaches exit and shard | unplayable layout |
| no orphaned corridor | dead geometry |
| markers distinct | shard and exit on the same node |
| rooms reference real nodes | assembler crash |

```sh
python3 tools/maps/build_maps.py
```

It writes the JSON, re-renders `docs/art/maps/sector_XX_plan.png`, and exits
non-zero if a layout is unplayable. `tests/MapTests.tscn` repeats the same
checks inside Godot, plus hull clearance at every marker and enemy placement, so
a bad map fails `./tools/verify.sh`.

## Rebuild the model

```sh
blender -b --factory-startup --python tools/art/build_nereid.py -- \
  --out abyssal_frontier/assets/models/nereid.glb
```

Blender axes: bow +Y. glTF maps +Y to -Z, so the boat faces Godot forward.

## Progression

All nine sectors generate from `GameData.SECTORS`: each has its own corridor
count, radius range, branch count, descent pitch and loop flag
(`TrenchField3D.SECTOR_SHAPE`), plus the sector accent driving fog and ambient
tint. The HUD shows the sector code, name and real depth (`depth_start` from the
table). Touching a gate loads the next sector; the ninth gate ends the run.

## Cave kit

Corridors stay procedural: prefab tubes cannot join at arbitrary angles without
pre-cut openings. The authored kit adds what the generator cannot — rooms and
detailed props:

| Module | Use |
| --- | --- |
| `room_shard` | shard chamber, one neck opening, wide domed hall |
| `room_gate` | gate hall |
| `room_entry` | built but not placed (it sits behind the spawn camera) |
| `prop_kelp`, `prop_coral`, `prop_stalactites`, `prop_boulders` | scattered along corridors |

`CaveAssembler` scales a room's neck to the node radius, points it out along the
corridor, and swaps its material for the trench rock shader. Collision stays
analytic, so a room can never trap the hull.

Rebuild the kit:

```sh
blender -b --factory-startup --python tools/art/build_cave_modules.py
```

## Biome props and hazards

`SECTOR_PROPS` gives each sector a prop mix and a current strength:

| Sector | Props | Hazard |
| --- | --- | --- |
| Sunlit Shelf | kelp, coral | none |
| Kelp Maze | dense kelp | weak current |
| Grand Reef | coral, jellyfish | jelly stings |
| Midnight Trench | bare rock | none |
| Glass Furnace | thermal vents, ember seams | vent burns |
| Lost River | salt mounds | strong lateral current |
| Silent Void | almost nothing | none |
| Crystal Hollow | crystal clusters | none |
| Abyssal Core | embers, vents | vent burns |

Vents and jellies damage inside their radius on a cooldown; the current pushes
the hull. Sector "mood" (`SECTOR_MOOD`) blends the accent into fog, ambient and
background so the biomes separate.

## Progression

Resonance now feeds a local surge track: kills +35, shards +150, gates +200,
with the next surge costing 1.55x more. The HUD shows `SURGE nn // n%`.

Run results persist to `GameState.meta` under `3d_runs`, `3d_kills`,
`3d_sectors` and `3d_best_depth` (written with `save_meta`, never touching the
2D run save).

## Audio and pause

- An engine loop follows hull speed (a `AudioStreamPlayer3D` on the sub), and
  fire, hull hit, kill, shard and gate events use the existing `AudioManager`
  SFX set.
- Esc opens a pause panel (resume / restart / main menu) and pauses the tree.

## Creature animation

The angler is skinned, not assembled from pivoting chunks. `build_angler3d.py`
creates a six-bone chain from head to tail with linear weights along the body
axis, plus `jaw` and `lure` bones, and bakes two actions into the GLB:

| Action | Frames | Content |
| --- | --- | --- |
| `Swim` | 48 | travelling sine wave, amplitude growing toward the tail; loops |
| `Bite` | 22 | jaw opens to 0.55 rad and closes; queued back to `Swim` |

`Creature3D` plays `Swim` on ready and triggers `Bite` when it attacks, so the
body bends instead of a tail chunk rotating through the torso. The lure light
rides a `BoneAttachment3D` on the `lure` bone, so it follows the sway.

## Damage model

The hull is the death meter, but a bite lands on the component facing the
attacker (`Sub3D.part_for_hit`, from the attacker's position in hull space):

| Hit comes from | Component | Effect |
| --- | --- | --- |
| ahead of the bow | viewport | lamp scatters, oxygen leaks faster, cracks overlay |
| behind, left/right | thruster port / stbd | thrust drops on that side (both dead = 0.6x) |
| the flank | tank port / stbd | ballast imbalance pulls the boat sideways |
| the belly, right | manipulator | arm offline |
| anywhere else | hull | integrity only |

A damaged reactor drains power faster and locks boost. Gates repair 30 % of
every subsystem, so a bad sector is survivable but you feel it. The HUD lists
the three worst components in amber, red under 50 %.

Scale is enforced by tests: NEREID 3.62 m, angler 2.60 m (`SysTests`), with the
fish required to stay under 78 % of the boat's length.

## Combat

- The trench is a network: a main descent, two branches (one holding the
  shard chamber), chambers that widen the passage, and a loop corridor.
- Wall boulders, ceiling stalactites and floor rubble are placed on the actual
  shell surface, not floating in the corridor.
- Distance haze is applied in the rock shader so passages recede instead of
  ending in black.
- Four anglers patrol the trench, each anchored to a stretch of tunnel.
- They wander with a lure glow, chase the sub when it is within 30m and lit,
  and bite inside 2.2 m for 6 hull plus component damage.
- Two torpedo hits kill one; the kill count and contact count are on the HUD.
- Damage flashes the screen red; zero hull shows HULL BREACH and R restarts.

## Not yet

- Sector generation beyond the single test trench.
- Menu entry and save/progression wiring.
- Sector-specific props and hazards (the shape and mood vary, the prop set does not).
- Full HUD port (the slice has hull/O2/power, objective, depth, crosshair).
- Performance pass on the Intel/Compatibility target.
