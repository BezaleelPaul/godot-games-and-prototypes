# Story & Art Bible — Abyssal Frontier

The single reference for who the characters are, what they look like, how the
nine sectors tell the story, and which art assets exist versus which are still
missing.

Status legend: **DONE** · **PARTIAL** · **MISSING**

---

## 1. Premise

Thirty-one years ago the research vessel **HALCYON** descended into the Meridian
Trench with forty-one souls and never surfaced. Its black box still transmits.
The Institute sends a submersible, **NEREID**, carrying a copy of chief
scientist **Dr. Imara Vale** as its guidance core. The pilot is **Kestrel** —
Vale's child, who grew up on those broadcasts.

The dive is not a rescue. It is a decision. Nine resonance shards hold a pressure
seam shut; the seam holds something called **the Bloom** asleep; and the
**Warden** (the Leviathan) holds the seam with its own body. Recover the shards,
choose what the trench is allowed to become, and live with it.

**Genre promise:** claustrophobic descent, salvage and survival, cosmic dread
that never becomes a shooter. The trench is patient. So is the story.

---

## 2. Cast

### Kestrel — the pilot
- **Role:** player character, Vale's child, Institute pilot.
- **Want:** to learn what their mother chose at the end.
- **Need:** to choose as themself, not as a daughter/son or an employee.
- **Arc:** from listening to a dead woman's voice → speaking back → making the
  final call without her.
- **Voice:** dry, precise, occasionally furious. Asks the question the player is
  thinking. Never quippy.
- **Visual spec:** late 20s–30s, lean, in a sealed pressure suit — hard shell
  helmet, dark reflective visor, high collar, shoulder plates, mission patch,
  two temple lamps (amber when nominal, red when the boat is in trouble).
  Identity is read from posture and light, never from a face: the archive
  recording has eroded it. That is the point.
- **Art status:** **DONE** — `assets/portraits/kestrel_0..2.png`
  (neutral / strained / resolved), rendered in Blender and graded as an
  archive scan. The sealed helmet replaced the earlier "face reads" spec
  because procedural facial anatomy read as a clay maquette and fought the
  degraded-recording fiction.

### Dr. Imara Vale — the uploaded mind
- **Role:** HALCYON's chief scientist; now a fragment living in NEREID.
- **Want:** to recover her crew's truth and be allowed to stop recording.
- **Secret:** her vote is why the ship stayed. She is not a ghost asking for
  vengeance; she is a scientist asking for a verdict.
- **Voice:** warm, exact, tired. Speaks in measurements and then undercuts them
  with something human.
- **Visual spec:** appears only as a holographic bust in the NEREID interface —
  a woman in her 40s, close-cropped grey-streaked hair, HALCYON uniform, face
  built from scanlines and chromatic drift, more solid when the lattice is
  strong, flickering at depth.
- **Art status:** **DONE** — `assets/portraits/vale_0..2.png`
  (clear / drifting / fading). A violet lattice bust with scan slices, a
  projector ring and rising data motes; the drifting state is deliberately
  tape-glitched.

### NEREID — the submersible
- **Role:** the body the player inhabits; also Vale's housing.
- **Personality:** not a character so much as a room with opinions. Its systems
  voice (HUD, warnings, sonar) is separate from Vale's.
- **Visual spec:** already modelled as `sub_doom.png` (8 facings × 8 frames),
  off-white hull, amber running lights, teal glow, visible propeller cage.
- **Art status:** **DONE** for gameplay; **PARTIAL** for key art (the `ship` frame).

### HALCYON — the ship
- **Role:** the tomb, the mystery, the beacon.
- **Visual spec:** a research vessel broken across three pressure zones; warm
  interior emergency light against cold water. Should read as *lived in*, not
  haunted-house.
- **Art status:** **PARTIAL** — silhouettes drawn procedurally in cinematics.

### The Warden / Leviathan
- **Role:** not a monster guarding gold. A creature holding a door shut with its
  body, counting everyone who reaches it.
- **Visual spec:** three-phase design already in `leviathan_doom.png`; eye motif
  is the signature. Should feel ancient, patient, and *tired*, not evil.
- **Art status:** **DONE** — gameplay sprite sheet plus the `warden` key frame.

### The Bloom
- **Role:** the thing behind the seam. Never fully shown. Implied by colour,
  sound and the reaction of other creatures.
- **Visual rule:** show it only as light, spores, or an eye at the edge of frame.
  Never a full creature reveal.
- **Art status:** **PARTIAL** (colour/motif only). Intentional.

### The crew of the Halcyon
- **Role:** forty-one voices, heard through logs and crystal facets.
- **Named in passing:** Martins (phototaxis), Elias (the core singing).
- **Visual spec:** no portraits — they exist as voices and as empty suits/bunks.
  Restraint is the point.

---

## 3. Visual language

### Palette by sector

| # | Sector | Biome | Dominant palette | Signature |
|---|---|---|---|---|
| 1 | The Sunlit Shelf | shelf | teal, sand, pale cyan | shafts of surface light |
| 2 | The Kelp Labyrinth | kelp | green, olive, amber | fronds pointing at the shard |
| 3 | The Singing Reef | reef | coral pink, violet, turquoise | jelly spirals |
| 4 | Midnight Trench | trench | near-black blue, cold cyan | the eye in the viewport |
| 5 | The Glass Furnace | rift | ember orange, red, black | thermal chimneys |
| 6 | The Lost River | river | brine white, grey, dim gold | a river flowing uphill |
| 7 | The Silent Void | void | black, indigo, faint violet | the shadow that does not turn |
| 8 | The Crystal Hollow | crystal | prismatic cyan, white | voices in the facets |
| 9 | The Core | core | obsidian, red seam, gold beacon | the Warden's Door |

### Rendering style
- **Creatures and NEREID:** pre-rendered 3D sprite sheets (doomgen pipeline),
  8 facings, 4–8 animation frames, 128 px cells (192 px for bosses/sub).
- **Terrain and props:** hand-built pixel art, 16 px tiles, 8 mask variants,
  32 decor props, 9 ore silhouettes.
- **Story layer:** cinematic key art should match the pre-rendered 3D look, not
  the pixel tiles. Portraits and cutscene frames are "memory", not gameplay.
- **UI:** thin cyan lines, amber accents, monospace labels, scanlines.

### Motifs
`trench` · `ship` · `shard` · `eye` · `vote` · `warden` · `beacon` · `dawn` ·
`sever` — each cinematic slide names one, and the in-engine stage draws it.

---

## 4. Story structure

**Macro:** contract → sectors 1–9 → the Warden → the beacon → ending.
**Micro:** 3 shards per sector, then the gate.

### Beat sheet

| Beat | Content | Current text |
|---|---|---|
| Prologue | The Halcyon vanished; Vale is a copy; Kestrel knows her voice | `CUTSCENES.intro` (5 slides) |
| 1 → 2 | Kelp points at the shards; "curiosity always answers" | `to_1` |
| 2 → 3 | The reef remembers the survey; the ship is waking | `to_2` |
| 3 → 4 | Something measured the crew in the rift | `to_3` |
| 4 → 5 | The Rift burned the Halcyon's port vents | `to_4` |
| 5 → 6 | The crew vote: seven surface, five door; Vale's vote decided | `to_5` |
| 6 → 7 | The Warden is counting, not hunting | `to_6` |
| 7 → 8 | The Hollow is the crew's grave; one of them must stop recording | `to_7` |
| 8 → 9 | The Warden holds the seam; the beacon's question becomes Kestrel's | `to_8` |
| Ending A | **Ignite** — the trench answers with light; the world listens | `dawn` |
| Ending B | **Sever** — forty-one voices go quiet; Kestrel keeps the surface away | `sever` |

### Recovered logs
Nine black-box entries, deliberately out of chronological order (Day 41, Day 12,
Day 26, Day 39, last entry) so the player assembles the timeline. Keep that
non-linearity; do not "fix" it into Day 1–9.

### Themes
- Curiosity versus care.
- A vote is not a verdict.
- Mercy can look like silence.
- The child is not the parent's last recording.

### What is thin (candidate expansion)
1. **The Warden's interiority.** It has two scenes and no moment of its own.
   Add one non-verbal beat in Sector 7 where it lets Kestrel pass.
2. **The crew.** Martins and Elias are names only. One extra log each would make
   the vote hurt.
3. **Kestrel's life above.** One line about why they left the surface would make
   the ending cost something.
4. **Ending epilogues.** Both endings stop at the choice; add a short consequences
   panel (Institute response, the trench a year later).

---

## 5. Asset manifest

### Exists (do not remake)

| Asset | Detail | Status |
|---|---|---|
| `textures/*_doom.png` + `.json` | angler, eel, jelly, kaiju, leviathan, sub — 8 facings × 4–8 frames | DONE |
| `textures/cave_tiles*.png` | 8 mask variants per set | DONE |
| `textures/decor.png` | 32 props (kelp, coral, anemones, tube worms, shells, mushrooms, urchins) | DONE |
| `textures/ore.png` | 9 silhouettes, 3 per resource | DONE |
| `textures/pickups.png`, `shard.png`, `gate.png`, `icons.png` | gameplay + UI | DONE |
| `textures/particles.png`, `snow.png`, `glow.png`, `vignette.png` | FX | DONE |
| `textures/menu_bg.png` | title background — NEREID descending toward the signal, 1920×1080 | DONE |
| `textures/cine_*.png` | nine cinematic key frames, 1280×720 | DONE |
| `portraits/kestrel_*.png`, `vale_*.png` | 6 archive-scan portraits, 1024² | DONE |
| `audio/` | synthesized OST + SFX (7.9 MB) | DONE |
| Story constants | 9 logs, 9 comms, 3 shard lines, 11 cutscenes, 19 codex, 2 endings | DONE |

### Missing

| Asset | Spec | Priority |
|---|---|---|
| HALCYON exterior key art | 1920×1080, broken hull lit from inside — the `ship` motif is the current stand-in | P2 |
| Bloom reveal (partial) | 1920×1080, light/spores/eye only — the `eye` motif is the current stand-in | P2 |
| Refreshed screenshots | 6 store-ready stills from the current build | P2 |
| Sector splash art | 9 × 1920×1080, one per biome | P3 |

### Art pipeline (tools/art)

All key art is procedural Blender + PIL, so it can be regenerated, re-rendered
at any resolution, and re-graded without an image service.

| File | Role |
|---|---|
| `scenekit.py` | shared materials, rock/boulder/creature builders, lights, camera, water volumes |
| `build_cutscene.py` | the nine cinematic motifs (`trench ship shard eye vote warden beacon dawn sever`) |
| `build_portrait.py` | Kestrel helmet bust and Vale lattice bust, three states each |
| `build_title.py` | menu key art: NEREID, signal, trench |
| `compose.py` | bloom, god rays, depth fog, split-tone grade, vignette, chroma, grain, scanlines; `archive_scan()` for portraits |

Regenerate everything:

```sh
for m in trench beacon shard ship eye vote warden dawn sever; do
  blender -b --factory-startup --python tools/art/build_cutscene.py -- \
    --motif $m --width 1920 --height 1080 --samples 64
done
python3 tools/art/compose.py --src /tmp/opencode/cut_final \
  --dst abyssal_frontier/assets/textures --width 1280 --height 720
```

### Frame specs (for any new sprite work)
- Cell: 128 px creatures, 192 px bosses/sub.
- Grid: row = facing (8), column = animation frame.
- Animation minimum: 4 frames idle/swim; bosses 8.
- Alpha: straight, no matte halo.
- Naming: `<species>_doom.png` + `<species>_doom.json` with
  `{cell, columns, rows, order}`.

---

## 6. Integration plan

1. **Portraits** → **DONE.** `cinematic.gd` shows a 132² portrait beside the
   speaker line; `_update_portrait()` maps speaker → character and cutscene →
   state; portraits are hidden for narration-only speakers.
2. **Cutscene frames** → **DONE.** `Cinematic.Stage` loads
   `res://assets/textures/cine_<motif>.png` and draws it with a slow drift and
   a feathered surface-light pulse; when the texture is absent it falls back to
   the original procedural motif, so the cinematics still run from source.
3. **Key art** → **DONE** for the title screen; `menu_bg.png` is now the
   rendered NEREID frame and `AbyssBackground` samples it with linear filtering.
4. **Screenshots** → regenerate from the current build with
   `tests/ScreenshotRunner.tscn`.

---

## 7. Open decisions

- Portrait style: pre-rendered 3D (recommended, matches creatures) vs
  graphic-novel line art (cheaper, matches UI) vs pixel art (matches tiles).
- Do cutscene frames replace the procedural motifs, or layer behind them?
- Is the Bloom ever shown, or kept implied? (Current answer: implied.)
- Desktop-only, or add the touch build before art lock?
