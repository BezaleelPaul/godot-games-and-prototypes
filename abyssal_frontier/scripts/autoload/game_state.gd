extends Node
## Global game state: persistent run data, meta progression, settings, input.

signal settings_changed()
signal resources_changed()
signal xp_changed()
signal boons_changed()
signal tier_reached(tier: int)

const SAVE_PATH := "user://abyssal_run.json"
const META_PATH := "user://abyssal_meta.json"
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_VERSION := 2

const RESOURCE_NAMES := {
	"ferrite": "FERRITE",
	"crystal": "CRYSTAL",
	"bio": "BIO-GEL",
}

const RESOURCE_COLORS := {
	"ferrite": Color(0.72, 0.78, 0.83),
	"crystal": Color(0.55, 0.86, 1.0),
	"bio": Color(0.55, 1.0, 0.62),
}

const SECTORS := [
	# 01 — the last light
	{
		"name": "THE SUNLIT SHELF",
		"code": "SECTOR 01",
		"biome": "shelf",
		"depth_start": 0.0,
		"depth_end": 350.0,
		"size": Vector2i(68, 50),
		"base": Color(0.035, 0.17, 0.21),
		"rock": Color(0.09, 0.28, 0.31),
		"accent": Color(0.35, 0.95, 0.9),
		"water": Color(0.02, 0.09, 0.13),
		"clear": Color(0.018, 0.07, 0.09),
		"tint": Color(0.95, 0.97, 0.96),
		"enemies": ["angler"],
		"enemy_count": 5,
		"hazards": 2,
		"ore": 18,
		"flora": 0.3,
		"cores": 3,
		"wrecks": 1,
		"current": Vector2(6, 0),
		"light": 1.08,
		"bubble_plants": 2,
		"trait": "CURRENT  0.1 M/S  //  LIGHT 108%",
		"ambient": "shelf",
		"brief": "The last sunlight dies above you. Follow the trench down.",
	},
	# 02 — kelp forest: dense flora, drifting current, ambushes
	{
		"name": "THE KELP MAZE",
		"code": "SECTOR 02",
		"biome": "kelp",
		"depth_start": 350.0,
		"depth_end": 1000.0,
		"size": Vector2i(72, 54),
		"base": Color(0.045, 0.16, 0.10),
		"rock": Color(0.10, 0.26, 0.14),
		"accent": Color(0.55, 0.95, 0.55),
		"water": Color(0.02, 0.08, 0.05),
		"clear": Color(0.012, 0.055, 0.035),
		"tint": Color(0.86, 0.95, 0.84),
		"enemies": ["angler", "jelly"],
		"enemy_count": 8,
		"hazards": 4,
		"ore": 23,
		"flora": 1.1,
		"cores": 3,
		"wrecks": 1,
		"current": Vector2(16, 0),
		"light": 0.94,
		"bubble_plants": 4,
		"trait": "CURRENT  0.4 M/S  //  DENSE FLORA",
		"ambient": "kelp",
		"brief": "The kelp grows toward something. Follow the shard, not the light.",
	},
	# 03 — grand reef: open water, jelly blooms
	{
		"name": "THE GRAND REEF",
		"code": "SECTOR 03",
		"biome": "reef",
		"depth_start": 1000.0,
		"depth_end": 1900.0,
		"size": Vector2i(76, 58),
		"base": Color(0.04, 0.11, 0.19),
		"rock": Color(0.10, 0.19, 0.28),
		"accent": Color(0.45, 0.75, 1.0),
		"water": Color(0.015, 0.05, 0.09),
		"clear": Color(0.01, 0.035, 0.065),
		"tint": Color(0.85, 0.90, 0.98),
		"enemies": ["jelly", "angler"],
		"enemy_count": 11,
		"hazards": 5,
		"ore": 25,
		"flora": 0.85,
		"cores": 3,
		"wrecks": 1,
		"current": Vector2(0, -12),
		"light": 1.0,
		"bubble_plants": 3,
		"trait": "UPDRAFT  0.3 M/S  //  JELLY BLOOMS",
		"ambient": "reef",
		"brief": "Jelly blooms drift between the spires. Something is still collecting.",
	},
	# 04 — midnight trench: the dark, the anglers
	{
		"name": "THE MIDNIGHT TRENCH",
		"code": "SECTOR 04",
		"biome": "trench",
		"depth_start": 1900.0,
		"depth_end": 2900.0,
		"size": Vector2i(80, 62),
		"base": Color(0.015, 0.10, 0.17),
		"rock": Color(0.055, 0.17, 0.23),
		"accent": Color(0.3, 0.85, 1.0),
		"water": Color(0.008, 0.04, 0.08),
		"clear": Color(0.005, 0.025, 0.04),
		"tint": Color(0.72, 0.80, 0.86),
		"enemies": ["angler", "eel", "jelly"],
		"enemy_count": 14,
		"hazards": 8,
		"ore": 27,
		"flora": 0.75,
		"cores": 3,
		"wrecks": 1,
		"current": Vector2.ZERO,
		"light": 0.9,
		"bubble_plants": 0,
		"trait": "LIGHT 90%  //  PREDATORS ACTIVE",
		"ambient": "trench",
		"brief": "Pressure mounts. The creatures here make their own light.",
	},
	# 05 — volcanic rift: heat, dry rock, thermal vents
	{
		"name": "THE VOLCANIC RIFT",
		"code": "SECTOR 05",
		"biome": "rift",
		"depth_start": 2900.0,
		"depth_end": 4100.0,
		"size": Vector2i(84, 66),
		"base": Color(0.10, 0.045, 0.055),
		"rock": Color(0.19, 0.075, 0.065),
		"accent": Color(1.0, 0.55, 0.25),
		"water": Color(0.05, 0.015, 0.025),
		"clear": Color(0.035, 0.012, 0.02),
		"tint": Color(0.88, 0.68, 0.66),
		"enemies": ["angler", "jelly", "eel"],
		"enemy_count": 16,
		"hazards": 13,
		"ore": 29,
		"flora": 0.35,
		"cores": 3,
		"wrecks": 1,
		"current": Vector2(12, 0),
		"light": 1.0,
		"hazard_damage": 1.35,
		"vent_tint": Color(1.0, 0.45, 0.18),
		"bubble_plants": 0,
		"trait": "THERMAL DAMAGE +35%  //  VENTS ACTIVE",
		"kaiju": 1,
		"ambient": "rift",
		"brief": "The hull groans. Magma bleeds through the trench walls.",
	},
	# 06 — lost river: brine current, bones, the vote
	{
		"name": "THE LOST RIVER",
		"code": "SECTOR 06",
		"biome": "river",
		"depth_start": 4100.0,
		"depth_end": 5200.0,
		"size": Vector2i(88, 68),
		"base": Color(0.05, 0.07, 0.06),
		"rock": Color(0.13, 0.14, 0.11),
		"accent": Color(0.75, 0.85, 0.45),
		"water": Color(0.02, 0.035, 0.03),
		"clear": Color(0.015, 0.03, 0.025),
		"tint": Color(0.80, 0.86, 0.76),
		"enemies": ["eel", "jelly"],
		"enemy_count": 15,
		"hazards": 7,
		"ore": 26,
		"flora": 0.55,
		"cores": 3,
		"wrecks": 2,
		"current": Vector2(-26, 6),
		"light": 0.95,
		"vent_tint": Color(0.6, 0.9, 0.5),
		"bubble_plants": 0,
		"trait": "BRINE CURRENT  0.6 M/S",
		"kaiju": 1,
		"city": 1,
		"ambient": "river",
		"brief": "A river of brine runs uphill. Something followed the Halcyon here.",
	},
	# 07 — silent void: crushing dark, apex leviathan
	{
		"name": "THE SILENT VOID",
		"code": "SECTOR 07",
		"biome": "void",
		"depth_start": 5200.0,
		"depth_end": 6400.0,
		"size": Vector2i(92, 72),
		"base": Color(0.035, 0.025, 0.09),
		"rock": Color(0.10, 0.08, 0.18),
		"accent": Color(0.70, 0.55, 1.0),
		"water": Color(0.015, 0.01, 0.045),
		"clear": Color(0.01, 0.006, 0.028),
		"tint": Color(0.60, 0.58, 0.82),
		"enemies": ["angler", "eel"],
		"enemy_count": 18,
		"hazards": 5,
		"ore": 30,
		"flora": 0.25,
		"cores": 3,
		"wrecks": 2,
		"current": Vector2.ZERO,
		"light": 0.85,
		"apex": true,
		"hazard_damage": 1.2,
		"bubble_plants": 0,
		"trait": "LIGHT 85%  //  APEX LIFEFORM",
		"kaiju": 1,
		"ambient": "void",
		"brief": "Nothing should live here. Something vast is passing through.",
	},
	# 08 — crystal hollow: reflected light, remembered sound
	{
		"name": "THE CRYSTAL HOLLOW",
		"code": "SECTOR 08",
		"biome": "crystal",
		"depth_start": 6400.0,
		"depth_end": 7700.0,
		"size": Vector2i(88, 70),
		"base": Color(0.03, 0.09, 0.12),
		"rock": Color(0.09, 0.20, 0.26),
		"accent": Color(0.55, 1.0, 0.95),
		"water": Color(0.012, 0.045, 0.06),
		"clear": Color(0.008, 0.035, 0.05),
		"tint": Color(0.82, 0.94, 0.98),
		"enemies": ["jelly", "eel", "angler"],
		"enemy_count": 20,
		"hazards": 9,
		"ore": 32,
		"flora": 0.45,
		"cores": 3,
		"wrecks": 1,
		"current": Vector2.ZERO,
		"light": 1.25,
		"hazard_damage": 1.15,
		"vent_tint": Color(0.55, 0.9, 1.0),
		"bubble_plants": 2,
		"trait": "LIGHT 125%  //  RESONANCE AMPLIFIED",
		"kaiju": 1,
		"city": 1,
		"ambient": "crystal",
		"brief": "The crystals hold every sound. Listen — the trench is remembering.",
	},
	# 09 — the abyssal core: the warden
	{
		"name": "THE ABYSSAL CORE",
		"code": "SECTOR 09",
		"biome": "core",
		"depth_start": 7700.0,
		"depth_end": 8000.0,
		"size": Vector2i(52, 40),
		"base": Color(0.18, 0.055, 0.10),
		"rock": Color(0.32, 0.11, 0.16),
		"accent": Color(1.0, 0.38, 0.45),
		"water": Color(0.075, 0.018, 0.035),
		"clear": Color(0.025, 0.006, 0.012),
		"tint": Color(0.92, 0.60, 0.66),
		"enemies": [],
		"enemy_count": 0,
		"hazards": 4,
		"ore": 8,
		"flora": 0.5,
		"cores": 0,
		"wrecks": 0,
		"current": Vector2.ZERO,
		"light": 1.0,
		"hazard_damage": 1.4,
		"vent_tint": Color(1.0, 0.4, 0.2),
		"bubble_plants": 0,
		"trait": "THERMAL DAMAGE +40%  //  THE WARDEN",
		"ambient": "core",
		"brief": "The source of the signal. The Leviathan is waiting.",
	},
]

## Free-exploration mode: one huge contiguous trench, no gate, no objective.
const OPEN_MAP := {
	"name": "THE OPEN TRENCH",
	"code": "FREE DIVE",
	"biome": "open",
	"depth_start": 0.0,
	"depth_end": 8000.0,
	"size": Vector2i(148, 116),
	"base": Color(0.03, 0.10, 0.13),
	"rock": Color(0.08, 0.20, 0.23),
	"accent": Color(0.45, 0.95, 0.85),
	"water": Color(0.015, 0.06, 0.08),
	"clear": Color(0.012, 0.05, 0.065),
	"tint": Color(0.86, 0.94, 0.94),
	"enemies": ["angler", "jelly", "eel"],
	"enemy_count": 36,
	"hazards": 22,
	"ore": 70,
	"flora": 1.0,
	"cores": 0,
	"wrecks": 8,
	"bubble_plants": 12,
	"current": Vector2.ZERO,
	"light": 1.0,
	"kaiju": 2,
	"city": 1,
	"ambient": "open",
	"trait": "FREE EXPLORATION  //  NO GATE",
	"brief": "No objective. No gate. The whole trench is yours to map.",
}

const UPGRADES := [
	{
		"id": "hull", "name": "HULL PLATING", "max": 4,
		"desc": "+20 maximum hull integrity.",
		"costs": [{"ferrite": 10}, {"ferrite": 18, "crystal": 4}, {"ferrite": 28, "crystal": 10}, {"ferrite": 42, "crystal": 18}],
	},
	{
		"id": "o2", "name": "OXYGEN TANKS", "max": 4,
		"desc": "+20 maximum oxygen capacity.",
		"costs": [{"bio": 8}, {"bio": 14, "ferrite": 8}, {"bio": 22, "crystal": 6}, {"bio": 32, "crystal": 12}],
	},
	{
		"id": "battery", "name": "REACTOR CELL", "max": 4,
		"desc": "+20 maximum power capacity.",
		"costs": [{"crystal": 6}, {"crystal": 12, "ferrite": 10}, {"crystal": 20, "ferrite": 18}, {"crystal": 30, "bio": 14}],
	},
	{
		"id": "damage", "name": "WARHEAD", "max": 4,
		"desc": "+8 torpedo damage.",
		"costs": [{"ferrite": 12}, {"ferrite": 20, "crystal": 6}, {"ferrite": 30, "crystal": 14}, {"crystal": 26, "bio": 18}],
	},
	{
		"id": "engine", "name": "THRUSTERS", "max": 4,
		"desc": "+8% maximum speed.",
		"costs": [{"ferrite": 8, "bio": 4}, {"ferrite": 16, "crystal": 5}, {"ferrite": 24, "crystal": 12}, {"ferrite": 34, "crystal": 20}],
	},
	{
		"id": "lamp", "name": "FLOODLAMP", "max": 3,
		"desc": "+18% light radius. See deeper.",
		"costs": [{"bio": 6, "crystal": 4}, {"bio": 12, "crystal": 10}, {"bio": 20, "crystal": 18}],
	},
]

## Descent contracts give each run a different risk/reward identity.
const CONTRACTS := [
	{
		"id": "standard", "name": "STANDARD DESCENT", "tag": "BALANCED",
		"desc": "Institute baseline. Full hull, standard salvage and resonance yield.",
		"mods": {"xp": 1.0, "salvage": 1.0, "enemy_hp": 1.0, "enemy_dmg": 1.0,
			"o2": 1.0, "hull": 1.0, "ore": 0.0, "elites": 0, "aggro": 1.0, "light": 1.0},
	},
	{
		"id": "ghost", "name": "GHOST PROTOCOL", "tag": "HIGH RISK // HIGH RESONANCE",
		"desc": "+80% resonance. Predators track you 40% further and hull plating is 20% thinner.",
		"mods": {"xp": 1.8, "salvage": 1.0, "enemy_hp": 1.15, "enemy_dmg": 1.15,
			"o2": 1.0, "hull": 0.8, "ore": 0.0, "elites": 1, "aggro": 1.4, "light": 1.0},
	},
	{
		"id": "prospector", "name": "PROSPECTOR'S GAMBIT", "tag": "SALVAGE",
		"desc": "+50% salvage, +40% ore nodes. Predators hit 25% harder.",
		"mods": {"xp": 1.0, "salvage": 1.5, "enemy_hp": 1.0, "enemy_dmg": 1.25,
			"o2": 1.0, "hull": 1.0, "ore": 0.4, "elites": 0, "aggro": 1.0, "light": 1.0},
	},
	{
		"id": "dark", "name": "DARK RUN", "tag": "SURVIVAL",
		"desc": "Oxygen drains 30% faster and floodlights are dimmed. +50% resonance.",
		"mods": {"xp": 1.5, "salvage": 1.1, "enemy_hp": 1.0, "enemy_dmg": 1.0,
			"o2": 1.3, "hull": 1.0, "ore": 0.0, "elites": 0, "aggro": 1.0, "light": 0.7},
	},
	{
		"id": "wreck", "name": "WRECK DIVER", "tag": "GREED",
		"desc": "Elite predators roam every sector. They drop more salvage and 2.5x resonance.",
		"mods": {"xp": 1.2, "salvage": 1.2, "enemy_hp": 1.1, "enemy_dmg": 1.1,
			"o2": 1.0, "hull": 1.0, "ore": 0.2, "elites": 2, "aggro": 1.15, "light": 1.0},
	},
]

## Resonance evolutions drafted on every surge. One stack per pick.
const BOONS := [
	{"id": "overcharge", "name": "OVERCHARGE", "max": 5, "rarity": 1,
		"desc": "+18% torpedo damage."},
	{"id": "autoloader", "name": "AUTOLOADER", "max": 4, "rarity": 1,
		"desc": "-10% weapon cycle time for every armament."},
	{"id": "thrusters", "name": "VECTOR THRUSTERS", "max": 4, "rarity": 1,
		"desc": "+8% top speed."},
	{"id": "recycler", "name": "CO2 RECYCLER", "max": 4, "rarity": 1,
		"desc": "-12% oxygen drain."},
	{"id": "cell", "name": "COLD FUSION CELL", "max": 3, "rarity": 1,
		"desc": "+0.9 reactor power regenerated per second."},
	{"id": "scavenger", "name": "SCAVENGER PROTOCOL", "max": 3, "rarity": 1,
		"desc": "Salvage pickups have a 35% chance to yield an extra unit."},
	{"id": "afterburner", "name": "AFTERBURNER", "max": 3, "rarity": 1,
		"desc": "Boost drains 20% less power and is 6% faster."},
	{"id": "lumen", "name": "LUMEN ARRAY", "max": 3, "rarity": 1,
		"desc": "+15% floodlight reach."},
	{"id": "magnet", "name": "TRACTOR COIL", "max": 2, "rarity": 1,
		"desc": "+70 pickup attraction radius."},
	{"id": "plating", "name": "ABLATIVE PLATING", "max": 4, "rarity": 2,
		"desc": "-7% incoming hull damage."},
	{"id": "siphon", "name": "BIO-SIPHON", "max": 4, "rarity": 2,
		"desc": "Recover 4 hull per predator killed."},
	{"id": "marksman", "name": "TARGETING LATTICE", "max": 3, "rarity": 2,
		"desc": "+12% critical chance. Crits deal double damage."},
	{"id": "predator", "name": "PREDATOR'S MARK", "max": 3, "rarity": 2,
		"desc": "+15% resonance gained."},
	{"id": "laststand", "name": "BLOOD IN THE WATER", "max": 2, "rarity": 2,
		"desc": "+6% damage for every 10% hull missing."},
	{"id": "shockwave", "name": "RUPTURE FIELD", "max": 3, "rarity": 2,
		"desc": "Kills release a 12-damage shockwave."},
	{"id": "echo", "name": "ECHO ARRAY", "max": 2, "rarity": 3,
		"desc": "Sonar costs less and shocks nearby predators for 25 damage."},
	{"id": "multishot", "name": "SPLIT WARHEAD", "max": 2, "rarity": 3,
		"desc": "Fire an additional torpedo in a spread."},
	{"id": "aegis", "name": "RESONANCE AEGIS", "max": 3, "rarity": 3,
		"desc": "A shield absorbs one hit every 36s. -7s per stack."},
]

## Story fragments recovered on entering a sector. Order matches SECTORS.
const STORY_LOGS := [
	{
		"title": "BLACK BOX 01 // THE LAST TRANSMISSION",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "Day 41. The trench is answering us. Not an echo. A pattern, repeating every ninety-one seconds — the same interval as a human heartbeat. Command says it is geological. I have stopped believing Command.",
	},
	{
		"title": "BLACK BOX 02 // THE KELP REMEMBERS",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "Day 12. The kelp here grows toward the shards, not the light. We lowered a lantern into the maze and every frond turned to follow the dark. Martins says it is phototaxis. I say the trench is teaching the plants to point.",
	},
	{
		"title": "BLACK BOX 03 // THE CUTTING CREW",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "We cut the first resonance shard from the trench wall today. It was warm. It was already shaped like a key. Elias says the ship's core is singing in the same key. I told him not to write that down. He wrote it down.",
	},
	{
		"title": "BLACK BOX 04 // THE THING IN THE RIFT",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "The rift opened under us at 3,100 metres. Something looked back. It did not attack. It simply rose until its eye filled the viewport, and then it went down again. The crew has stopped sleeping. We are not the first visitors. We may be the first to be noticed.",
	},
	{
		"title": "BLACK BOX 05 // THE BRINE ROAD",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "Day 26. The Lost River runs uphill here, a river of salt heavier than the sea. The Halcyon's wake carved channels into it that are still there. We followed them to the shard field. Something followed us the whole way, close enough to touch the hull. It left a single tooth in the airlock.",
	},
	{
		"title": "BLACK BOX 06 // THE VOTE",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "Seven for the surface. Five for the door. In the end the hull made the decision for us. The shards are the only thing keeping the pressure seam sealed, and the seam is the only thing keeping the Bloom asleep. If you are reading this, you are already deeper than we ever planned to go.",
	},
	{
		"title": "BLACK BOX 07 // THE WARDEN",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "The Leviathan is not guarding a treasure. It is holding a door shut. I have copied what is left of me into the NEREID so that someone can make the choice we could not. Light the beacon and the surface will come running. Cut the signal and the trench keeps its secret. Both are a kind of mercy. Choose deliberately.",
	},
	{
		"title": "BLACK BOX 08 // THE HOLLOW",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "Day 39. The crystals in the Hollow hold sound for hours. Last night I heard the crew's voices in them — the vote, played back in facets. NEREID says it is resonance, not memory. I have stopped caring about the difference.",
	},
	{
		"title": "BLACK BOX 09 // LAST ENTRY",
		"speaker": "HALCYON // DR. IMARA VALE",
		"text": "If you are reading this, Kestrel, you went further than any of us. The Core is open. The warden is waiting. Whatever you choose, choose it as yourself — not as my child, not as the Institute's pilot. I am proud of whoever is holding this log.",
	},
]

## Radio lines spoken by Vale's uploaded fragment as the dive unfolds.
const SECTOR_COMMS := [
	"NEREID, this is Vale. If you can hear me, the Halcyon's black box is still transmitting. So am I — a copy, at least. Follow the shards down.",
	"The kelp is watching you, Kestrel. Not metaphorically. Fronds do not track a current. Follow the shard.",
	"They are not debris. The shards were cut from the Halcyon's resonance core. Every one you recover brings the rest of the ship back online.",
	"We woke something in the rift. It has been down here longer than this trench has had a name. Do not mistake patience for kindness.",
	"The hull is rated for pressure, not for geology. That heat is older than the trench. Keep moving.",
	"The Lost River is a brine current. It will carry you if you let it. The Halcyon's last dive log is somewhere on that riverbed.",
	"The crew stopped answering thirty-one years ago. I kept recording. I think I finally understand what they chose.",
	"The Hollow remembers sound. Do not waste your breath — but if you have anything to say to me, say it now.",
	"Whatever waits in the Core is not a monster guarding gold. It is a warden holding a door. What you do with that door is yours to decide.",
]

const SHARD_COMMS := [
	"That shard is warm. It remembers being part of a ship.",
	"The trench is listening now. Hurry.",
	"Gate unsealed. Whatever you do next, do it on purpose.",
]

## Named places. Each landmark is assigned one of these, GTA-style.
const PLACE_NAMES := {
	"arch": ["THE DROWNED ARCH", "MERIDIAN GATE", "THE STONE THROAT", "VALE'S PASSAGE"],
	"kelp": ["THE HANGING GARDENS", "LANTERN KELP FIELD", "THE GREEN CATHEDRAL", "SHARDROOT GROVE"],
	"reef": ["CORAL VEIL", "THE SINGING REEF", "BLOOM TERRACE", "HALCYON'S GARDEN"],
	"rift": ["THE GLASS FURNACE", "MAGMA THROAT", "THE RED CHIMNEYS", "EMBERWELL"],
	"river": ["THE FERRYMAN'S REST", "BRINE ROAD", "THE BONE CROSSING", "SALTWAKE HOLLOW"],
	"void": ["THE LONG SILENCE", "LEVIATHAN'S GRAVE", "THE UNLIT REACH", "THE COUNTING DARK"],
	"crystal": ["THE HOLLOW CHOIR", "GLASS MEMORY", "THE RESONANCE VAULT", "FACET GARDEN"],
	"core": ["THE WARDEN'S DOOR", "ABYSSAL THRESHOLD", "THE LAST LIGHT", "SEAM OF THE BLOOM"],
	"city": ["NEO-MERIDIAN", "THE DROWNED ARCOLOGY", "ATLANTIS SPIRE", "THE GLASS CITY"],
}

## NEREID codex. Scanning a species, structure or formation logs it here.
## Scans grant resonance the first time; entries persist across runs.
const CODEX := {
	"angler": {"title": "FAUNA // LANTERN ANGLER",
		"text": "A resident ambusher that hunts by silhouette. Its lure mimics a drifting spore until you are close enough to matter. Blind it with sonar and it loses you.", "res": 16.0},
	"jelly": {"title": "FAUNA // RESONANT JELLY",
		"text": "A colony organism that stores charge in its bell. Harmless at distance, lethal in a bloom. The Halcyon tagged them as passive resonance sinks, then stopped tagging them.", "res": 16.0},
	"eel": {"title": "FAUNA // TRENCH EEL",
		"text": "A lunging predator that telegraphs with a red line before it strikes. Evolved for bursts, not chases. Break line of sight and it will not follow far.", "res": 20.0},
	"apex": {"title": "FAUNA // APEX LEVIATHAN",
		"text": "The Silent Void's roaming giant. It is not hunting; it is patrolling a boundary older than the trench. Do not fire unless you are certain you can finish it.", "res": 60.0},
	"bubble_plant": {"title": "FLORA // VESICANT BLOOM",
		"text": "A gas-pod cluster growing on trench shelves. It vents breathable oxygen when disturbed by a hull's wake — the trench's only act of hospitality.", "res": 14.0},
	"wreck": {"title": "STRUCTURE // DERELICT HULL",
		"text": "A Halcyon tender, lost before the final descent. Its cargo scattered on impact; its beacon still blinks a code no one is left to answer.", "res": 24.0},
	"lifepod": {"title": "STRUCTURE // LIFEPOD SHELTER",
		"text": "An emergency pod anchored to the trench wall. Its scrubbers still work: oxygen and reactor power refill in its lee. A place to breathe, not to stay.", "res": 22.0},
	"leviathan": {"title": "FAUNA // THE WARDEN",
		"text": "The Leviathan in the Core. It is not a guardian in the mythic sense — it is a seal. Its body is the last thing holding the Bloom behind the door.", "res": 80.0},
	"landmark_arch": {"title": "GEOLOGY // SUNKEN ARCH",
		"text": "A natural arch, or a doorway worn down by ten thousand years of current. The Halcyon's geologists argued about which. The argument is in the archive.", "res": 16.0},
	"landmark_kelp": {"title": "FLORA // KELP SPIRE",
		"text": "Towering kelp that tracks the resonance shards rather than the sun. Its holdfasts grow around shard fractures in the rock.", "res": 18.0},
	"landmark_reef": {"title": "GEOLOGY // CORAL ARCH",
		"text": "Coral that calcified around something metallic. The reef does not grow on wrecks by accident; it grows where the current carries the most sound.", "res": 18.0},
	"landmark_rift": {"title": "GEOLOGY // THERMAL CHIMNEY",
		"text": "A vent older than the trench walls. Its heat feeds the Rift's fauna and its plume drowns sonar for a hundred metres.", "res": 20.0},
	"landmark_river": {"title": "FOSSIL // BRINE FOSSIL",
		"text": "The ribcage of something that swam the Lost River before the brine turned. The Halcyon crew called it the ferryman.", "res": 24.0},
	"landmark_void": {"title": "FOSSIL // LEVIATHAN SKELETON",
		"text": "A leviathan larger than the warden, dead long enough to become landscape. The living one still patrols past it, as if paying respects.", "res": 30.0},
	"landmark_crystal": {"title": "GEOLOGY // CRYSTAL FORMATION",
		"text": "Crystals that hold sound for hours. Recordings recovered from them match the Halcyon's final thirty-one minutes.", "res": 24.0},
	"landmark_core": {"title": "GEOLOGY // OBSIDIAN PILLARS",
		"text": "Basalt columns ringing the warden's door. Something carved channels into them — or grew up them.", "res": 28.0},
	"kaiju": {"title": "FAUNA // KAIJU-CLASS BREACHER",
		"text": "Something between an animal and a machine, grown in the pressure below the trench and sent up through the seam. Its veins run hot. It does not hunt to eat; it hunts to clear the way for whatever is behind it.", "res": 90.0},
	"landmark_city": {"title": "STRUCTURE // SUNKEN ARCOLOGY",
		"text": "A city older than the Halcyon and far more advanced. Its towers still hold pressure, its windows still light for no one, and its holograms still cycle a language the Institute never translated. Someone lived here. Someone may still be listening.", "res": 40.0},
	"domain_guardian": {"title": "GUARDIAN // DOMAIN WARDEN",
		"text": "A resonance construct grown around a domain altar. It fights in three movements: charge, shield, enrage. The pylons feeding its shield are the only way through — break all three and it kneels.", "res": 70.0},
}

## Cinematic interludes. Slides: {speaker, text, motif}. Motif draws the stage.
const CUTSCENES := {
	"intro": [
		{"motif": "trench", "speaker": "MERIDIAN INSTITUTE // PRE-DIVE RECORD",
			"text": "Thirty-one years ago the research vessel HALCYON descended into the Meridian Trench with forty-one souls aboard. It never surfaced. Its black box is still transmitting."},
		{"motif": "ship", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "I was its chief scientist. I am also its last survivor — most of me. What is left of Imara Vale now lives in the NEREID's guidance core, and it has been waiting a very long time for a pilot."},
		{"motif": "trench", "speaker": "NEREID // CALLSIGN KESTREL",
			"text": "I know your voice, Dr. Vale. It played on every broadcast for a decade. I learned to sleep to it."},
		{"motif": "shard", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Then you know why we are here, Kestrel. The Institute wants its beacon lit. I want my crew's truth recovered. And you — you want to know what your mother chose, at the end."},
		{"motif": "warden", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Descend. Follow my shards down. When we reach the bottom, you and I will finish what the Halcyon started."},
	],
	"to_1": [
		{"motif": "shard", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "First shard secured, and the Halcyon's lights are one step closer to waking. That was the shallow shelf. Below you the kelp grows toward the shards, not the sun — it has been pointing at them for thirty years."},
		{"motif": "trench", "speaker": "NEREID // KESTREL",
			"text": "We cut a ship's heart into keys and let the trench teach the plants to guard them. What else did you teach it, Vale?"},
		{"motif": "eye", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "That is the trouble with curiosity, Kestrel. It always answers."},
	],
	"to_2": [
		{"motif": "ship", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "The reef ahead is where the Halcyon collected its first specimens. Jelly blooms still drift the same spirals our survey drones recorded. The trench keeps its old appointments."},
		{"motif": "shard", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Every shard you recover brings more of the ship back online. The reef's resonance is answering the engines. Listen for a hum under the water — that is the Halcyon, remembering how to be alive."},
	],
	"to_3": [
		{"motif": "eye", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Midnight Trench. Something rose under us here, thirty-one years ago. It looked into the viewport. It did not attack. It was measuring us."},
		{"motif": "trench", "speaker": "NEREID // KESTREL",
			"text": "Measuring us for what?"},
		{"motif": "eye", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "For patience. It has more of it than we ever did. Keep your lights low, Kestrel — some things are drawn to being seen."},
	],
	"to_4": [
		{"motif": "trench", "speaker": "NEREID // KESTREL",
			"text": "Vale, the hull is reading four hundred degrees at the seam. The Rift is bleeding through."},
		{"motif": "ship", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "The Halcyon lost her port vents here. We welded plates over the scars and kept going, because stopping meant admitting the trench had already won. Do not stop, Kestrel."},
	],
	"to_5": [
		{"motif": "vote", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "I need to tell you before you hear it in a log. The crew voted. Seven for the surface. Five for the door. My vote is the reason a ship that could still have left stayed at the bottom."},
		{"motif": "vote", "speaker": "NEREID // KESTREL",
			"text": "You were my mother. I came down here to understand her — not to judge her crew."},
		{"motif": "ship", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Then understand this: the shards hold the seam shut, and the seam holds the Bloom asleep. Every key we cut made the door weaker and the warden louder. I was not brave, Kestrel. I was curious. Learn the difference."},
	],
	"to_6": [
		{"motif": "warden", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "The Silent Void is where the warden keeps its watch. If a shadow passes your viewport and does not turn — do not fire. It is not hunting you. It is counting you."},
		{"motif": "eye", "speaker": "NEREID // KESTREL",
			"text": "Counting me as what?"},
		{"motif": "warden", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "As one more thing that got this far and has to choose. There are not many of us left."},
	],
	"to_7": [
		{"motif": "shard", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "The Crystal Hollow remembers sound. Every voice that died in the Halcyon is still in these facets, waiting to be heard. It is the closest thing to a grave the trench gave us."},
		{"motif": "trench", "speaker": "NEREID // KESTREL",
			"text": "Then I'll listen on the way through. After the Core."},
		{"motif": "warden", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "After the Core, Kestrel, one of us has to be willing to stop recording. Make sure it is me."},
	],
	"to_8": [
		{"motif": "warden", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Below you is the Core, and the thing that holds the seam: the Leviathan. It is not guarding treasure. It is holding a door shut with its own body."},
		{"motif": "beacon", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Destroy it, and the resonance lattice opens. The beacon's question becomes yours to answer — light the signal, or let the trench keep its silence."},
		{"motif": "shard", "speaker": "NEREID // KESTREL",
			"text": "Then I'll answer it. Both of us. That is why I dove."},
	],
	"dawn": [
		{"motif": "beacon", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "The beacon is lit. For the first time in a century, the trench answers with light — and every ship on the surface just heard it."},
		{"motif": "dawn", "speaker": "NEREID // KESTREL",
			"text": "I came down to find the Halcyon, Vale. I am going home with her — her logs, her crew, her truth. All of it."},
		{"motif": "dawn", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Then surface slowly, Kestrel. Your mother will keep talking as long as the lattice holds. This time, the whole world is listening."},
	],
	"sever": [
		{"motif": "sever", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "The lattice is dark. The warden settles back into the rock, and forty-one voices stop broadcasting at last. You just gave a trench its silence back."},
		{"motif": "eye", "speaker": "NEREID // KESTREL",
			"text": "Goodnight, Mom. I'll keep the surface away."},
		{"motif": "sever", "speaker": "HALCYON // DR. IMARA VALE",
			"text": "Some doors are best left closed. Thank you, Kestrel — for letting them rest, and for letting me finally stop recording."},
	],
}

const XP_BASE := 30.0
const XP_GROWTH := 1.20
const XP_BOON_THRESHOLD := 1

var settings := {
	"master": 0.85,
	"music": 0.65,
	"sfx": 0.85,
	"fullscreen": false,
	"shake": true,
	"damage_numbers": true,
	"quality": 2,
	"show_fps": false,
	"glow": false,
}
var meta := {
	"best_depth": 0,
	"runs": 0,
	"kills": 0,
	"victories": 0,
	"total_time": 0.0,
	"best_time": 0.0,
	"best_tier": 0,
	"boons_seen": 0,
	"logs": [],
	"codex": [],
	"places": {},
	"endings": {},
	"iron_victories": 0,
}
var run: Dictionary = {}
var save_path := SAVE_PATH
var meta_path := META_PATH
var settings_path := SETTINGS_PATH
var test_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_settings()
	load_meta()
	_apply_window_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not run.is_empty() and run.get("active", false):
			save_run()
		load_meta()
		save_meta()


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	_actions({
		"move_left": [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)],
		"move_right": [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)],
		"move_up": [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)],
		"move_down": [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)],
		"aim_left": [_axis(JOY_AXIS_RIGHT_X, -1.0)],
		"aim_right": [_axis(JOY_AXIS_RIGHT_X, 1.0)],
		"aim_up": [_axis(JOY_AXIS_RIGHT_Y, -1.0)],
		"aim_down": [_axis(JOY_AXIS_RIGHT_Y, 1.0)],
		"fire": [_key(KEY_SPACE), _mouse(MOUSE_BUTTON_LEFT), _joy(JOY_BUTTON_RIGHT_SHOULDER)],
		"boost": [_key(KEY_SHIFT), _joy(JOY_BUTTON_A)],
		"sonar": [_key(KEY_Q), _joy(JOY_BUTTON_X)],
		"interact": [_key(KEY_E), _joy(JOY_BUTTON_Y)],
		"toggle_light": [_key(KEY_F), _joy(JOY_BUTTON_B)],
		"scan": [_key(KEY_R), _joy(JOY_BUTTON_DPAD_UP)],
		"map": [_key(KEY_M), _joy(JOY_BUTTON_BACK)],
		"weapon_cycle": [_key(KEY_TAB), _joy(JOY_BUTTON_LEFT_SHOULDER)],
		"pause": [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START)],
	})
	_setup_ui_gamepad()


func _setup_ui_gamepad() -> void:
	var ui_defs := {
		"ui_up": [_joy(JOY_BUTTON_DPAD_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)],
		"ui_down": [_joy(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)],
		"ui_left": [_joy(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)],
		"ui_right": [_joy(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)],
		"ui_accept": [_joy(JOY_BUTTON_A)],
		"ui_cancel": [_joy(JOY_BUTTON_B)],
	}
	for action_name in ui_defs:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var existing := []
		for ev in InputMap.action_get_events(action_name):
			existing.append(ev.as_text())
		for ev in ui_defs[action_name]:
			if not existing.has(ev.as_text()):
				InputMap.action_add_event(action_name, ev)


func _actions(defs: Dictionary) -> void:
	for action_name in defs:
		if InputMap.has_action(action_name):
			InputMap.erase_action(action_name)
		InputMap.add_action(action_name, 0.22)
		for ev in defs[action_name]:
			InputMap.action_add_event(action_name, ev)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _joy(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	return e


# ---------------------------------------------------------------- settings

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	for key in settings.keys():
		settings[key] = cfg.get_value("settings", key, settings[key])


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in settings.keys():
		cfg.set_value("settings", key, settings[key])
	cfg.save(settings_path)
	_apply_window_settings()
	settings_changed.emit()


func _apply_window_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want_fullscreen: bool = settings.get("fullscreen", false)
	var mode := DisplayServer.window_get_mode()
	var is_full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if want_fullscreen and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not want_fullscreen and is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


# ---------------------------------------------------------------- meta

func load_meta() -> void:
	if not FileAccess.file_exists(meta_path):
		return
	var f := FileAccess.open(meta_path, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		for key in meta.keys():
			if data.has(key):
				meta[key] = data[key]


func save_meta() -> void:
	var f := FileAccess.open(meta_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(meta, "\t"))


# ---------------------------------------------------------------- run

func sector_data(index: int = -1) -> Dictionary:
	if index < 0:
		index = int(run.get("sector", 0))
	return SECTORS[clampi(index, 0, SECTORS.size() - 1)]


## Depth of the last sector's floor — the bottom of the trench.
func total_depth() -> float:
	return float(SECTORS[SECTORS.size() - 1].get("depth_end", 1000.0))


func sector_index() -> int:
	return clampi(int(run.get("sector", 0)), 0, SECTORS.size() - 1)


func start_new_run(contract_id := "standard", iron := false) -> void:
	var seed_value := int(Time.get_unix_time_from_system()) ^ randi()
	if contract_def(contract_id).is_empty():
		contract_id = "standard"
	run = {
		"version": SAVE_VERSION,
		"active": true,
		"mode": "dive",
		"sector": 0,
		"seed": seed_value,
		"contract": contract_id,
		"iron": iron,
		"resources": {"ferrite": 0, "crystal": 0, "bio": 0},
		"upgrades": {"hull": 0, "o2": 0, "battery": 0, "damage": 0, "engine": 0, "lamp": 0},
		"boons": {},
		"xp": 0.0,
		"xp_next": xp_required(0),
		"xp_total": 0.0,
		"tier": 0,
		"pending_boons": 0,
		"logs": [],
		"intro_played": false,
		"stats": {"kills": 0, "depth": 120.0, "time": 0.0, "shots": 0, "deaths": 0, "cores": 0, "sectors": 0},
		"hull": max_hull(),
		"o2": max_o2(),
		"battery": max_battery(),
		"started": Time.get_unix_time_from_system(),
	}
	meta["runs"] = int(meta.get("runs", 0)) + 1
	save_meta()
	save_run()


func open_map_data() -> Dictionary:
	return OPEN_MAP


## Start a free-exploration run: no gate, no objective, one huge trench.
func start_open_map() -> void:
	start_new_run("standard", false)
	run["mode"] = "open"
	run["intro_played"] = true
	run["stats"]["depth"] = 0.0
	save_run()


func is_open_map() -> bool:
	return String(run.get("mode", "dive")) == "open"


func ensure_run() -> void:
	if run.is_empty():
		load_run()
	if run.is_empty():
		start_new_run()


func has_save() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var data: Variant = _read_json(save_path)
	return data is Dictionary and data.get("active", false) == true


func load_run() -> bool:
	var data: Variant = _read_json(save_path)
	if not (data is Dictionary) or not data.get("active", false):
		return false
	run = data
	# Defensive fill for saves made by older builds.
	run["mode"] = String(run.get("mode", "dive"))
	run["resources"] = _filled(run.get("resources", {}), {"ferrite": 0, "crystal": 0, "bio": 0})
	run["upgrades"] = _filled(run.get("upgrades", {}), {"hull": 0, "o2": 0, "battery": 0, "damage": 0, "engine": 0, "lamp": 0})
	run["stats"] = _filled(run.get("stats", {}), {"kills": 0, "depth": 120.0, "time": 0.0, "shots": 0, "deaths": 0, "cores": 0, "sectors": 0})
	run["sector"] = clampi(int(run.get("sector", 0)), 0, SECTORS.size() - 1)
	if contract_def(String(run.get("contract", "standard"))).is_empty():
		run["contract"] = "standard"
	run["iron"] = bool(run.get("iron", false))
	var boons: Dictionary = run.get("boons", {})
	var clean := {}
	for key in boons:
		if not boon_def(String(key)).is_empty():
			clean[String(key)] = clampi(int(boons[key]), 0, int(boon_def(String(key))["max"]))
	run["boons"] = clean
	run["tier"] = maxi(0, int(run.get("tier", 0)))
	run["xp"] = maxf(0.0, float(run.get("xp", 0.0)))
	run["xp_next"] = maxf(1.0, float(run.get("xp_next", xp_required(int(run["tier"])))))
	run["xp_total"] = maxf(0.0, float(run.get("xp_total", 0.0)))
	run["pending_boons"] = maxi(0, int(run.get("pending_boons", 0)))
	if not (run.get("logs", []) is Array):
		run["logs"] = []
	run["intro_played"] = bool(run.get("intro_played", false))
	run["hull"] = float(run.get("hull", max_hull()))
	run["o2"] = float(run.get("o2", max_o2()))
	run["battery"] = float(run.get("battery", max_battery()))
	return true


func save_run() -> void:
	if run.is_empty():
		return
	run["version"] = SAVE_VERSION
	run["saved_at"] = Time.get_unix_time_from_system()
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(run, "\t"))


func delete_run() -> void:
	if FileAccess.file_exists(save_path):
		var d := DirAccess.open("user://")
		if d:
			d.remove(save_path.get_file())
	run = {}


func advance_sector() -> void:
	run["sector"] = mini(int(run.get("sector", 0)) + 1, SECTORS.size() - 1)
	run["stats"]["sectors"] = int(run["stats"].get("sectors", 0)) + 1
	run["hull"] = max_hull()
	run["o2"] = max_o2()
	run["battery"] = max_battery()
	save_run()


func finish_victory(ending := "ignite") -> void:
	meta["victories"] = int(meta.get("victories", 0)) + 1
	var t := float(run.get("stats", {}).get("time", 0.0))
	if float(meta.get("best_time", 0.0)) <= 0.0 or (t > 0.0 and t < float(meta["best_time"])):
		meta["best_time"] = t
	meta["best_depth"] = maxf(float(meta.get("best_depth", 0.0)), total_depth())
	var endings: Dictionary = meta.get("endings", {})
	endings[ending] = int(endings.get(ending, 0)) + 1
	meta["endings"] = endings
	if bool(run.get("iron", false)):
		meta["iron_victories"] = int(meta.get("iron_victories", 0)) + 1
	save_meta()
	delete_run()


func add_resource(kind: String, amount: int) -> void:
	if run.is_empty() or not run["resources"].has(kind):
		return
	run["resources"][kind] = int(run["resources"][kind]) + amount
	resources_changed.emit()


func resource_count(kind: String) -> int:
	if run.is_empty():
		return 0
	return int(run.get("resources", {}).get(kind, 0))


func can_afford(cost: Dictionary) -> bool:
	for kind in cost:
		if resource_count(kind) < int(cost[kind]):
			return false
	return true


func pay(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for kind in cost:
		run["resources"][kind] = int(run["resources"][kind]) - int(cost[kind])
	resources_changed.emit()
	return true


func upgrade_level(id: String) -> int:
	return int(run.get("upgrades", {}).get(id, 0))


func upgrade_def(id: String) -> Dictionary:
	for u in UPGRADES:
		if u["id"] == id:
			return u
	return {}


func next_upgrade_cost(id: String) -> Dictionary:
	var level := upgrade_level(id)
	var def := upgrade_def(id)
	if def.is_empty() or level >= int(def["max"]):
		return {}
	return def["costs"][level]


func can_buy_upgrade(id: String) -> bool:
	var level := upgrade_level(id)
	var def := upgrade_def(id)
	if def.is_empty() or level >= int(def["max"]):
		return false
	return can_afford(next_upgrade_cost(id))


func buy_upgrade(id: String) -> bool:
	if not can_buy_upgrade(id):
		return false
	var cost := next_upgrade_cost(id)
	if not pay(cost):
		return false
	run["upgrades"][id] = upgrade_level(id) + 1
	# Capacity upgrades also top up the new reserve.
	match id:
		"hull": run["hull"] = max_hull()
		"o2": run["o2"] = max_o2()
		"battery": run["battery"] = max_battery()
	save_run()
	return true


# ---------------------------------------------------------------- contracts

func contract_def(id: String) -> Dictionary:
	for c in CONTRACTS:
		if c["id"] == id:
			return c
	return {}


func current_contract() -> Dictionary:
	return contract_def(String(run.get("contract", "standard")))


func contract_name() -> String:
	var c := current_contract()
	return String(c.get("name", "STANDARD DESCENT"))


func contract_mod(key: String, fallback := 1.0) -> float:
	var c := current_contract()
	if c.is_empty():
		return fallback
	return float(c.get("mods", {}).get(key, fallback))


func is_iron_dive() -> bool:
	return bool(run.get("iron", false))


# ---------------------------------------------------------------- resonance

func xp_required(tier: int) -> float:
	return round(XP_BASE * pow(XP_GROWTH, maxi(0, tier)))


func xp() -> float:
	return float(run.get("xp", 0.0))


func xp_next() -> float:
	return maxf(1.0, float(run.get("xp_next", xp_required(tier()))))


func xp_total() -> float:
	return float(run.get("xp_total", 0.0))


func tier() -> int:
	return int(run.get("tier", 0))


func pending_boons() -> int:
	return int(run.get("pending_boons", 0))


func xp_ratio() -> float:
	return clampf(xp() / xp_next(), 0.0, 1.0)


## Adds resonance and returns the amount actually gained after multipliers.
func add_xp(amount: float) -> float:
	if run.is_empty() or not run.get("active", false) or amount <= 0.0:
		return 0.0
	var gained := amount * xp_mult()
	run["xp"] = float(run.get("xp", 0.0)) + gained
	run["xp_total"] = float(run.get("xp_total", 0.0)) + gained
	var surges := 0
	while float(run["xp"]) >= maxf(1.0, float(run.get("xp_next", 1.0))):
		run["xp"] = float(run["xp"]) - float(run.get("xp_next", 1.0))
		run["tier"] = int(run.get("tier", 0)) + 1
		run["xp_next"] = xp_required(int(run["tier"]))
		run["pending_boons"] = int(run.get("pending_boons", 0)) + XP_BOON_THRESHOLD
		surges += 1
	meta["best_tier"] = maxi(int(meta.get("best_tier", 0)), int(run["tier"]))
	xp_changed.emit()
	for i in surges:
		tier_reached.emit(int(run["tier"]) - surges + i + 1)
	return gained


# ---------------------------------------------------------------- evolutions

func boon_def(id: String) -> Dictionary:
	for b in BOONS:
		if b["id"] == id:
			return b
	return {}


func boon_level(id: String) -> int:
	return int(run.get("boons", {}).get(id, 0))


func boon_total() -> int:
	var total := 0
	for id in run.get("boons", {}):
		total += int(run["boons"][id])
	return total


func boon_summary(limit := 4) -> String:
	var parts: Array[String] = []
	for b in BOONS:
		var level := boon_level(String(b["id"]))
		if level <= 0:
			continue
		var label := String(b["name"])
		if level > 1:
			label += " x%d" % level
		parts.append(label)
		if parts.size() >= limit:
			break
	if parts.is_empty():
		return "NONE YET"
	return "  //  ".join(parts)


func rarity_color(rarity: int) -> Color:
	match rarity:
		3: return UI.VIOLET
		2: return UI.AMBER
		_: return UI.CYAN


## Rolls three distinct evolutions, weighted toward common picks, and biases
## toward evolutions the player has already invested in.
func roll_boon_choices(count := 3) -> Array:
	var pool: Array = []
	for b in BOONS:
		var level := boon_level(String(b["id"]))
		if level >= int(b["max"]):
			continue
		var weight := 1.0
		match int(b["rarity"]):
			3: weight = 0.45
			2: weight = 0.9
		if level > 0:
			weight *= 1.35
		pool.append({"id": b["id"], "weight": weight})
	var picks: Array = []
	while picks.size() < count and not pool.is_empty():
		var total := 0.0
		for entry in pool:
			total += float(entry["weight"])
		var roll := randf() * total
		var chosen := 0
		for i in pool.size():
			roll -= float(pool[i]["weight"])
			if roll <= 0.0:
				chosen = i
				break
		picks.append(pool[chosen]["id"])
		pool.remove_at(chosen)
	return picks


func grant_boon(id: String) -> bool:
	var def := boon_def(id)
	if def.is_empty():
		return false
	var level := boon_level(id)
	if level >= int(def["max"]):
		return false
	if not run.has("boons"):
		run["boons"] = {}
	run["boons"][id] = level + 1
	run["pending_boons"] = maxi(0, int(run.get("pending_boons", 0)) - 1)
	meta["boons_seen"] = int(meta.get("boons_seen", 0)) + 1
	boons_changed.emit()
	save_run()
	return true


func clear_pending_boons() -> void:
	if not run.is_empty():
		run["pending_boons"] = 0


# ---------------------------------------------------------------- story

func log_unlocked(index: int) -> bool:
	var logs: Array = meta.get("logs", [])
	return logs.has(index)


func unlock_log(index: int) -> bool:
	if index < 0 or index >= STORY_LOGS.size():
		return false
	var logs: Array = meta.get("logs", [])
	if logs.has(index):
		return false
	logs.append(index)
	meta["logs"] = logs
	if not run.is_empty():
		var run_logs: Array = run.get("logs", [])
		if not run_logs.has(index):
			run_logs.append(index)
			run["logs"] = run_logs
	save_meta()
	return true


func ending_count(ending: String) -> int:
	return int(meta.get("endings", {}).get(ending, 0))


# ---------------------------------------------------------------- codex

func codex_known(id: String) -> bool:
	var known: Array = meta.get("codex", [])
	return known.has(id)


func codex_count() -> int:
	var known: Array = meta.get("codex", [])
	var n := 0
	for id in known:
		if CODEX.has(String(id)):
			n += 1
	return n


## Log a scan. Returns {entry, new} — empty if the id is unknown.
func scan_codex(id: String) -> Dictionary:
	if not CODEX.has(id):
		return {}
	var fresh := not codex_known(id)
	if fresh:
		var known: Array = meta.get("codex", [])
		known.append(id)
		meta["codex"] = known
		save_meta()
		add_xp(float(CODEX[id].get("res", 12.0)))
	return {"entry": CODEX[id], "new": fresh}


func cutscene(id: String) -> Array:
	return CUTSCENES.get(id, [])


# ---------------------------------------------------------------- places

func place_known(id: String) -> bool:
	return meta.get("places", {}).has(id)


## Record a named location. Returns true the first time it is discovered.
func discover_place(id: String, place_name: String, style: String, sector: int) -> bool:
	var places: Dictionary = meta.get("places", {})
	if places.has(id):
		return false
	places[id] = {"name": place_name, "style": style, "sector": sector}
	meta["places"] = places
	save_meta()
	return true


func places_count() -> int:
	return meta.get("places", {}).size()


func places_list() -> Array:
	var out: Array = []
	var places: Dictionary = meta.get("places", {})
	for id in places:
		var p: Dictionary = places[id]
		out.append({"id": String(id), "name": String(p.get("name", "")), "style": String(p.get("style", "")), "sector": int(p.get("sector", 0))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	return out


# ---------------------------------------------------------------- derived stats

func max_hull() -> float:
	return (100.0 + upgrade_level("hull") * 20.0) * contract_mod("hull", 1.0)


## Every hull is rated for a depth. Past it the water wins, slowly.
func crush_depth() -> float:
	return 4200.0 + float(upgrade_level("hull")) * 1300.0


func max_o2() -> float:
	return 100.0 + upgrade_level("o2") * 20.0


func max_battery() -> float:
	return 100.0 + upgrade_level("battery") * 20.0


func damage_mult() -> float:
	return 1.0 + boon_level("overcharge") * 0.18


func last_stand_mult(hull_ratio := 1.0) -> float:
	var stacks := boon_level("laststand")
	if stacks <= 0:
		return 1.0
	var missing := clampf(1.0 - hull_ratio, 0.0, 1.0)
	return 1.0 + stacks * 0.06 * (missing * 10.0)


func torpedo_damage(hull_ratio := 1.0) -> float:
	return (25.0 + upgrade_level("damage") * 8.0) * damage_mult() * last_stand_mult(hull_ratio)


func crit_chance() -> float:
	return clampf(boon_level("marksman") * 0.12, 0.0, 0.6)


func fire_cooldown() -> float:
	return 0.44 * cooldown_scale()


func cooldown_scale() -> float:
	return maxf(0.45, 1.0 - boon_level("autoloader") * 0.10)


func multishot_count() -> int:
	return 1 + mini(2, boon_level("multishot"))


func speed_mult() -> float:
	return (1.0 + upgrade_level("engine") * 0.08) * (1.0 + boon_level("thrusters") * 0.08)


func boost_mult() -> float:
	return 1.85 + boon_level("afterburner") * 0.06


func boost_drain_mult() -> float:
	return maxf(0.2, 1.0 - boon_level("afterburner") * 0.20)


func light_mult() -> float:
	return (1.0 + upgrade_level("lamp") * 0.18 + boon_level("lumen") * 0.15) * contract_mod("light", 1.0)


func o2_drain_mult() -> float:
	return maxf(0.25, 1.0 - boon_level("recycler") * 0.12) * contract_mod("o2", 1.0)


func battery_regen() -> float:
	return 1.0 + boon_level("cell") * 0.55


func damage_reduction() -> float:
	return clampf(boon_level("plating") * 0.07, 0.0, 0.45)


func heal_on_kill() -> float:
	return boon_level("siphon") * 4.0


func xp_mult() -> float:
	var iron: float = 1.25 if bool(run.get("iron", false)) else 1.0
	return contract_mod("xp", 1.0) * iron * (1.0 + boon_level("predator") * 0.15)


func salvage_mult() -> float:
	return contract_mod("salvage", 1.0)


func magnet_radius() -> float:
	return 190.0 + boon_level("magnet") * 70.0


func sonar_cost() -> float:
	return maxf(6.0, 20.0 - boon_level("echo") * 6.0)


func sonar_damage() -> float:
	return boon_level("echo") * 25.0


func shield_interval() -> float:
	return 36.0 - boon_level("aegis") * 7.0


func shockwave_damage() -> float:
	return boon_level("shockwave") * 12.0


func enemy_hp_mult() -> float:
	return contract_mod("enemy_hp", 1.0)


func enemy_damage_mult() -> float:
	return contract_mod("enemy_dmg", 1.0)


func elite_count() -> int:
	return int(contract_mod("elites", 0.0))


func aggro_mult() -> float:
	return contract_mod("aggro", 1.0)


func record_depth(depth: float) -> void:
	if run.is_empty():
		return
	run["stats"]["depth"] = maxf(float(run["stats"].get("depth", 0.0)), depth)
	meta["best_depth"] = maxf(float(meta.get("best_depth", 0.0)), depth)


func add_kill() -> void:
	if run.is_empty():
		return
	run["stats"]["kills"] = int(run["stats"].get("kills", 0)) + 1
	meta["kills"] = int(meta.get("kills", 0)) + 1


func total_cargo() -> int:
	return resource_count("ferrite") + resource_count("crystal") + resource_count("bio")


func format_time(seconds: float) -> String:
	var s := int(maxf(0.0, seconds))
	return "%02d:%02d" % [s / 60, s % 60]


func use_test_profile() -> void:
	test_mode = true
	save_path = "user://test_abyssal_run.json"
	meta_path = "user://test_abyssal_meta.json"
	settings_path = "user://test_settings.cfg"
	run = {}
	meta = {
		"best_depth": 0,
		"runs": 0,
		"kills": 0,
		"victories": 0,
		"total_time": 0.0,
		"best_time": 0.0,
		"best_tier": 0,
		"boons_seen": 0,
		"logs": [],
		"endings": {},
		"iron_victories": 0,
	}
	load_meta()


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _filled(data: Dictionary, defaults: Dictionary) -> Dictionary:
	var out := {}
	for key in defaults:
		out[key] = data.get(key, defaults[key])
	return out
