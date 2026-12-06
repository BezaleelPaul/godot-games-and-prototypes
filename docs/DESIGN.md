# ABYSSAL FRONTIER — Design Reference

A 2D top-down deep-sea survival run. You pilot NEREID, a submersible carrying
the uploaded mind of Dr. Imara Vale, descending the Meridian Trench to recover
resonance shards from the lost research vessel HALCYON.

This document is the current implementation, not the intent. Numbers are taken
from the code.

---

## 1. The loop

**Macro (one run, ~30–60 min):**

```
choose contract → sector 1 … sector 9 → final choice at the Abyssal Beacon
```

Each sector: collect **3 resonance shards** → the dive gate unseals → descend.
Between sectors you can spend salvage at a dive station on permanent upgrades.

**Micro (per sector, ~3–6 min):**

```
spawn → scan / explore → locate 3 shard markers → kill or avoid predators
      → collect shards → reach the gate → descend
```

There is also **Open Trench** (free dive, no gate, 148×116 map, 36 enemies) and
**Domains** (optional boss rooms with a shield-pylon mechanic).

---

## 2. Player

| Stat | Base | Notes |
|---|---|---|
| Hull | 100 | +20 per Hull Plating level |
| Oxygen | 100 | drains `0.9 + 0.2 × depth_factor` per second (~111 s at the shelf) |
| Reactor power | 100 | regenerates **1.0/s**; weapons and boost draw from it |
| Speed | 255 px/s | accel 1050, friction 520, boost ×1.85 |
| Light | 560 px cone | warm key + cool spill + depth-scaled scatter |
| Crush depth | 4200 m | +1300 m per Hull Plating level; past it, hull takes damage |

**Verbs:** move (WASD), aim (mouse), fire (Space), cycle weapon (Tab),
sonar ping (Q), toggle lights (L), boost (Shift).

**Movement is manual**, not physics-driven: `_blocked()` samples a capsule
(3 discs, 136×48) along the hull. The ship does not rotate freely — the sprite
counter-rotates and picks one of 8 pre-rendered headings.

---

## 3. Combat

Enemies are contact-damage predators. There are no ranged enemy attacks.

| Enemy | HP | Speed | Contact dmg | Aggro | Role |
|---|---|---|---|---|---|
| Angler | 42 | 140 | 11 | 560 | standard predator |
| Jelly | 30 | 38 | 6 | 160 | drifting hazard |
| Eel | 60 | 105 | 15 | 500 | fast charger |
| Kaiju | 360 | 82 | 26 | 900 | set-piece breacher |
| Leviathan | boss | — | — | — | 2-phase final boss |

HP and damage scale by sector (`+20%`/`+16%` per sector) and by contract.
Elites get `×2.3` HP, `×1.35` damage, `×1.12` speed.

**Enemy counts per sector:** 5, 8, 11, 14, 16, 15, 18, 20, 0 (core).

**Aggro** is multiplied by:
- light on/off (`×1.28` lit, `×0.82` dark)
- hull noise: `×(1 + noise × 0.55)` — boosting and sonar make you loud
- contract modifier (`×1.15` to `×1.4`)

### Weapons

| Weapon | Power cost | Cooldown | Behaviour |
|---|---|---|---|
| Torpedo | 12 | 0.44 s | 25 damage (+8/level), straight shot |
| Scatter Burst | 9 | 0.78 s | 7 pellets in a 30° arc |
| Arc Lance | 20 | 2.2 s | heavy single hit |
| Deep Charge | 14 | 1.25 s | placed mine |

Boost drains **6 power/s**; a sonar ping costs 20 (minus Echo Array). Every
non-movement verb now competes for the same 100-point pool.

Shots cost reactor power, which regenerates at 1.5/s. Firing continuously
drains you; the intended tension is burst-fire vs. reserve for defence.

### Damage to the player

Contact damage, vents (thermal, +35–40% in hot biomes), crush damage past the
hull's rated depth. Hull 0 = death → retry from the sector checkpoint
(`Iron Dive` disables retries and adds +25% resonance).

---

## 4. Progression

Two separate trees.

### 4a. Permanent upgrades (salvage, at dive stations)

| Track | Levels | Effect | Total cost |
|---|---|---|---|
| Hull Plating | 4 | +20 max hull | ferrite/crystal, 10→42 + crystal 18 |
| Oxygen Tanks | 4 | +20 max O₂ | bio/ferrite/crystal |
| Reactor Cell | 4 | +20 max power | crystal/ferrite/bio |
| Warhead | 4 | +8 torpedo damage | ferrite/crystal/bio |
| Thrusters | 4 | +8% speed | ferrite/bio/crystal |
| Floodlamp | 3 | +18% light radius | bio/crystal |

### 4b. Resonance evolutions (per run, drafted on surge)

`XP_BASE = 30`, `XP_GROWTH = 1.20` — the bar grows ×1.2 per tier. Shards
grant 30 XP and kills 14, so the first evolution lands inside sector 1. Each surge
grants **one boon draft** from 18 options across 3 rarities:

**Common:** Overcharge (+18% torpedo dmg), Autoloader (−10% cycle), Vector
Thrusters (+8% speed), CO2 Recycler (−12% O₂), Cold Fusion (+0.9 power/s),
Scavenger (+35% extra salvage), Afterburner, Lumen Array (+15% light),
Tractor Coil (+70 pickup radius).

**Rare:** Ablative Plating (−7% damage taken), Bio-Siphon (+4 hull per kill),
Targeting Lattice (+12% crit), Predator's Mark (+15% resonance), Blood in the
Water (+6% dmg per 10% hull missing), Rupture Field (kills shockwave).

**Epic:** Echo Array (sonar shocks), Split Warhead (extra torpedo), Resonance
Aegis (shield every 36 s).

XP sources: kills, shards, ore, and codex discoveries.

### 4c. Contracts (pre-run modifier)

| Contract | Modifiers |
|---|---|
| Standard | baseline |
| Ghost Protocol | +80% XP, ×1.4 aggro, −20% hull, elites |
| Prospector's Gambit | +50% salvage, +40% ore, +25% enemy damage |
| Dark Run | +50% XP, +30% O₂ drain, light ×0.7 |
| Wreck Diver | elites everywhere, 2.5× resonance from them |

---

## 5. World

**9 sectors, 0 → 8,000 m.** Each has a biome palette, enemy pool, hazards,
flora density, current, and a one-line brief.

| # | Sector | Depth | Enemies | Trait |
|---|---|---|---|---|
| 1 | The Sunlit Shelf | 0 m | angler | current, light 108% |
| 2 | The Kelp Maze | 350 m | angler, jelly | dense flora |
| 3 | The Grand Reef | 1,000 m | jelly, angler | updraft, jelly blooms |
| 4 | The Midnight Trench | 1,900 m | angler, eel, jelly | predators active |
| 5 | The Volcanic Rift | 2,900 m | angler, jelly, eel | thermal +35% |
| 6 | The Lost River | 4,100 m | eel, jelly | brine current |
| 7 | The Silent Void | 5,200 m | angler, eel | apex lifeform |
| 8 | The Crystal Hollow | 6,400 m | jelly, eel, angler | light 125%, resonance amplified |
| 9 | The Abyssal Core | 7,700 m | — | the Warden (Leviathan) |

**Generation** (`LevelGenerator`, 48 px cells):
- rooms and wiggly corridors between waypoints (guaranteed connected path)
- **ravines**: 1–2 meandering wide trenches per sector
- **basins**: 2–4 open clearings with noisy rims
- erosion pass for organic edges
- points of interest: 3 shards (each guarded by a tethered predator), ore, hazards, pickups, enemies, wreck

**POIs:** shards (carved pocket so never buried), ore nodes (drop
ferrite/crystal/bio), hazard vents, bubble plants, wrecks (salvage + logs),
lifepods, save pods, landmarks (named places, codex), domain gates (boss rooms).

**Rendering:** the cave is an occupancy field shaded once at load into a rock
texture; collision stays on the grid.

---

## 6. Stealth, pressure and the mythic

These are the newest systems and the least connected to the economy.

- **Noise:** boosting and fast movement raise `player.noise` (decays 0.55/s).
  Enemy aggro scales with it. **A sonar ping sets noise to 1.0 and wakes every
  predator within 1,100 px** — scanning has a cost.
- **Light:** lights off lowers aggro but blinds you; the lamp is your only
  real vision.
- **Pressure:** rated depth = 4200 + 1300 × hull level. Past it, damage per
  second = `0.8 + (depth − rating)/900`.
- **The Pale Choir** (sector 5+): a phantom that phases through rock, is
  invisible to sonar, dissolves in your lamp, and drains O₂ if it reaches you.
- **Underworld glow** (sector 4+): a wandering violet light that lights nothing
  you can reach.

---

## 7. Meta and endings

- **Endings:** at the beacon, two choices — *Ignite the Beacon* (DAWN) or
  *Sever the Signal* (SILENCE). No cancel.
- **Save:** run state is checkpointed per sector; meta tracks best tier,
  codex, archive entries, endings seen.
- **Codex:** 19 entries unlocked by discovery.
- **Iron Dive:** no retries, +25% resonance, permanent record.

---

## 8. Presentation

- **Art:** pre-rendered 3D turntables for all six creatures and the hull
  (8 headings), rendered in Blender; biome-tinted rock; rendered props.
- **Audio:** 26 SFX (5 synthesised: hull impact, scrape, creak, engine loop,
  sonar echo) + 7 music tracks; engine loop pitch follows speed.
- **HUD:** hull/O₂/power/resonance, objective, depth+sector, sonar map,
  salvage, weapon/sonar cooldowns, comms.

---

## 9. Known design tensions

The original tensions, and what has been done about them:

| Tension | Status |
|---|---|
| Danger is sparse | **Partly.** Shards now carry a guardian, so the mandatory route is contested. Roaming density is still 5–20. |
| Objectives uncontested | **Fixed for shards.** A predator within 430 px tethers the crystal; a battery cache sits in each lair so a drained player is not soft-locked. |
| Resources don't bind | **Fixed.** Regen 1.0/s, torpedo 12, boost 6/s, sonar 20 — all one pool. |
| Objective never varies | **Open.** Still 3 shards → gate; no mid-sector event. |
| No mastery curve | **Fixed for the angler.** Wind-up 0.55 s, lunge 2.6×, 1.2 s recovery at +60% damage taken. The dodge/punish window now exists in sector 1. |
| Progression back-loaded | **Fixed.** 30 XP shards / 14 XP kills against a 36 XP first tier. |
| New systems decorative | **Open.** Noise/light drive aggro, but pressure, Choir and Glow still pay nothing. |

### Still open

- One event per sector (swarm, collapse, leviathan pass, blackout).
- Extraction that takes time and emits noise.
- Directional damage cones (damage only inside the facing arc).
- A `BalanceProfile` resource so tuning does not touch code.
- Choir/Underworld interlock: silence routes, sound-as-information.
- Three-key beacon ending that changes the next run's rules.
