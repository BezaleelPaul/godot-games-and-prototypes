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


# Static data tables live in GameData; aliased here so call sites keep working.
const RESOURCE_NAMES := GameData.RESOURCE_NAMES
const RESOURCE_COLORS := GameData.RESOURCE_COLORS
const SECTORS := GameData.SECTORS
const OPEN_MAP := GameData.OPEN_MAP
const UPGRADES := GameData.UPGRADES
const CONTRACTS := GameData.CONTRACTS
const BOONS := GameData.BOONS
const STORY_LOGS := GameData.STORY_LOGS
const SECTOR_COMMS := GameData.SECTOR_COMMS
const SHARD_COMMS := GameData.SHARD_COMMS
const PLACE_NAMES := GameData.PLACE_NAMES
const CODEX := GameData.CODEX
const CUTSCENES := GameData.CUTSCENES
const XP_BASE := GameData.XP_BASE
const XP_GROWTH := GameData.XP_GROWTH
const XP_BOON_THRESHOLD := GameData.XP_BOON_THRESHOLD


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
