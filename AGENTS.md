# GAME — agent instructions

Godot 4.7.2 projects. The canonical check is one command; use it instead of
inventing ad-hoc runs.

## Verify

```sh
./tools/verify.sh          # import + GameTests + FlowTest
./tools/verify.sh --json   # same, machine-readable
make verify                # equivalent
```

`tools/verify.sh` is the single definition of "verified". CI runs it too. It
exits non-zero on any failure and writes logs to `$TMPDIR/godot-verify/`.

Install the versioned pre-commit gate once per clone:

```sh
./tools/install-hooks.sh   # sets core.hooksPath=tools/hooks
```

Every commit then runs `verify.sh --no-import` (~25 s). Skip once with
`git commit --no-verify`.

Rules:

- Never claim a change is done without a passing `verify.sh` run in the same
  working tree. Passing tests on an untouched tree prove nothing.
- A `FAIL` line in a suite is the finding; quote it rather than paraphrasing.
- `FlowTest` boots a watcher and exercises menu → dive → sector transition. It
  is the regression guard for scene flow, not just unit logic.

## Projects

| Path | What |
| --- | --- |
| `abyssal_frontier/` | main game, 2D, GL Compatibility, 223+ checks |
| `docs/` | `ARCHITECTURE.md` (module map + open debt), `DESIGN.md` (implementation reference) |
| `godot_4_menu/` | menu prototype |
| `starter_template/` | scaffold |

## Renderer policy

`abyssal_frontier` is 2D and must stay on `gl_compatibility`. The Mobile and
Forward+ renderers are Vulkan 3D paths and only add overhead here.

If a project gains real 3D nodes, switch deliberately and re-verify:

```sh
./tools/set_renderer.sh mobile <project>
./tools/verify.sh --project <project>
```

On this machine (Intel HD 620, 7.6 GB RAM) never use `forward_plus`.

## Audio

All impact and atmosphere sounds are **synthesised**, not sampled:
`tools/audio/build_sfx.py` writes 22.05 kHz mono WAVs straight into
`assets/audio/`. No licensing, and every sound can be re-tuned by editing a
constant.

| Sound | Where |
| --- | --- |
| `hull_hit` | wall contact; volume scales with impact speed |
| `hull_scrape` | metal sliding on rock at higher impact speeds |
| `creak` | hull groaning, more frequent the deeper you are |
| `engine_loop` | seamless thruster bed, volume and pitch follow speed |
| `sonar_echo` | layered with the ping so a scan travels |

Rules:

- The engine loop is only seamless because every partial is an integer number
  of cycles per loop and the noise bed is generated in the frequency domain.
  Do not swap in a truncated sample.
- Impacts are throttled (`_impact_cd = 0.30`) so sliding along a wall does not
  machine-gun the sound.
- `AudioManager.SFX` is the single registry; the audio test walks it and fails
  if a file is missing.

```sh
make audio    # regenerate the WAVs, then verify
```

## Lighting and atmosphere

The trench is lit by real 2D lights now. The old "lamp" was a translucent
polygon drawn on top of the scene; it illuminated nothing.

| Piece | File | Notes |
| --- | --- | --- |
| Headlamp | `scripts/entities/ship_lamp.gd` | One shadow-casting cone + a soft spill pool, both `PointLight2D` |
| Light textures | `scripts/entities/light_kit.gd` | Cone and radial gradients generated at runtime, cached |
| Shadows | `scripts/world/occluder_field.gd` | `LightOccluder2D` rects merged from the level grid (~114 per trench) |
| Sonar | `world.gd` `_flash_sonar_light` | The ping is an expanding light pulse, not just rings |
| Ambient | `world.gd` `_setup_background` | physically-based water absorption, see below |
| Scatter | `ship_lamp.gd` `set_depth_factor` | teal glow around the beam, stronger with depth |
| Rock hue | `cave_baker.gd` `_rock_tint` | each biome tints its own stone |

**Underwater light physics.** Ambient is not an arbitrary curve: water absorbs
red first, then green, and blue travels furthest.

```gdscript
var k := clampf(depth_m / 1000.0, 0.0, 9.0)
var absorb := Color(exp(-k * 0.42), exp(-k * 0.16), exp(-k * 0.07))
var falloff := 0.80 * exp(-k * 0.12)
cm.color = biome_tint * absorb * falloff
```

That is why the shelf reads teal and the rift reads violet-black: the colour
shift is absorption, not a painted gradient. The lamp adds a wide, dim teal
`PointLight2D` that grows with depth, standing in for light scattered back by
the water.

Rock is tinted per biome from the sector's water colour (`_rock_tint`), softened
55% toward neutral so stone still reads as stone.

Missing: **caustics and god rays** in the shallow sectors. They need an animated
additive overlay, which is another full-screen pass; measure before adding.

Rules:

- Gameplay sprites are **shaded**, so the lamp reveals them. The player hull is
  the deliberate exception (`unshaded`) so you can always see your own ship.
- Emissive props (shards, pickups, the gate) stay unshaded and keep their
  additive glow sprites.
- **Glow is off by default** (`settings.glow`). It costs ~17 FPS on this
  machine: 45.5 with glow vs 63.2 without, measured with the benchmark. Turn it
  on for stronger GPUs, not here.
- 2D normal maps are **not** a `Sprite2D` property in Godot 4. Use a
  `canvas_item` shader that writes `NORMAL` (verified in the Phase 0 probe).
  Lights, shadows, normal maps and glow all work under GL Compatibility.

Performance gate: `godot --path abyssal_frontier res://tests/Benchmark.tscn`
must stay **above 50 FPS**. Current: ~66 FPS.

## Species colour and depth

Two separate things were making every creature look alike: a **cyan headlamp**
(multiplying every lit surface toward teal) and **no per-species palette**.

- The lamp key is now warm white (`1.0, 0.96, 0.88`) with a cool spill tint
  (`0.52, 0.76, 1.0`). Warm key + cool fill is what lets a material's hue
  survive the beam.
- Each creature is authored with its own hue in Blender: angler blue, jelly
  violet, eel acid yellow, sub warm steel. Distinctness lives in the texture,
  not in a runtime tint.
- `scripts/entities/species_palette.gd` adds what a baked texture cannot:
  three individual shade morphs, a per-species hue nudge for still-flat sheets
  (kaiju, leviathan), and a depth shift toward cold and dim.

Depth falloff is exponential, not linear:

```gdscript
var ambient := clampf(0.72 * pow(0.82, float(sector_index)), 0.16, 0.72)
```

Measured playfield luminance across sectors 1 / 3 / 5 / 7: **33.7 / 24.0 /
14.2 / 10.3** — a 3.3x drop. The descent reads as getting darker.

Rules:

- A new creature needs a distinct hue in `build_creature.py`, and an entry in
  `SpeciesPalette.HUE` only if its sheet is not re-rendered yet.
- Do **not** dim a species below `dim = 0.62`: at that point the silhouette
  stops reading in the void. Glow accents stay the brightest part of the body.
- The player hull is unshaded for visibility, but it still gets a depth dim so
  it does not glow white at 8,000 m.

## The map

The trench is baked into one texture by `CaveBaker`, then split into chunks so
2D lights only shade what is on screen. Tiles went from 16 px to **48 px cells
rendered in Blender** (`tools/doomgen/build_tiles.py`).

Autotile contract, which the renderer must preserve:

| | |
| --- | --- |
| columns | neighbour mask 0..15 (bit 1 up, 2 right, 4 down, 8 left) |
| rows 0-7 | floor variants, mask = walls around the cell |
| rows 8-15 | wall variants, mask = floors around the cell |
| cell | 48 px, atlas 768 x 768 |

Each floor tile is a rock slab whose **lit ledge** runs along every wall-facing
side. That ledge is the thing that makes the cave readable - it is real raised
geometry catching the key light, not a painted line.

Rules that matter:

- The slab **bleeds past the tile crop** (`size * 1.8`). Rendering an isolated
  tile draws its own bevel and the map turns into a grid.
- Decor art is still 32 px tiles; `DECOR_CELL = 96` and `DECOR_SCALE` scale it
  with the cell so props keep their relative size. Offsets are authored for a
  16 px cell and are multiplied by 3 in `cave_baker.gd`.
- Fracture lines come from Voronoi distance-to-edge; without them the surface
  reads as smooth plastic at gameplay brightness.

```sh
blender -b --factory-startup --python tools/doomgen/build_tiles.py -- \
    --out /tmp/tiles --size 48 --variants 4 --samples 28
python3 tools/doomgen/pack_tiles.py --src /tmp/tiles \
    --out abyssal_frontier/assets/textures/cave_tiles.png
```

### Terrain

`_generate_cave()` carves rooms and corridors, then adds two passes that make
the layout read as geology instead of plumbing:

- **Ravines** — `_carve_ravine()` walks a line with a two-harmonic wobble and
  carves a disc of varying radius along it. 1-2 per sector.
- **Basins** — `_carve_basin()` clears an ellipse whose rim follows sine
  harmonics, giving open seafloor clearings.

**The map is no longer drawn as tiles.** A 48 px tile grid can only produce
staircase walls, so `CaveBaker` now uploads the level as an occupancy field
(1 texel per cell), upsamples it **8x**, and shades it once at load:

| Step | Detail |
| --- | --- |
| field | R8, 1 texel/cell, bilinear-resized to 8x |
| shading | rock albedo + ledge + shadow, computed per texel in `_build_field_layer` |
| output | RGBA image, chunked into ~20 sprites, **one fetch per pixel** |

Why baked and not a shader: the same shading as a per-pixel `canvas_item`
shader measured **43 FPS** on the HD 620 (three texture fetches over the whole
screen). Baking costs **~640 ms once per sector** and runs at **60 FPS**.

Rules:

- Collision still uses the cell grid (`gen.is_wall_at`). The visual contour is
  the 0.5 crossing of the field, which sits on the same boundary.
- Do not raise `FIELD_SCALE` without re-measuring load time; 8 is 354k texels.
- `cave_tiles.png` / `build_tiles.py` / `pack_tiles.py` are **legacy** from the
  tile renderer. They are kept for reference only; nothing loads the atlas now.

### Props

`tools/doomgen/build_props.py` renders 8 designs (bones, lava crack, eggs, glow
mote, boulder, coral, kelp, crystal) x 4 variants at 96 px, packed into the
8 x 4 decor grid by `pack_props.py`. `DECOR_CELL` is 96 and `DECOR_SCALE` is 1;
the baker also flips and resizes props for variety, so 32 slots come from 8
models.

## Stealth, depth and the mythic

- **The hull is a capsule, not a point.** Movement is manual (`_blocked`), so
  the ship samples three discs along its length. Verified by a unit test that
  puts the bow inside rock while the centre is on open floor.
- **Sound gives you away.** Thrusters and boosting raise `player.noise`; enemy
  aggro scales with it. An **active sonar ping sets noise to 1.0** and wakes
  every predator within 1100 px - the map is worth the risk, but it is a risk.
- **Deep sectors have their own light.** `_add_mood_light` adds a wandering
  violet glow from sector 4 down. It is not a lamp and casts no shadows.
- **The Pale Choir** (`scripts/entities/phantom.gd`) spawns from sector 5. It
  phases through rock, does not appear on sonar, dissolves in the headlamp, and
  drains oxygen while close and unlit. It reuses the jelly sheet as a ghost.

## Sprites: pre-rendered turntables

Creatures are 3D models rendered in Blender from 8 yaw angles with a fixed
world light, packed into one atlas: **8 rows (facing) x 4 columns (swim)**.
The player hull uses **8 x 8** (extra frames for the propeller). This is the
Doom technique, and it removes the "cardboard cutout spinning" look.

| Creature | Sheet | Grid |
| --- | --- | --- |
| angler | `angler_doom.png` | 8 x 4 @ 128 |
| jelly | `jelly_doom.png` | 8 x 4 @ 128 |
| eel | `eel_doom.png` | 8 x 4 @ 128 |
| player sub | `sub_doom.png` | 8 x 8 @ 192 |
| kaiju | `kaiju_doom.png` | 8 x 4 @ 192 |
| leviathan | `leviathan_doom.png` | 8 x 4 @ 192 |

All six are pre-rendered turntables. The leviathan sheet is shared by
`Leviathan` and `DomainBoss`; both boss classes use `DoomSprite` and orient the
sheet in `_ready` because a dormant boss has physics disabled.

### Surface detail

Materials come from `detailed()` in `build_creature.py`, which wires procedural
panel seams (`ShaderNodeTexBrick`) and micro bump (`ShaderNodeTexNoise`) into
the Principled BSDF. No UVs, no image textures, so detail survives any
re-render at any resolution. Greebles (piping, hatches, mast, prop guard) are
real geometry on the sub; the creatures use barnacles, plates and crests.

Boss-class creatures carry an additive heat aura: a dark silhouette in the void
needs some light of its own or the fight is unfair.

```
tools/doomgen/build_creature.py   models + lights + turntable render
tools/doomgen/pack_sheet.py       frames -> one atlas + layout JSON
tools/doomgen/build.sh            all of the above into assets/textures/
```

Regenerate:

```sh
make sprite                            # every creature, then verify
make sprite-one CREATURE=jelly         # one creature
ANGLES=16 FRAMES=6 make sprite         # denser sheet
```

The game side is `scripts/entities/doom_sprite.gd` (`DoomSprite extends
Sprite2D`). Rules it enforces:

- The **node never rotates the sprite**; the owner counter-rotates it so the
  turntable stays upright.
- The **row is chosen from the facing angle** — row 0 faces +X (screen right),
  rows advance clockwise. Mapping is `angle / (TAU / 8)`.
- Row changes use hysteresis, so a diagonal drift does not flicker.
- Columns advance on a fixed clock, independent of movement speed.
- Turntables are **never mirrored** (`flip_h`), which would invert the baked
  lighting.

Screenshot checks:

```sh
godot --path abyssal_frontier res://tests/ScreenshotRunner.tscn -- --mode=angler
godot --path abyssal_frontier res://tests/ScreenshotRunner.tscn -- --mode=game
```

## Working with the second agent

Antigravity/Gemini is available through the `antigravity_task` tool (OpenCode)
and `antigravity-delegate` (shell). Use it for independent review of gameplay
logic or a second opinion on a design change — not for trivial edits. After it
edits anything, run `./tools/verify.sh` yourself; its self-report is not
evidence.

Both agents share the skill catalog at `~/.gemini/config/skills` and the Godot
skills `godot-patterns`, `godot-testing`, `agency-godot-gameplay-scripter`, and
`agency-godot-shader-developer`.
