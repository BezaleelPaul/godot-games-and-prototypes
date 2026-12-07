# Architecture

How the Abyssal Frontier codebase is laid out, and where the remaining debt is.
Numbers are taken from the code, not from intent.

> **Status:** the **3D build is the game** and the boot scene
> (`scenes3d/Dive3D.tscn`, `scripts3d/`). The 2D modules documented below are
> the archived prototype: still present, still covered by GameTests and
> FlowTest, but unreachable from the UI unless you launch with `-- --2d`.

## Entry points

| Piece | File |
| --- | --- |
| Project config | `project.godot` (1280×720, GL Compatibility, HDR 2D) |
| Main scene | `scenes/MainMenu.tscn` |
| Autoloads | `GameState`, `AudioManager`, `Fader` |
| Game scene | `scenes/World.tscn` → `scripts/world/world.gd` |

## Module map

| Layer | Path | Responsibility |
| --- | --- | --- |
| State | `scripts/autoload/game_state.gd` | Run/meta save data, settings, input map, progression API |
| Data | `scripts/data/game_data.gd` | Static tables: sectors, upgrades, contracts, boons, codex, comms, cinematics |
| World | `scripts/world/world.gd` | Run coordinator: setup, spawns, combat, UI wiring, run state |
| Level | `scripts/world/level_generator.gd` | Grid generation per sector + open map |
| Terrain | `scripts/world/cave_baker.gd` | Bakes the grid into chunked pixel-art textures |
| Collision | `scripts/world/collision_builder.gd` | Greedy-merged wall rectangles |
| Navigation | `scripts/world/nav_field.gd` | BFS flow field predators follow |
| Lighting | `scripts/world/occluder_field.gd`, `scripts/entities/light_kit.gd` | 2D shadow occluders and radial light textures |
| Entities | `scripts/entities/*.gd` | Player, enemies, boss, projectiles, pickups, props |
| UI | `scripts/ui/*.gd` | HUD, menus, map, archive, cinematic, screens |

`GameData` is re-exported by `GameState`, so `GameState.SECTORS` and friends keep
working while the tables live in their own file.

## Data flow

```
MainMenu ──start run──▶ GameState (run dict + seed)
                         │
                         ▼
                      World._ready
                         │
      LevelGenerator.generate(sector, seed)
                         │
        ┌────────────────┼─────────────────┐
        ▼                ▼                 ▼
   CaveBaker      CollisionBuilder     NavField.rebuild
   (textures)      (walls)              (every 0.45 s)
                         │
                         ▼
                  entities query world.nav_dir(...)
```

Predators never pathfind from scratch: `World._rebuild_nav()` refreshes a BFS
distance field from the player, and `world.nav_dir(pos)` returns the next unit
step downhill.

## Verification

```sh
./tools/verify.sh        # import + GameTests + FlowTest
make verify
```

- `GameTests` — 223 gameplay checks, including `CollisionBuilder` and
  `NavField` unit coverage.
- `FlowTest` — boots the watcher and exercises menu → dive → sector transition.
- CI runs both on every push; the pre-commit hook runs `verify.sh --no-import`.

## Art pipeline

Key art and portraits are generated, not sourced: Blender 5 headless (EEVEE) for
geometry and light, PIL + NumPy for the grade. Nothing calls an image service,
so any frame can be rebuilt at a new resolution.

| Script | Output |
| --- | --- |
| `tools/art/scenekit.py` | shared scene kit (rock, boulder, creature, water, lights, camera) |
| `tools/art/build_cutscene.py` | `assets/textures/cine_<motif>.png` ×9 |
| `tools/art/build_portrait.py` | `assets/portraits/<who>_<state>.png` ×6 |
| `tools/art/build_title.py` | `assets/textures/menu_bg.png` |
| `tools/art/compose.py` | bloom, rays, fog, grade, vignette, chroma, grain, scanlines, archive scan |

`Cinematic.Stage` prefers the rendered frame and falls back to the original
procedural vector motif if the texture is missing, so a source-only checkout
still plays the story.

## UI language

Every screen is assembled from `scripts/core/ui.gd` so the interface stays one
system rather than a set of panels:

- square corners and 1px hairlines; no drop shadows or rounded cards
- one accent per cluster — cyan for the boat, amber for the objective, violet
  for history, red for danger
- micro-caps labels (10px) above values (16–32px)
- menu rows are left-aligned with an index and a right-aligned status column
  (`MenuRow`), and only the armed row shows an accent bar
- controls are flat: sliders are a 2px track with a bar grabber, switches are
  square cells, scrollbars are 6px hairlines (`UI.style_slider`,
  `UI.style_check`, `UI.style_scrollbar`)

The main menu, HUD, cinematic panel, pause, station, archive, briefing,
settings, map, game-over and ending screens all use these helpers, so changing
a token or a factory restyles the whole game.

## Remaining debt

Recorded instead of left implicit (there are no `TODO` markers in the source).

1. **`world.gd` is still the coordinator god-object.** It dropped from 2,136 to
   ~2,052 lines after navigation and collision were extracted, but setup,
   spawning, combat, domains and UI wiring still share one class. The next safe
   extraction is the **domain/kaiju cluster** (`_spawn_domains` →
   `on_kaiju_aggro`), which depends on World only through `hud`, `boss`,
   `pylons`, `domains`, `_rng` and the spawn helpers. Move it to
   `scripts/world/domain_director.gd` behind a `world` back-reference, then the
   **effects cluster** (`spawn_impact`, `spawn_explosion`, `spawn_ring`,
   `float_text`, `sonar_pulse`).
2. **Two scene files hold most UI wiring.** `scenes/World.tscn` attaches ~20
   scripts by hand; keep it in sync when adding panels.
3. **Mobile is undecided.** `abyssal_frontier` has no touch controls; the
   `starter_template` does. Decide desktop-only or add a touch build before
   advertising mobile.
4. **Export coverage** — macOS, Windows and Linux presets all package
   successfully from Godot 4.7.2 (Windows: 105 MB exe + 29 MB pck; Linux:
   71 MB ELF + 29 MB pck; both boot headless). macOS still needs signing and
   notarisation before distribution.
