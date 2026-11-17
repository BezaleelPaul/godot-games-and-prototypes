extends Node
## Global game state: persistent run data, meta progression, settings, input.

signal settings_changed()
signal resources_changed()

const SAVE_PATH := "user://abyssal_run.json"
const META_PATH := "user://abyssal_meta.json"
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_VERSION := 1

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
	{
		"name": "THE SUNLIT SHELF",
		"code": "SECTOR 01",
		"depth_start": 120.0,
		"depth_end": 1200.0,
		"size": Vector2i(68, 50),
		"base": Color(0.035, 0.17, 0.21),
		"rock": Color(0.09, 0.28, 0.31),
		"accent": Color(0.35, 0.95, 0.9),
		"water": Color(0.02, 0.09, 0.13),
		"enemies": ["angler"],
		"enemy_count": 6,
		"hazards": 3,
		"ore": 20,
		"flora": 1.15,
		"cores": 3,
		"brief": "The last sunlight dies above you. Follow the trench down.",
	},
	{
		"name": "THE MIDNIGHT TRENCH",
		"code": "SECTOR 02",
		"depth_start": 1200.0,
		"depth_end": 2600.0,
		"size": Vector2i(74, 56),
		"base": Color(0.015, 0.10, 0.17),
		"rock": Color(0.055, 0.17, 0.23),
		"accent": Color(0.3, 0.85, 1.0),
		"water": Color(0.008, 0.04, 0.08),
		"enemies": ["angler", "jelly"],
		"enemy_count": 10,
		"hazards": 6,
		"ore": 26,
		"flora": 0.9,
		"cores": 3,
		"brief": "Pressure mounts. The creatures here make their own light.",
	},
	{
		"name": "THE VOLCANIC RIFT",
		"code": "SECTOR 03",
		"depth_start": 2600.0,
		"depth_end": 3600.0,
		"size": Vector2i(78, 60),
		"base": Color(0.10, 0.045, 0.055),
		"rock": Color(0.19, 0.075, 0.065),
		"accent": Color(1.0, 0.55, 0.25),
		"water": Color(0.05, 0.015, 0.025),
		"enemies": ["angler", "jelly", "eel"],
		"enemy_count": 13,
		"hazards": 11,
		"ore": 30,
		"flora": 0.65,
		"cores": 3,
		"brief": "The hull groans. Magma bleeds through the trench walls.",
	},
	{
		"name": "THE SILENT VOID",
		"code": "SECTOR 04",
		"depth_start": 3600.0,
		"depth_end": 4700.0,
		"size": Vector2i(82, 64),
		"base": Color(0.035, 0.025, 0.09),
		"rock": Color(0.10, 0.08, 0.18),
		"accent": Color(0.70, 0.55, 1.0),
		"water": Color(0.015, 0.01, 0.045),
		"enemies": ["angler", "jelly", "eel", "angler"],
		"enemy_count": 16,
		"hazards": 9,
		"ore": 34,
		"flora": 0.8,
		"cores": 3,
		"brief": "Nothing should live here. Something does.",
	},
	{
		"name": "THE ABYSSAL CORE",
		"code": "SECTOR 05",
		"depth_start": 4700.0,
		"depth_end": 5000.0,
		"size": Vector2i(52, 40),
		"base": Color(0.18, 0.055, 0.10),
		"rock": Color(0.32, 0.11, 0.16),
		"accent": Color(1.0, 0.38, 0.45),
		"water": Color(0.075, 0.018, 0.035),
		"enemies": [],
		"enemy_count": 0,
		"hazards": 4,
		"ore": 10,
		"flora": 0.5,
		"cores": 0,
		"brief": "The source of the signal. The Leviathan is waiting.",
	},
]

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

var settings := {
	"master": 0.85,
	"music": 0.65,
	"sfx": 0.85,
	"fullscreen": false,
	"shake": true,
	"damage_numbers": true,
	"quality": 2,
	"show_fps": false,
}
var meta := {
	"best_depth": 0,
	"runs": 0,
	"kills": 0,
	"victories": 0,
	"total_time": 0.0,
	"best_time": 0.0,
}
var run: Dictionary = {}
var save_path := SAVE_PATH
var meta_path := META_PATH
var settings_path := SETTINGS_PATH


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


func sector_index() -> int:
	return clampi(int(run.get("sector", 0)), 0, SECTORS.size() - 1)


func start_new_run() -> void:
	var seed_value := int(Time.get_unix_time_from_system()) ^ randi()
	run = {
		"version": SAVE_VERSION,
		"active": true,
		"sector": 0,
		"seed": seed_value,
		"resources": {"ferrite": 0, "crystal": 0, "bio": 0},
		"upgrades": {"hull": 0, "o2": 0, "battery": 0, "damage": 0, "engine": 0, "lamp": 0},
		"stats": {"kills": 0, "depth": 120.0, "time": 0.0, "shots": 0, "deaths": 0, "cores": 0, "sectors": 0},
		"hull": max_hull(),
		"o2": max_o2(),
		"battery": max_battery(),
		"started": Time.get_unix_time_from_system(),
	}
	meta["runs"] = int(meta.get("runs", 0)) + 1
	save_meta()
	save_run()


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
	run["resources"] = _filled(run.get("resources", {}), {"ferrite": 0, "crystal": 0, "bio": 0})
	run["upgrades"] = _filled(run.get("upgrades", {}), {"hull": 0, "o2": 0, "battery": 0, "damage": 0, "engine": 0, "lamp": 0})
	run["stats"] = _filled(run.get("stats", {}), {"kills": 0, "depth": 120.0, "time": 0.0, "shots": 0, "deaths": 0, "cores": 0, "sectors": 0})
	run["sector"] = clampi(int(run.get("sector", 0)), 0, SECTORS.size() - 1)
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


func finish_victory() -> void:
	meta["victories"] = int(meta.get("victories", 0)) + 1
	var t := float(run.get("stats", {}).get("time", 0.0))
	if float(meta.get("best_time", 0.0)) <= 0.0 or (t > 0.0 and t < float(meta["best_time"])):
		meta["best_time"] = t
	meta["best_depth"] = maxf(float(meta.get("best_depth", 0.0)), 5000.0)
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


func max_hull() -> float:
	return 100.0 + upgrade_level("hull") * 20.0


func max_o2() -> float:
	return 100.0 + upgrade_level("o2") * 20.0


func max_battery() -> float:
	return 100.0 + upgrade_level("battery") * 20.0


func torpedo_damage() -> float:
	return 25.0 + upgrade_level("damage") * 8.0


func speed_mult() -> float:
	return 1.0 + upgrade_level("engine") * 0.08


func light_mult() -> float:
	return 1.0 + upgrade_level("lamp") * 0.18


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
