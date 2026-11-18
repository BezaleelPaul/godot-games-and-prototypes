# ABYSSAL FRONTIER

A complete 2D deep-sea survival action game, built from scratch in **Godot 4** with a procedural pixel-art trench, a hand-built texture pack, and a fully synthesized soundtrack. Targets 60 FPS on integrated graphics.

> The research vessel *Halcyon* vanished in the Meridian Trench thirty-one years ago. Its black box is still transmitting. Pilot the submersible **NEREID**, carrying the uploaded mind of Dr. Imara Vale, recover the resonance shards sealing each sector, and decide what the trench is allowed to become.

![Abyssal Frontier](screenshots/menu.jpg)

## What's new in the roguelike update

- **Resonance instead of levels.** Kills, ore, shards and depth milestones feed a resonance meter. Every **surge** drafts three permanent evolutions — stack them into a build.
- **18 evolutions** including split warheads, resonance aegis shields, rupture shockwaves, echo sonar, bio-siphon healing, critical targeting and more.
- **Four armaments**, cycled with TAB / LB: torpedo, scatter burst, piercing arc lance, and proximity deep charges.
- **Open Map mode.** Pick **OPEN MAP // FREE DIVE** on the title screen for a huge 148×116 free-exploration trench: no gate, no objective, no boss — just nine biomes' worth of props, wrecks, shelters, flora and predators in one continuous map. It autosaves and CONTINUE returns to it.
- **Named places & trench chart.** Every landmark is a named location drawn from a per-biome name pool — The Hanging Gardens, The Drowned Arch, Emberwell, The Warden's Door. Approach one to trigger a GTA-style `NOW ENTERING` banner and chart it; names then appear on the full trench chart (**M / Back**) and in the archive's NAMED PLACES list. The chart shows the explored cave, wrecks, shelters, shards, objectives and NEREID.
- **Domain trials (Open Map).** Two Genshin-style domain altars wait in the open trench. Interact to start a sealed three-phase guardian fight: charges and elemental volleys, a **resonance shield held up by three pylons**, then an enraged third phase with double-speed aggression. Break the pylons to open the DPS window; clearing the domain grants an evolution, resonance and salvage, and its own codex entry.
- **Kaiju-class breachers.** Deep sectors and the Open Map are patrolled by kaiju: hulking abyssal demons with three skins, charge telegraphs and a breach warning. Their aggro switches the score to a **Doom Eternal-style track** — drop-B palm-muted chugs, double kick, blast-beat fills and a weaponised Signal lead.
- **The sunken arcology.** An advanced underwater city stands in the Lost River, Crystal Hollow and Open Map: neon towers, pressure domes, skybridges, spinning holographic rings and tech salvage. Approach it to chart it and unlock its codex entry.
- **Monster variants.** Each predator species now has three visual skins — three anglers (lantern, gulper, ember), three jellies (resonant, blood, ghost) and three eels (trench, brine, void) — on top of per-individual size, tone and facing variation.
- **Story cinematics.** A five-slide prologue opens every new dive, animated interludes play between sectors, and each ending gets its own closing cinematic — all drawn live in-engine with a typewriter narrator.
- **A pilot with a purpose.** You are **KESTREL**, Dr. Imara Vale's child, who grew up on the Halcyon's black-box broadcasts and dove to learn what their mother chose at the end.
- **Descent contracts.** Each new dive offers three risk/reward contracts (Ghost Protocol, Prospector's Gambit, Dark Run, Wreck Diver) plus an optional **Iron Dive** with no retries and +25% resonance.
- **Elite predators** with gold auras, tougher stats, double salvage and 2.5x resonance.
- **A story with a purpose.** Recover Halcyon black-box logs sector by sector, hear Vale's radio traffic during the dive, and make a final choice at the beacon: **ignite** the signal or **sever** it. Both endings are tracked in the archive.
- **HUD resonance meter and evolution readout**, station run profile, pause-screen build summary, field manual and archive panels.

## Play

**Requirements:** Godot 4.7 (tested). The project uses the GL Compatibility renderer and only built-in Godot APIs.

1. Open `project.godot` in the Godot editor.
2. Press **F5**.
3. Or run from a terminal:

```bash
godot --path abyssal_frontier
# or
./abyssal_frontier/run_game.sh
```

The main scene is `scenes/MainMenu.tscn`.

### macOS test build

The repository includes a **Universal 2 (Apple Silicon + Intel)** macOS export preset and a signed test package workflow. The exported app is ad-hoc signed with `rcodesign` and **not notarized**, so first launch requires right-click → Open or clearing the quarantine attribute. Full tester instructions are in [MACOS_TESTING.md](MACOS_TESTING.md); maintainer build/signing steps are in [MACOS_BUILD.md](MACOS_BUILD.md).

## Controls

| Action | Keyboard / Mouse | Gamepad |
| --- | --- | --- |
| Pilot NEREID | WASD / Arrow keys | Left stick |
| Aim | Mouse | Right stick |
| Fire torpedo | Space / Left mouse | Right shoulder |
| Emergency boost | Shift | A |
| Sonar ping | Q | X |
| Toggle floodlights | F | B |
| Interact / dock | E | Y |
| Cycle armament | Tab | LB |
| Scan / codex | R | D-pad Up |
| Trench chart | M | Back |
| Advance / skip cutscene | Space / Esc | A / B |
| Choose evolution | 1 / 2 / 3 | D-pad / A |
| Pause | Esc | Start |
| Menus | Arrow keys + Enter | D-pad / left stick + A, B to close |

All controls are remappable through Godot's Input Map at runtime (`GameState._setup_input`).

## The dive

- **Four armaments** on TAB / LB: **Torpedo** (all-round warhead, upgrades into a split spread), **Scatter Burst** (seven-pellet close-range cone), **Arc Lance** (piercing energy beam that stops at rock and hits everything in the corridor), and **Deep Charge** (drifting proximity mine, up to four active, heavy falloff blast). All scale off the torpedo damage line, so evolutions apply to every weapon.
- **Nine biomes, 8,000 metres down** — a Subnautica-style descent where each layer has its own palette, density, fauna, current, light and hazards:
  1. **The Sunlit Shelf** — bright, open, the last daylight.
  2. **The Kelp Maze** — dense glowing flora, side currents and ambushes.
  3. **The Grand Reef** — open water, jelly blooms, drifting updrafts.
  4. **The Midnight Trench** — true dark, anglers, crushing pressure.
  5. **The Volcanic Rift** — thermal vents, magma seams, a hot current that drags you sideways.
  6. **The Lost River** — a brine river running uphill, bones and old wreck channels.
  7. **The Silent Void** — almost no light, no flora, and an **apex leviathan** patrolling the deep.
  8. **The Crystal Hollow** — reflective crystals that amplify your floodlight and sing back.
  9. **The Abyssal Core** — the warden's arena.
- **Biome behaviour is data-driven**, not hard-coded: each sector table entry controls its clear colour, world tint, current vector, light multiplier, vent damage/tint, flora density, wreck count, fauna mix and ambient events. Ambient events change with the biome (kelp shifting, jelly blooms, vent eruptions, brine surges, a vast shadow passing in the void, the Hollow answering with sound).
- **Derelict wrecks** rest on the trench floor, each surrounded by crystal/bio salvage and a chance of a hull plating cache — the Halcyon's lost sister ships.
- **Oxygen flora:** bubble-plant clusters grow in the shelf, kelp maze, reef and crystal hollow. Drift close and they vent breathable oxygen — worth the detour when your tanks run dry.
- **Biome landmarks:** kelp spires, coral arches, thermal chimneys, giant fossil ribcages, crystal formations, and the skeleton of an older leviathan in the Silent Void. Each is drawn procedurally and slowly animates.
- **Visible currents:** the marine snow drifts with the biome current, so you can read the push before it moves you.
- **Recover 3 resonance shards** per sector to unseal the dive gate, then dock at the station to upgrade and descend.
- **Progressive descent:** enemy health and damage, elite chance, salvage quality, oxygen drain and vent damage all scale with sector depth, so the trench gets steadily more hostile without any visible difficulty menu.
- **Resonance progression:** every kill, ore node, shard and depth milestone adds resonance. When the meter fills, a surge pauses the dive and offers three evolutions. Choose one; it stacks and persists for the rest of the run.
- **Descent contracts** set the run's identity: more resonance for less hull, more salvage for tougher predators, elite hunts, dark running, or a standard descent. Iron Dive removes all retries.
- **Survival systems:** hull integrity, oxygen and reactor power. Oxygen drains constantly, floodlights and weapons draw power, and predators are attracted to your lights.
- **Sonar** reveals the cave layout and marks living things on the minimap for eight seconds. Echo Array turns the ping into a shockwave.
- **Scanner & NEREID codex:** press R / D-pad Up near creatures, wrecks, lifepods and formations to scan them. Each first scan pays resonance and unlocks a codex entry with lore; all 16 entries persist across runs and are readable in the archive.
- **Lifepod shelters:** one per sector. Drift into its lee to refill oxygen and reactor power, and the pod autosaves the run — a place to breathe before the next descent.
- **Salvage economy:** destroy ore nodes and predators for ferrite, crystal and bio-gel. Spend it on 6 upgrade lines (23 total levels) at dive stations. Evolutions and salvage upgrades stack.
- **Three predator species:** anglerfish ambushers, drifting electric jellyfish, and lunging trench eels. **Elites** are bigger, gold-ringed, and pay out heavily. Predators path through the cave using a BFS flow field, steering around corners instead of grinding into walls. Behaviour is shaped by the biome: kelp anglers ambush from close range, Rift predators are faster but frailer, Void hunters track you from much farther, and Crystal Hollow fauna aggro earlier.
- **The Leviathan:** a three-phase boss with charges, ink volleys, summons, and a punishable weak point.
- **Story:** a five-slide prologue with a typewriter narrator opens each dive; animated interludes play between sectors; each sector recovers a Halcyon black-box fragment; Vale's transmissions react to shards, depth and the boss; the pilot KESTREL's connection to Vale is revealed mid-descent; and the beacon offers a final choice with two recorded endings, each with its own closing cinematic.
- **Victory and defeat screens**, persistent meta progression (best depth, surge, time, kills, victories, endings, archive), and a run save you can continue from the menu.
- **Fully synthesized score:** 20 sound effects, ambient beds, and a composed seven-cue soundtrack (menu, dive, boss, kaiju, domain, victory, story) generated by `tools/generate_music.py`. The whole score grows from one leitmotif — THE SIGNAL, a four-note figure heard as a distant bell in the menu, a shadow under the dive, distorted in the boss fight, and resolved in the victory cue. Every cue now carries its own arpeggio voice and lead melody: a wordless siren over the menu, the lonely Kestrel theme in the dive, a 16th-note shimmer and phrygian cry in the boss fight, a soaring voice in the victory, the Signal slowed to a lullaby in the story cue, and drop-B palm-muted chugs with double kick and blast beats in the Doom Eternal-style kaiju theme, and a Genshin-style domain cue that builds from strings, choir, piano and taiko into electric-guitar power chords and double kick.
- **Custom pixel-art pack, built for variety:** animated NEREID/enemy/boss sprites, ore, pickups, shards, UI icons, menu art, snow and cave tiles generated by `tools/generate_textures.py`. The pack now carries **8 cave-tile variants per mask**, **9 ore silhouettes** (three shapes per resource), and **32 decor props** (kelp, coral fans, anemones, tube worms, nautilus shells, glowing mushrooms, urchins and more), distributed by biome so no two screens repeat. Individual predators vary in size and tone, wrecks come in three hull layouts with random scale and mirroring, and landmarks/vents vary in scale and orientation.
- **Optimised renderer:** the cave is baked once into ~30 chunk textures, entities are sprites, and runtime 2D lights are replaced with additive glows. See [PERFORMANCE.md](PERFORMANCE.md).
- **Settings:** master/music/SFX volumes, fullscreen, screen shake, damage numbers, graphics quality (LOW/MEDIUM/HIGH), optional FPS counter. Saved to `user://settings.cfg`.

Checkpoints are created when you enter a sector and when you dock. Dying or restarting returns you to the start of the current sector; salvage and upgrades are kept. Returning to the surface saves the run so **Continue Dive** can resume from the current sector.

## Screenshots

| | |
| --- | --- |
| ![Gameplay](screenshots/gameplay.jpg) | ![Dive station](screenshots/dive_station.jpg) |
| ![Leviathan](screenshots/leviathan.jpg) | ![Victory](screenshots/victory.jpg) |

## Project structure

```
abyssal_frontier/
├── project.godot
├── scenes/               # MainMenu, World, test scenes
├── scripts/
│   ├── autoload/         # GameState (save/settings/input), AudioManager, Fader
│   ├── core/             # UI factory (fonts, styles, widgets)
│   ├── world/            # World flow, procedural generator, cave renderer, effects
│   ├── entities/         # Player, enemies, boss, pickups, torpedoes, shards, gate
│   └── ui/               # Menu, HUD, station, pause, game over, victory
├── assets/
│   ├── audio/            # Generated WAV one-shots + OGG music/ambience
│   ├── textures/         # Generated pixel-art tiles, sprites, icons and backdrops
│   ├── fonts/            # Orbitron + Rajdhani (SIL Open Font License)
│   └── icon.icns         # macOS application icon
├── export_presets.cfg    # Universal macOS exporter configuration
├── MACOS_BUILD.md        # Export + ad-hoc signing steps
├── MACOS_TESTING.md      # Instructions for the macOS tester
├── tests/                # Headless gameplay, flow, FPS and screenshot harnesses
├── tools/
│   ├── generate_audio.py
│   ├── generate_music.py
│   ├── generate_textures.py
│   ├── make_icns.py
│   ├── sign_macos.sh
│   └── score/               # REAPER session, stems and MIDI of the soundtrack
└── screenshots/
```

Key systems are code-driven rather than scene-heavy, so everything is readable in version control. The cave baker composes the whole map from a tile atlas once, then splits it into light-friendly chunk sprites. Entity visuals, HUD effects, minimap and marine snow are all cached or sprite-based.

## Tests

The project ships with headless verification suites (no display required):

```bash
# gameplay assertions, including resonance, contracts and evolutions
godot --headless --path abyssal_frontier res://tests/GameTests.tscn

# Full scene flow: menu -> new dive -> sector transition
godot --headless --path abyssal_frontier res://tests/FlowTest.tscn
```

The test harnesses automatically switch to an isolated `user://test_*` save profile, so running them never touches a player's save. `tests/ScreenshotRunner.tscn` renders menu, gameplay, station, boss, death, pause and victory screenshots for visual QA:

```bash
godot --path abyssal_frontier --rendering-driver opengl3 \
  res://tests/ScreenshotRunner.tscn -- --mode=boss
```

## Texture & audio generation

All textures and audio are original and generated from code:

```bash
python3 tools/generate_textures.py   # needs Pillow
python3 tools/generate_music.py      # needs numpy + scipy + ffmpeg
python3 tools/generate_audio.py      # needs numpy + ffmpeg (legacy SFX set)
```

The soundtrack (`tools/generate_music.py`) is a small composition engine: layered
voices (sub bass, breathing pads, FM plucks, stabs, heartbeat kick, whale calls,
snares, claps, crashes, shaker grooves) sequenced over real chord progressions,
mixed with panning and a synthetic "flooded cavern" reverb, then mastered and
loop-quantized to OGG. Every cue rides a beat: a downtempo pulse fading in over
the menu, a halftime rim-and-shaker groove under the dive's heartbeat, a punchy
syncopated backbeat in the boss fight, and a light forward-moving groove in the
victory cue.

It also exports a REAPER session so you can remix the score with your own
instruments:

```
tools/score/abyssal_score.rpp    # open this in REAPER
tools/score/stems/               # every voice of every cue, as WAV
tools/score/midi/                # every sequenced part, as MIDI (tempo embedded)
```

Open the `.rpp`, drag any `midi/*.mid` item onto a track with your favourite
VSTi, and the grid/tempo will line up with the rendered stems.

The texture pack is drawn at native pixel-art resolution and rendered in-game with nearest-neighbour filtering.

## Performance

See [PERFORMANCE.md](PERFORMANCE.md) for the optimisation breakdown and benchmark commands. The game includes a live FPS counter (off by default) and a **Graphics Quality** setting for low-end GPUs.

## Exporting

The committed **macOS** preset produces a Universal 2 app bundle. For macOS specifically:

```bash
godot --headless --path abyssal_frontier --import
godot --headless --path abyssal_frontier --export-release "macOS" build/macos/AbyssalFrontier.zip
```

Then ad-hoc sign the `.app` with `tools/sign_macos.sh` (see [MACOS_BUILD.md](MACOS_BUILD.md)). Notarization needs an Apple Developer ID certificate and is not configured in this repository.

For other platforms, install the matching Godot export templates and use **Project → Export**. The project is set up for the GL Compatibility renderer so it runs on integrated GPUs and older hardware.

## Credits

- **Design, code, world generation, UI and audio synthesis:** Abyssal Frontier project.
- **Orbitron** and **Rajdhani** typefaces: SIL Open Font License 1.1 (`assets/fonts/OFL-Orbitron.txt and OFL-Rajdhani.txt`).
- Built with [Godot Engine](https://godotengine.org) 4.7.
