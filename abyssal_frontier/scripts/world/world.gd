extends Node2D
## Abyssal Frontier — main dive scene. Owns the world, player, enemies and run flow.

const CELL := LevelGenerator.CELL
const AUTOSAVE_INTERVAL := 25.0

var info: Dictionary = {}
var sector_index := 0
var is_boss := false
var open_map := false
var gen: LevelGenerator
var cave_layer: Node2D
var player: Player
var camera: Camera2D
const PHANTOM_SCRIPT := preload("res://scripts/entities/phantom.gd")
var ambient_modulate: CanvasModulate
var _sonar_light: PointLight2D
var _sonar_light_t := 0.0
var _mood_light: PointLight2D
var _mood_t := 0.0
var hud: HUD
var station: StationMenu
var pause_menu: PauseMenu
var game_over: GameOverScreen
var victory: VictoryScreen
var boon_draft: BoonDraft
var ending_choice: EndingChoice
var cinematic: Cinematic
var map_screen: MapScreen

var enemies: Array = []
var mines: Array = []
var wreck_nodes: Array = []
var bubble_plants: Array = []
var landmark_nodes: Array = []
var lifepods: Array = []
var domains: Array = []
var pylons: Array = []
var shard_nodes: Array = []
var shard_positions: Array[Vector2] = []
var shards_collected := 0
var shards_required := 3
var gate: ExitGate
var beacon: AbyssalBeacon
var boss = null
var boss_defeated := false
var kaiju_active := false

var current_depth := 0.0
var depth_factor := 0.0
var sonar_time := 0.0
var elapsed := 0.0
var trauma := 0.0
var explored := PackedByteArray()
var explored_version := 0
var explored_timer := 0.0
var autosave_timer := 0.0
var depth_timer := 0.0

var _ended := false
var _paused := false
var _draft_open := false
var _shock_depth := 0
var _depth_flags := {}
var _shard_voice := 0
var _interact_target := ""
var _gate_hint_shown := false
var _warned_o2 := false
var _warned_hull := false
var _warned_power := false
var _tutorial_index := 0
var _tutorial_steps: Array = []
var _rng := RandomNumberGenerator.new()
var _snow: MarineSnow
var _boss_started := false
var _fps_log := false
var _fps_log_timer := 0.0
var _ambient_timer := 28.0
var biome := "trench"
var _current_base := Vector2.ZERO
var _surge := 0.0
var _scan_cd := 0.0
var _place_timer := 0.0
var _place_names_used: Dictionary = {}
var _nav_field := PackedInt32Array()
var _nav_timer := 0.0


func _ready() -> void:
	randomize()
	_rng.randomize()
	GameState.ensure_run()
	_fps_log = OS.is_debug_build() and "--fpslog" in OS.get_cmdline_user_args()
	sector_index = GameState.sector_index()
	open_map = GameState.is_open_map()
	gen = LevelGenerator.new()
	if open_map:
		info = GameState.open_map_data()
		biome = "open"
		is_boss = false
		sector_index = 5
		depth_factor = 0.75
		_current_base = Vector2.ZERO
		gen.generate_open(int(GameState.run.get("seed", 12345)))
	else:
		info = GameState.sector_data(sector_index)
		biome = String(info.get("biome", "trench"))
		is_boss = sector_index == GameState.SECTORS.size() - 1
		depth_factor = clampf(float(sector_index) * 0.125, 0.0, 1.0)
		_current_base = info.get("current", Vector2.ZERO)
		gen.generate(sector_index, int(GameState.run.get("seed", 12345)), is_boss)
	explored.resize(gen.width * gen.height)
	explored.fill(0)

	_setup_background()
	_add_mood_light()
	_build_cave()
	_build_collision()
	_spawn_player()
	_build_camera()
	_spawn_entities()
	_build_ui()
	_build_snow()
	_sync_checkpoint()
	_refresh_objective()
	current_depth = _depth_at(player.global_position)
	GameState.record_depth(current_depth)
	_reveal_around(player.global_position, 8.0)

	GameState.settings_changed.connect(_apply_quality)
	_apply_quality()
	_apply_debug_hide()
	if OS.is_debug_build() and "--countnodes" in OS.get_cmdline_user_args():
		_count_nodes()
	AudioManager.play_music("dive", 1.2)
	AudioManager.play_ambience(1.5)
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	get_tree().paused = false

	var depth_text := "%s // %s M" % [String(info["code"]), _thousands(int(info["depth_start"]))]
	var mode_text := "CONTRACT // %s" % GameState.contract_name()
	if open_map:
		mode_text = "MODE // FREE EXPLORATION"
	var brief := "%s\n%s" % [String(info["brief"]), mode_text]
	hud.show_intro(depth_text, String(info["name"]), brief, info.get("accent", UI.CYAN))
	_setup_tutorials()
	AudioManager.play_sfx("dive", -10.0, 1.0, 0.02)
	GameState.tier_reached.connect(_on_resonance_surge)
	if not open_map:
		_story_beat()
	if GameState.pending_boons() > 0:
		_open_boon_draft.call_deferred()

	# First dive of a run opens with the story prologue.
	if sector_index == 0 and not bool(GameState.run.get("intro_played", false)) and not GameState.test_mode:
		GameState.run["intro_played"] = true
		GameState.save_run()
		_play_cutscene("intro")

	if is_boss:
		_hud_objective("DESTROY THE LEVIATHAN", "THREAT LEVEL  //  EXTREME")
		_run_boss_intro()
	elif open_map:
		hud.show_hint("FREE DIVE — NO GATE. SCAN, SALVAGE AND MAP THE TRENCH AT YOUR OWN PACE.", 5.5)
	else:
		hud.show_hint("RECOVER %d RESONANCE SHARDS TO UNSEAL THE DIVE GATE." % shards_required, 4.5)


# ---------------------------------------------------------------- setup

func _setup_background() -> void:
	# Biome colour comes from the sector table: clear colour + world tint.
	RenderingServer.set_default_clear_color(info.get("clear", info.get("water", Color(0.01, 0.05, 0.07))))
	var cm := CanvasModulate.new()
	# Underwater light physics: water absorbs red first, then green, and blue
	# travels furthest. That is what turns the shelf teal and the trench blue.
	var depth_m := float(info.get("depth_start", 0.0))
	var k := clampf(depth_m / 1000.0, 0.0, 9.0)
	var absorb := Color(exp(-k * 0.42), exp(-k * 0.16), exp(-k * 0.07))
	var falloff := 0.80 * exp(-k * 0.12)
	cm.color = info.get("tint", Color(0.9, 0.94, 0.96)) * absorb * falloff
	ambient_modulate = cm
	add_child(cm)
	_add_environment()


func _build_cave() -> void:
	var baked := CaveBaker.new().bake(gen, info)
	if baked == null:
		return
	cave_layer = baked
	add_child(cave_layer)

	# Shadow casters from the same grid the cave was baked from.
	var field := OccluderField.new()
	field.name = "LightOccluders"
	var count := field.build(gen)
	add_child(field)
	print("light occluders: %d" % count)


## Deep sectors get a wandering underworld glow: not a lamp, just something
## out there that is lit from underneath.
func _add_mood_light() -> void:
	if sector_index < 4:
		return
	_mood_light = PointLight2D.new()
	_mood_light.name = "UnderworldGlow"
	_mood_light.texture = LightKit.radial()
	_mood_light.color = Color(0.55, 0.22, 1.0)
	_mood_light.texture_scale = 12.0
	_mood_light.energy = 0.0
	_mood_light.shadow_enabled = false
	add_child(_mood_light)


## Glow needs an environment; HDR 2D lets emissive sprites exceed 1.0.
func _add_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = bool(GameState.settings.get("glow", false))
	env.glow_intensity = 1.1
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.name = "WaterEnvironment"
	we.environment = env
	add_child(we)


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "TrenchWalls"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	# Greedy rectangle merging: far fewer collision shapes than one per row run.
	var used := PackedByteArray()
	used.resize(gen.width * gen.height)
	used.fill(0)
	for y in gen.height:
		for x in gen.width:
			var idx := y * gen.width + x
			if used[idx] == 1 or gen.is_floor(x, y):
				continue
			var max_x := x
			while max_x + 1 < gen.width and not gen.is_floor(max_x + 1, y) and used[y * gen.width + max_x + 1] == 0:
				max_x += 1
			var max_y := y
			while max_y + 1 < gen.height:
				var row_ok := true
				for xx in range(x, max_x + 1):
					if gen.is_floor(xx, max_y + 1) or used[(max_y + 1) * gen.width + xx] == 1:
						row_ok = false
						break
				if not row_ok:
					break
				max_y += 1
			for yy in range(y, max_y + 1):
				for xx in range(x, max_x + 1):
					used[yy * gen.width + xx] = 1
			var w := (max_x - x + 1) * CELL
			var h := (max_y - y + 1) * CELL
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(w, h)
			shape.shape = rect
			shape.position = Vector2(x * CELL + w * 0.5, y * CELL + h * 0.5)
			body.add_child(shape)
	if OS.is_debug_build() and "--fpslog" in OS.get_cmdline_user_args():
		print("Collision shapes: %d" % body.get_child_count())


func _spawn_player() -> void:
	player = Player.new()
	player.world = self
	player.position = gen.world_pos(gen.spawn)
	add_child(player)
	# Biome light: crystal hollows reflect, the void swallows.
	player.light_mult = GameState.light_mult() * float(info.get("light", 1.0))
	player.refresh_light()
	_maybe_spawn_phantom()


## Deep sectors sometimes have something in them that is not on the sonar.
func _maybe_spawn_phantom() -> void:
	if sector_index < 5 or gen.floor_cells.is_empty():
		return
	if _rng.randf() > 0.65:
		return
	var c: Vector2i = gen.floor_cells[_rng.randi_range(0, gen.floor_cells.size() - 1)]
	var p = PHANTOM_SCRIPT.new()
	p.world = self
	p.player = player
	p.position = gen.world_pos(c)
	add_child(p)


func _build_camera() -> void:
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.5
	camera.limit_left = -240
	camera.limit_top = -200
	camera.limit_right = gen.width * CELL + 240
	camera.limit_bottom = gen.height * CELL + 200
	camera.zoom = Vector2.ONE
	add_child(camera)
	camera.global_position = player.global_position
	camera.make_current()
	camera.reset_smoothing()


func _build_ui() -> void:
	hud = HUD.new()
	add_child(hud)
	station = StationMenu.new()
	add_child(station)
	station.bind(self)
	station.dive_requested.connect(_on_dive_requested)
	station.menu_requested.connect(_on_surface_requested)
	station.closed.connect(_on_station_closed)

	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.bind(self)
	pause_menu.resume_requested.connect(_resume)
	pause_menu.restart_requested.connect(_restart_sector)
	pause_menu.menu_requested.connect(_on_surface_requested)

	game_over = GameOverScreen.new()
	add_child(game_over)
	game_over.retry_requested.connect(_retry_sector)
	game_over.menu_requested.connect(_on_surface_requested)

	victory = VictoryScreen.new()
	add_child(victory)
	victory.new_dive_requested.connect(_on_new_dive)
	victory.menu_requested.connect(_on_surface_requested)

	boon_draft = BoonDraft.new()
	add_child(boon_draft)
	boon_draft.chosen.connect(_on_boon_chosen)

	ending_choice = EndingChoice.new()
	add_child(ending_choice)
	ending_choice.chosen.connect(_on_ending_chosen)

	cinematic = Cinematic.new()
	add_child(cinematic)

	var map_layer := CanvasLayer.new()
	map_layer.layer = 5
	add_child(map_layer)
	map_screen = MapScreen.new()
	map_layer.add_child(map_screen)
	map_screen.bind(self)
	map_screen.closed.connect(_on_map_closed)

	hud.bind(self)


func _count_nodes() -> void:
	var counts: Dictionary = {}
	_count_recursive(self, counts)
	var parts: Array[String] = []
	for k in counts:
		parts.append("%s=%d" % [k, counts[k]])
	parts.sort()
	print("NODE COUNTS: " + " ".join(parts))
	var hud_counts: Dictionary = {}
	if hud:
		_count_recursive(hud, hud_counts)
	var hp: Array[String] = []
	for k in hud_counts:
		hp.append("%s=%d" % [k, hud_counts[k]])
	hp.sort()
	print("HUD COUNTS: " + " ".join(hp))


func _count_recursive(n: Node, counts: Dictionary) -> void:
	var key := n.get_class()
	counts[key] = int(counts.get(key, 0)) + 1
	for c in n.get_children():
		_count_recursive(c, counts)


func _apply_debug_hide() -> void:
	if not OS.is_debug_build():
		return
	var hide := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hide="):
			hide = arg.substr(7)
	if hide == "":
		return
	if hide.contains("hud") and hud:
		hud.visible = false
	if hide.contains("snow") and _snow:
		_snow.visible = false
	if hide.contains("cave") and cave_layer:
		cave_layer.visible = false
	if hide.contains("entities"):
		for e in enemies:
			e.visible = false
		if player:
			player.visible = false
	print("DEBUG HIDE: " + hide)


func _apply_quality() -> void:
	var q := int(GameState.settings.get("quality", 2))
	Fx.effect_scale = [0.45, 0.75, 1.0][clampi(q, 0, 2)]
	if _snow:
		_snow.visible = q > 0
		_snow.set_process(q > 0)
	if player:
		player.quality = q


func _build_snow() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_snow = MarineSnow.new()
	_snow.tint = info.get("accent", UI.CYAN)
	# The snow tells you which way the current runs.
	_snow.drift = _current_base * 0.9
	layer.add_child(_snow)


func _spawn_entities() -> void:
	if open_map:
		_spawn_open_map_objects()
		return
	if is_boss:
		_spawn_boss_arena_objects()
		return
	shards_required = int(info.get("cores", 3))
	for c in gen.shard_cells:
		var pos := gen.world_pos(c)
		var shard := ResonanceShard.new()
		shard.world = self
		shard.position = pos
		add_child(shard)
		shard_nodes.append(shard)
		shard_positions.append(pos)
		# A shard is an encounter, not a pickup: something always holds it.
		var kinds: Array = info.get("enemies", ["angler"])
		var guard_kind := String(kinds[_rng.randi_range(0, kinds.size() - 1)])
		var guard_at := _nearest_floor(pos + Vector2(_rng.randf_range(-170, 170), _rng.randf_range(-170, 170)))
		spawn_enemy(guard_kind, guard_at, 80, sector_index >= 3)
		# A guaranteed oxygen cache near each shard keeps long dives fair.
		var cache := _nearest_floor(pos + Vector2(_rng.randf_range(-110, 110), _rng.randf_range(-110, 110)))
		spawn_pickup("o2", 1, cache)
		# The guardian's lair always carries a cell, so a drained player is never
		# soft-locked behind a shard they cannot kill.
		spawn_pickup("battery", 1, _nearest_floor(cache + Vector2(34, 0)))
	for c in gen.ore_cells:
		var ore := OreNode.new()
		ore.world = self
		ore.kind = _random_ore_kind()
		ore.position = gen.world_pos(c)
		add_child(ore)
	for c in gen.pickup_cells:
		spawn_pickup(_random_pickup_kind(), 1, gen.world_pos(c))
	for c in gen.vent_cells:
		var vent := HazardVent.new()
		vent.world = self
		vent.power = float(info.get("hazard_damage", 1.0))
		vent.tint = info.get("vent_tint", Color(1.0, 0.45, 0.18))
		vent.variant = _rng.randi_range(0, 2)
		vent.position = gen.world_pos(c)
		add_child(vent)
	for i in int(info.get("wrecks", 1)):
		_spawn_wreck()
	for i in int(info.get("bubble_plants", 0)):
		_spawn_bubble_plant()
	_spawn_landmark()
	_spawn_lifepod()
	for c in gen.enemy_cells:
		var kinds: Array = info.get("enemies", ["angler"])
		var kind := String(kinds[_rng.randi_range(0, kinds.size() - 1)])
		var elite_chance := 0.05 + float(sector_index) * 0.02
		spawn_enemy(kind, gen.world_pos(c), 40, _rng.randf() < elite_chance)
	# Apex biome: one enormous leviathan patrols the deepest water.
	if bool(info.get("apex", false)) and not gen.enemy_cells.is_empty():
		var deep_cell: Vector2i = gen.enemy_cells[0]
		for c in gen.enemy_cells:
			if c.y > deep_cell.y:
				deep_cell = c
		var apex := Enemy.new()
		apex.kind = "eel"
		apex.elite = true
		apex.size_scale = 2.1
		apex.world = self
		apex.position = gen.world_pos(deep_cell)
		add_child(apex)
		enemies.append(apex)
	# Kaiju-class breach signatures in the deep sectors.
	for i in int(info.get("kaiju", 0)):
		_spawn_kaiju_roaming()
	if int(info.get("city", 0)) > 0:
		_spawn_landmark_style("city")
	# Contract elites roam the sector and pay out heavily.
	for i in GameState.elite_count():
		if gen.enemy_cells.is_empty():
			break
		var cell: Vector2i = gen.enemy_cells[_rng.randi_range(0, gen.enemy_cells.size() - 1)]
		var kinds2: Array = info.get("enemies", ["angler"])
		spawn_enemy(String(kinds2[_rng.randi_range(0, kinds2.size() - 1)]), gen.world_pos(cell) + Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-40, 40)), 40, true)
	gate = ExitGate.new()
	gate.world = self
	gate.position = gen.world_pos(gen.exit_cell)
	add_child(gate)


## A derelict hull on the trench floor, surrounded by salvage. Subnautica's gifts.
func _spawn_wreck() -> void:
	if gen.floor_cells.is_empty():
		return
	var spawn_pos := gen.world_pos(gen.spawn)
	var cell: Vector2i = gen.floor_cells[_rng.randi_range(0, gen.floor_cells.size() - 1)]
	for attempt in 20:
		if gen.world_pos(cell).distance_to(spawn_pos) > 520.0:
			break
		cell = gen.floor_cells[_rng.randi_range(0, gen.floor_cells.size() - 1)]
	var pos := _nearest_floor(gen.world_pos(cell))
	var w := Wreck.new()
	w.world = self
	w.variant = _rng.randi_range(0, 2)
	var s := _rng.randf_range(0.9, 1.2)
	w.scale = Vector2(-s if _rng.randf() < 0.35 else s, s)
	w.position = pos
	add_child(w)
	wreck_nodes.append(w)
	for i in 3:
		var ore := OreNode.new()
		ore.world = self
		ore.kind = "crystal" if _rng.randf() < 0.5 else "bio"
		ore.position = _nearest_floor(pos + Vector2(_rng.randf_range(-110, 110), _rng.randf_range(-70, 70)))
		add_child(ore)
	if _rng.randf() < 0.7:
		spawn_pickup("hull", 1, _nearest_floor(pos + Vector2(0, 64)))


## Pick a floor position at least `min_dist` from the spawn chamber.
func _far_floor_cell(min_dist := 520.0) -> Vector2:
	if gen.floor_cells.is_empty():
		return gen.world_pos(gen.spawn)
	var spawn_pos := gen.world_pos(gen.spawn)
	var cell: Vector2i = gen.floor_cells[_rng.randi_range(0, gen.floor_cells.size() - 1)]
	for attempt in 16:
		if gen.world_pos(cell).distance_to(spawn_pos) > min_dist:
			break
		cell = gen.floor_cells[_rng.randi_range(0, gen.floor_cells.size() - 1)]
	return _nearest_floor(gen.world_pos(cell))


func _spawn_bubble_plant() -> void:
	var plant := BubblePlant.new()
	plant.world = self
	plant.variant = _rng.randi_range(0, 2)
	plant.position = _far_floor_cell(380.0)
	add_child(plant)
	bubble_plants.append(plant)


func _spawn_landmark() -> void:
	_spawn_landmark_style(biome)


func _spawn_landmark_style(style_name: String) -> void:
	var mark := Landmark.new()
	mark.world = self
	mark.style = style_name
	mark.position = _far_floor_cell(700.0)
	var idx: int = int(_place_names_used.get(style_name, 0))
	_place_names_used[style_name] = idx + 1
	var pool: Array = GameState.PLACE_NAMES.get(style_name, ["UNNAMED PLACE"])
	var base := String(pool[idx % pool.size()])
	if idx >= pool.size():
		var suffix: String = ["II", "III", "IV", "V"][mini(idx / pool.size() - 1, 3)]
		base += " " + suffix
	mark.place_name = base
	mark.place_id = "%d_%s_%d" % [sector_index, style_name, idx]
	mark.discovered = GameState.place_known(mark.place_id)
	var ms := _rng.randf_range(0.85, 1.25)
	mark.scale = Vector2(-ms if _rng.randf() < 0.3 else ms, ms)
	add_child(mark)
	landmark_nodes.append(mark)
	if style_name == "city":
		# The arcology still gives up tech to anyone who reaches it.
		for i in 4:
			var loot := "crystal" if i % 2 == 0 else "battery"
			spawn_pickup(loot, 1, _nearest_floor(mark.position + Vector2(_rng.randf_range(-130, 130), _rng.randf_range(-70, 70))))


## Free-exploration population: every biome prop in one continuous trench.
func _spawn_open_map_objects() -> void:
	shards_required = 0
	for c in gen.ore_cells:
		var ore := OreNode.new()
		ore.world = self
		ore.kind = _random_ore_kind()
		ore.position = gen.world_pos(c)
		add_child(ore)
	for c in gen.pickup_cells:
		spawn_pickup(_random_pickup_kind(), 1, gen.world_pos(c))
	for c in gen.vent_cells:
		var vent := HazardVent.new()
		vent.world = self
		vent.power = 1.2
		vent.tint = Color(1.0, 0.55, 0.3)
		vent.variant = _rng.randi_range(0, 2)
		vent.position = gen.world_pos(c)
		add_child(vent)
	for i in int(info.get("wrecks", 8)):
		_spawn_wreck()
	for i in int(info.get("bubble_plants", 12)):
		_spawn_bubble_plant()
	for i in 4:
		_spawn_lifepod()
	for style in ["arch", "kelp", "reef", "rift", "river", "void", "crystal", "core", "city"]:
		_spawn_landmark_style(String(style))
	var kinds: Array = info.get("enemies", ["angler", "jelly", "eel"])
	for c in gen.enemy_cells:
		spawn_enemy(String(kinds[_rng.randi_range(0, kinds.size() - 1)]), gen.world_pos(c), 70, _rng.randf() < 0.12)
	for i in 2:
		_spawn_apex()
	for i in int(info.get("kaiju", 2)):
		_spawn_kaiju_roaming()
	_spawn_domains()


func _spawn_apex() -> void:
	if gen.enemy_cells.is_empty():
		return
	var cell: Vector2i = gen.enemy_cells[_rng.randi_range(0, gen.enemy_cells.size() - 1)]
	var apex := Enemy.new()
	apex.kind = "eel"
	apex.elite = true
	apex.size_scale = 2.1
	apex.variant = 2
	apex.world = self
	apex.position = gen.world_pos(cell)
	add_child(apex)
	enemies.append(apex)


## One shelter pod per sector: oxygen, power and a checkpoint.
func _spawn_lifepod() -> void:
	var pod := Lifepod.new()
	pod.world = self
	pod.position = _far_floor_cell(620.0)
	add_child(pod)
	lifepods.append(pod)


func on_lifepod_visited(pod: Node) -> void:
	AudioManager.play_sfx("interact", -12.0, 0.9, 0.03)
	hud.show_comms("NEREID // SHELTER", "Emergency pod online. Scrubbers refilling. This is a place to breathe, not to stay.", 4.2)
	hud.notify("LIFEPOD SHELTER  //  O2 + POWER REFILLING", UI.CYAN, 2.6)
	_autosave()


func _spawn_boss_arena_objects() -> void:
	for c in gen.ore_cells:
		var ore := OreNode.new()
		ore.world = self
		ore.kind = _random_ore_kind()
		ore.position = gen.world_pos(c)
		add_child(ore)
	for c in gen.vent_cells:
		var vent := HazardVent.new()
		vent.world = self
		vent.power = float(info.get("hazard_damage", 1.0))
		vent.tint = info.get("vent_tint", Color(1.0, 0.45, 0.18))
		vent.variant = _rng.randi_range(0, 2)
		vent.position = gen.world_pos(c)
		add_child(vent)
	for c in gen.pickup_cells:
		spawn_pickup(_random_pickup_kind(), 1, gen.world_pos(c))
	boss = Leviathan.new()
	boss.world = self
	boss.position = gen.world_pos(gen.boss_cell)
	add_child(boss)
	var mark := Landmark.new()
	mark.world = self
	mark.style = "core"
	mark.position = _nearest_floor(gen.world_pos(gen.boss_cell) + Vector2(-380, 60))
	add_child(mark)
	landmark_nodes.append(mark)
	_add_arena_lights()


func _add_arena_lights() -> void:
	# Additive glows instead of 2D lights: one draw call each, no lighting pass.
	var center := gen.world_pos(gen.boss_cell)
	for spec in [
		[center, Color(1.0, 0.22, 0.30, 0.16), Vector2(16.0, 11.0)],
		[center + Vector2(0, 470), Color(0.4, 0.7, 1.0, 0.10), Vector2(7.0, 6.0)],
	]:
		var s := Sprite2D.new()
		s.texture = Fx.soft_texture()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		s.material = mat
		s.position = spec[0]
		s.modulate = spec[1]
		s.scale = spec[2]
		s.z_index = -2
		add_child(s)


func _run_boss_intro() -> void:
	await get_tree().create_timer(3.4, false).timeout
	if not is_inside_tree() or _ended:
		return
	if boss and not _boss_started:
		_boss_started = true
		boss.begin()
		hud.set_boss_mode(true)
		hud.show_boss()


func _setup_tutorials() -> void:
	if sector_index != 0:
		return
	_tutorial_steps = [
		[4.6, "PILOT WITH WASD / LEFT STICK.  FIRE WITH SPACE / RT."],
		[11.0, "DESTROY ORE NODES FOR SALVAGE.  SPEND IT AT DIVE STATIONS."],
		[18.5, "SONAR (Q / X) REVEALS THE TRENCH. THE MAP MARKS SHARDS AND THE GATE."],
		[26.0, "OXYGEN DRAINS CONSTANTLY.  GREEN CANISTERS REFILL IT."],
		[33.0, "RESONANCE FEEDS ON KILLS, ORE AND SHARDS.  EACH SURGE LETS YOU EVOLVE."],
		[40.0, "PRESS R / D-PAD UP TO SCAN LIFE, WRECKS AND FORMATIONS INTO YOUR CODEX."],
		[48.0, "LIFEPOD SHELTERS REFILL OXYGEN AND POWER — AND SAVE YOUR RUN."],
	]


# ---------------------------------------------------------------- runtime

func _process(delta: float) -> void:
	if player == null:
		return
	if _mood_light:
		_mood_t += delta
		# Something below the floor breathes: a slow violet glow that drifts
		# around the hull and occasionally swells, like an eye opening.
		var drift := Vector2(cos(_mood_t * 0.11), sin(_mood_t * 0.07)) * 560.0
		_mood_light.global_position = player.global_position + drift
		var pulse := 0.5 + 0.5 * sin(_mood_t * 0.42)
		var flare := pow(maxf(0.0, sin(_mood_t * 0.13)), 12.0)
		_mood_light.energy = 0.16 + 0.26 * pulse + 0.9 * flare
	elapsed += delta
	if not GameState.run.is_empty():
		var stats: Dictionary = GameState.run["stats"]
		stats["time"] = float(stats.get("time", 0.0)) + delta
	if player.alive:
		current_depth = _depth_at(player.global_position)
		sonar_time = maxf(0.0, sonar_time - delta)
		if _sonar_light and _sonar_light.enabled:
			_sonar_light_t += delta
			var k := clampf(_sonar_light_t / 0.9, 0.0, 1.0)
			_sonar_light.texture_scale = lerpf(0.6, 7.5, k)
			_sonar_light.energy = 3.4 * (1.0 - k) * (1.0 - k)
			if k >= 1.0:
				_sonar_light.enabled = false
		explored_timer -= delta
		if explored_timer <= 0.0:
			explored_timer = 0.2
			_reveal_around(player.global_position, 7.0)
		depth_timer -= delta
		if depth_timer <= 0.0:
			depth_timer = 0.5
			GameState.record_depth(current_depth)
			_check_depth_milestones()
		if _fps_log:
			_fps_log_timer += delta
			if _fps_log_timer >= 2.0:
				_fps_log_timer = 0.0
				print("FPS_REAL %.1f fps  objects=%d prims=%d" % [
					Engine.get_frames_per_second(),
					Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				])
		autosave_timer += delta
		if autosave_timer >= AUTOSAVE_INTERVAL:
			autosave_timer = 0.0
			_autosave()
		_update_tutorials()
		_update_interact()
		_update_warnings()
		_ambient_timer -= delta
		if _ambient_timer <= 0.0:
			_ambient_timer = _rng.randf_range(26.0, 46.0)
			_ambient_event()
		_place_timer -= delta
		if _place_timer <= 0.0:
			_place_timer = 0.35
			_update_places()
		_nav_timer -= delta
		if _nav_timer <= 0.0:
			_nav_timer = 0.45
			_rebuild_nav()
	# Biome current: a slow push that swells during surges.
	_surge = maxf(0.0, _surge - delta)
	_scan_cd = maxf(0.0, _scan_cd - delta)
	var cur: Vector2 = _current_base * (0.65 + 0.35 * sin(elapsed * 0.35))
	if _surge > 0.0:
		cur *= 2.6
	player.current = cur
	# Camera.
	if camera:
		var target := player.global_position + player.aim_dir * 34.0
		var target_zoom := Vector2.ONE
		if boss and boss.active and not boss.dead and boss.cinematic:
			target = player.global_position.lerp(boss.global_position, 0.45) + player.aim_dir * 14.0
			target_zoom = Vector2(0.85, 0.85)
		camera.global_position = target
		camera.zoom = camera.zoom.lerp(target_zoom, clampf(delta * 2.4, 0.0, 1.0))
		trauma = maxf(0.0, trauma - delta * 1.5)
		if GameState.settings.get("shake", true) and player.alive:
			var amt := trauma * trauma * 16.0
			camera.offset = Vector2(_rng.randf_range(-amt, amt), _rng.randf_range(-amt, amt))
		else:
			camera.offset = Vector2.ZERO


func _update_tutorials() -> void:
	if _tutorial_index >= _tutorial_steps.size():
		return
	var step: Array = _tutorial_steps[_tutorial_index]
	if elapsed >= float(step[0]):
		hud.show_hint(String(step[1]), 5.0)
		_tutorial_index += 1


func _update_interact() -> void:
	if _ended or not player.alive:
		hud.set_prompt("")
		return
	_interact_target = ""
	var text := ""
	var pd := player.global_position
	if gate:
		var dg := pd.distance_to(gate.global_position)
		if dg < 120.0:
			if gate.is_open:
				text = "DOCK AT DIVE STATION"
				_interact_target = "gate"
			else:
				var remaining := shards_required - shards_collected
				text = "GATE SEALED  //  %d SHARD%s REMAIN" % [remaining, "" if remaining == 1 else "S"]
				_interact_target = "gate_locked"
	if beacon:
		if pd.distance_to(beacon.global_position) < 120.0:
			text = "FINAL TRANSMISSION  //  MAKE YOUR CHOICE"
			_interact_target = "beacon"
	var dgate := _nearest_domain()
	if dgate:
		text = "E // ENTER " + dgate.domain_name
		_interact_target = "domain"
	if text.is_empty() and _scan_cd <= 0.0 and _nearest_scannable() != null:
		text = "R // SCAN"
	hud.set_prompt(text)


func _handle_interact() -> void:
	if _ended or not player or not player.alive or _paused:
		return
	match _interact_target:
		"gate":
			_open_station()
		"gate_locked":
			AudioManager.play_sfx("deny", -4.0)
			hud.notify("THE GATE REQUIRES ALL %d RESONANCE SHARDS" % shards_required, UI.RED, 2.4)
		"beacon":
			_open_ending_choice()
		"domain":
			var dgate := _nearest_domain()
			if dgate:
				start_domain(dgate)


# ---------------------------------------------------------------- trench chart

func _toggle_map() -> void:
	if map_screen == null or _ended:
		return
	if map_screen.visible:
		_on_map_closed()
		return
	_paused = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.set_prompt("")
	map_screen.open()


func _on_map_closed() -> void:
	if _ended:
		return
	_paused = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


# ---------------------------------------------------------------- codex scanner

const SCAN_RANGE := 380.0


func _nearest_scannable() -> Node:
	if player == null or not player.alive:
		return null
	var best: Node = null
	var best_d := SCAN_RANGE
	for e in enemies:
		if is_instance_valid(e) and e.health > 0.0 and not e._dead:
			var d := player.global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	for group in [wreck_nodes, landmark_nodes, bubble_plants, lifepods]:
		for n in group:
			if not is_instance_valid(n):
				continue
			var d := player.global_position.distance_to(n.global_position)
			if d < best_d:
				best_d = d
				best = n
	if boss and is_instance_valid(boss) and boss.health > 0.0:
		var db: float = player.global_position.distance_to(boss.global_position)
		if db < best_d:
			best = boss
	return best


func _scan_id(node: Node) -> String:
	if node is Enemy:
		var e := node as Enemy
		return "apex" if e.size_scale > 1.5 else String(e.kind)
	if node is DomainBoss:
		return "domain_guardian"
	if node is Leviathan:
		return "leviathan"
	if node is Wreck:
		return "wreck"
	if node is Lifepod:
		return "lifepod"
	if node is Landmark:
		return "landmark_" + String((node as Landmark).style)
	if node is BubblePlant:
		return "bubble_plant"
	return ""


func try_scan() -> void:
	if _ended or _paused or player == null or not player.alive or _scan_cd > 0.0:
		return
	_scan_cd = 0.9
	var target := _nearest_scannable()
	if target == null:
		AudioManager.play_sfx("deny", -10.0)
		hud.notify("NO SCANNABLE TARGET IN RANGE", UI.MUTED, 1.6)
		return
	var result: Dictionary = GameState.scan_codex(_scan_id(target))
	if result.is_empty():
		return
	var entry: Dictionary = result.get("entry", {})
	var fresh := bool(result.get("new", false))
	var display := String(entry.get("title", ""))
	if target is Landmark:
		var lm := target as Landmark
		if not lm.place_name.is_empty():
			display = lm.place_name
		if not lm.discovered:
			lm.discovered = true
			GameState.discover_place(lm.place_id, lm.place_name, lm.style, sector_index)
	spawn_ring(target.global_position, info.get("accent", UI.CYAN), 20.0, 140.0, 0.5, 2.0)
	if fresh:
		AudioManager.play_sfx("shard", -14.0, 1.15, 0.03)
		hud.show_comms("NEREID // CODEX", "SCAN COMPLETE — " + display, 4.2)
		hud.notify("CODEX ENTRY LOGGED  //  +%d RES" % int(entry.get("res", 12.0)), UI.CYAN, 3.0)
	else:
		AudioManager.play_sfx("hit", -16.0, 1.4, 0.03)
		hud.notify("CODEX ENTRY ALREADY LOGGED", UI.MUTED, 1.8)


func _update_places() -> void:
	if player == null or not player.alive:
		return
	for mark in landmark_nodes:
		if not is_instance_valid(mark) or mark.discovered:
			continue
		if player.global_position.distance_to(mark.global_position) < 430.0:
			mark.discovered = true
			var fresh: bool = GameState.discover_place(mark.place_id, mark.place_name, mark.style, sector_index)
			AudioManager.play_sfx("interact", -15.0, 0.9, 0.03)
			hud.show_location(mark.place_name, "%s  //  %s" % [String(info.get("name", "")), _style_label(mark.style)])
			if fresh:
				hud.notify("PLACE DISCOVERED  //  " + mark.place_name, UI.CYAN, 3.0)


func _style_label(style_name: String) -> String:
	match style_name:
		"arch": return "SUNKEN ARCH"
		"kelp": return "KELP SPIRE"
		"reef": return "CORAL ARCH"
		"rift": return "THERMAL CHIMNEY"
		"river": return "BRINE FOSSIL"
		"void": return "LEVIATHAN SKELETON"
		"crystal": return "CRYSTAL FORMATION"
		"core": return "OBSIDIAN PILLARS"
		"city": return "SUNKEN ARCOLOGY"
	return "LANDMARK"


# ---------------------------------------------------------------- navigation

## BFS flow field toward the player, rebuilt a few times a second.
func _rebuild_nav() -> void:
	if gen == null or player == null or not player.alive:
		return
	var total := gen.width * gen.height
	if _nav_field.size() != total:
		_nav_field.resize(total)
	_nav_field.fill(-1)
	var c := gen.cell_of(player.global_position)
	if c.x < 0 or c.y < 0 or c.x >= gen.width or c.y >= gen.height:
		return
	if gen.is_wall(c.x, c.y):
		return
	var start := c.y * gen.width + c.x
	_nav_field[start] = 0
	var queue := PackedInt32Array([start])
	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		var d := _nav_field[idx]
		var x := idx % gen.width
		var y := int(idx / gen.width)
		for off in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var nx: int = x + int(off.x)
			var ny: int = y + int(off.y)
			if nx < 0 or ny < 0 or nx >= gen.width or ny >= gen.height:
				continue
			var ni := ny * gen.width + nx
			if _nav_field[ni] != -1 or gen.is_wall(nx, ny):
				continue
			_nav_field[ni] = d + 1
			queue.append(ni)


## Direction of the next step toward the player, or ZERO if unreachable.
func nav_dir(from: Vector2) -> Vector2:
	if gen == null or _nav_field.size() != gen.width * gen.height:
		return Vector2.ZERO
	var c := gen.cell_of(from)
	if c.x < 0 or c.y < 0 or c.x >= gen.width or c.y >= gen.height:
		return Vector2.ZERO
	var idx := c.y * gen.width + c.x
	var d := _nav_field[idx]
	if d <= 0:
		return Vector2.ZERO
	var best := d
	var best_dir := Vector2.ZERO
	for off in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var nx: int = c.x + int(off.x)
		var ny: int = c.y + int(off.y)
		if nx < 0 or ny < 0 or nx >= gen.width or ny >= gen.height:
			continue
		var qd := _nav_field[ny * gen.width + nx]
		if qd >= 0 and qd < best:
			best = qd
			best_dir = Vector2(off)
	return best_dir.normalized()


func _update_warnings() -> void:
	var ratio := player.o2 / maxf(1.0, player.max_o2)
	if ratio < 0.20 and not _warned_o2:
		_warned_o2 = true
		hud.notify("OXYGEN CRITICAL  //  FIND A CANISTER OR DOCK", UI.RED, 3.2)
		AudioManager.play_sfx("alarm", -4.0, 1.0, 0.02)
	if ratio > 0.42:
		_warned_o2 = false
	var hr := player.hull / maxf(1.0, player.max_hull)
	if hr < 0.30 and not _warned_hull:
		_warned_hull = true
		hud.notify("HULL INTEGRITY CRITICAL", UI.RED, 2.6)
	if hr > 0.55:
		_warned_hull = false
	if player.battery < 12.0 and not _warned_power:
		_warned_power = true
		hud.notify("REACTOR LOW  //  TORPEDOES AND BOOST LIMITED", UI.AMBER, 2.6)
	if player.battery > 35.0:
		_warned_power = false


# ---------------------------------------------------------------- progression

func _story_beat() -> void:
	var recovered := GameState.unlock_log(sector_index)
	await get_tree().create_timer(3.1).timeout
	if not is_inside_tree():
		return
	var line: String = String(GameState.SECTOR_COMMS[clampi(sector_index, 0, GameState.SECTOR_COMMS.size() - 1)])
	hud.show_comms("HALCYON // DR. IMARA VALE", line, 8.5)
	if recovered:
		hud.notify("BLACK BOX FRAGMENT RECOVERED  //  ARCHIVE UPDATED", UI.VIOLET, 3.4)
		AudioManager.play_sfx("shard", -10.0, 1.4)


func gain_xp(amount: float, pos := Vector2.ZERO) -> void:
	if _ended or GameState.run.is_empty():
		return
	var gained := GameState.add_xp(amount)
	if pos != Vector2.ZERO and gained >= 1.0:
		float_text(pos + Vector2(0, -30), "+%d RES" % int(round(gained)), UI.VIOLET, 12)


func _on_resonance_surge(tier: int) -> void:
	if _ended or not is_inside_tree():
		return
	if hud:
		hud.notify("RESONANCE SURGE %02d  //  CHOOSE AN EVOLUTION" % tier, UI.VIOLET, 3.2)
	AudioManager.play_sfx("upgrade", -6.0, 0.9)
	_open_boon_draft.call_deferred()


func _open_boon_draft() -> void:
	if _draft_open or _ended or not is_inside_tree() or GameState.test_mode:
		return
	if GameState.pending_boons() <= 0:
		return
	if player == null or not player.alive:
		return
	var choices := GameState.roll_boon_choices(3)
	if choices.is_empty():
		GameState.clear_pending_boons()
		return
	_draft_open = true
	_paused = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	hud.set_prompt("")
	boon_draft.open(choices)


func _on_boon_chosen(id: String) -> void:
	var def := GameState.boon_def(id)
	GameState.grant_boon(id)
	_draft_open = false
	_paused = false
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	if hud:
		hud.notify("EVOLUTION INSTALLED  //  " + String(def.get("name", id)).to_upper(), UI.VIOLET, 2.8)
	AudioManager.play_sfx("upgrade", -3.0)
	GameState.save_run()
	if GameState.pending_boons() > 0:
		_queue_next_draft()


func _queue_next_draft() -> void:
	await get_tree().create_timer(0.45, true).timeout
	if is_inside_tree():
		_open_boon_draft()


func _check_depth_milestones() -> void:
	if is_boss or _ended:
		return
	var span := float(info.get("depth_end", 1000.0)) - float(info.get("depth_start", 0.0))
	if span <= 0.0:
		return
	var ratio := (current_depth - float(info.get("depth_start", 0.0))) / span
	for mark in [0.35, 0.65, 0.90]:
		if ratio < mark or _depth_flags.has(mark):
			continue
		_depth_flags[mark] = true
		gain_xp(14.0)
		var line := "Pressure is climbing. Something large is moving below your lights."
		if mark >= 0.9:
			line = "The gate is close. I can hear the trench breathing through the hull."
		hud.show_comms("HALCYON // DR. IMARA VALE", line, 5.0)
		if mark >= 0.9:
			GameState.add_resource("crystal", 3)
			hud.notify("DEEP PRESSURE  //  RESONANCE SPIKE  +14 RES", UI.VIOLET, 3.0)


func _rupture_shockwave(pos: Vector2, damage: float) -> void:
	if _shock_depth >= 2:
		return
	_shock_depth += 1
	spawn_ring(pos, Color(0.62, 0.86, 1.0), 16.0, 200.0, 0.45, 2.5)
	for e in enemies.duplicate():
		if is_instance_valid(e) and e.global_position.distance_to(pos) < 190.0:
			e.take_damage(damage, pos)
	_shock_depth -= 1


func _ambient_event() -> void:
	if player == null or not player.alive:
		return
	var p := player.global_position
	match biome:
		"shelf":
			spawn_ring(p, Color(0.55, 1.0, 0.95), 60.0, 420.0, 1.6, 1.5)
			AudioManager.play_sfx("sonar", -30.0, 1.7, 0.02)
			hud.notify("SUNLIGHT FAILS ABOVE YOU", UI.MUTED, 2.4)
		"kelp":
			var ang := _rng.randf() * TAU
			var kp := p + Vector2(cos(ang), sin(ang)) * _rng.randf_range(420.0, 700.0)
			spawn_ring(kp, Color(0.55, 0.95, 0.55), 40.0, 380.0, 2.0, 1.6)
			AudioManager.play_sfx("dive", -26.0, 0.8, 0.05)
			hud.notify("THE KELP SHIFTS — SOMETHING MOVES INSIDE IT", UI.MUTED, 2.6)
		"reef":
			spawn_ring(p, Color(0.5, 0.8, 1.0), 80.0, 520.0, 2.4, 1.8)
			AudioManager.play_sfx("sonar", -26.0, 1.4, 0.04)
			hud.notify("JELLY BLOOM DRIFTING IN", UI.CYAN, 2.4)
		"rift":
			var ang2 := _rng.randf() * TAU
			var rp := p + Vector2(cos(ang2), sin(ang2)) * _rng.randf_range(360.0, 620.0)
			spawn_ring(rp, Color(1.0, 0.45, 0.18), 70.0, 560.0, 1.8, 2.2)
			AudioManager.play_sfx("explosion", -24.0, 0.7, 0.06)
			add_trauma(0.22)
			hud.notify("THERMAL SURGE — VENT ERUPTION", UI.AMBER, 2.6)
		"river":
			_surge = 2.4
			spawn_ring(p, Color(0.65, 0.9, 0.5), 90.0, 480.0, 2.0, 1.4)
			AudioManager.play_sfx("boost", -26.0, 0.8, 0.05)
			hud.notify("BRINE CURRENT — BRACE", UI.AMBER, 2.6)
		"void":
			var ang3 := _rng.randf() * TAU
			var vp := p + Vector2(cos(ang3), sin(ang3)) * _rng.randf_range(900.0, 1300.0)
			spawn_ring(vp, Color(0.7, 0.45, 1.0), 160.0, 900.0, 3.0, 2.4)
			AudioManager.play_sfx("roar", -20.0, 0.5, 0.04)
			add_trauma(0.4)
			hud.notify("SOMETHING VAST PASSES IN THE DARK", UI.VIOLET, 3.0)
		"crystal":
			spawn_ring(p, Color(0.6, 1.0, 0.95), 50.0, 420.0, 1.8, 1.2)
			AudioManager.play_sfx("shard", -26.0, 1.2, 0.03)
			hud.notify("THE HOLLOW SINGS BACK", UI.CYAN, 2.6)
		"core":
			spawn_ring(p, Color(1.0, 0.35, 0.4), 120.0, 760.0, 2.4, 2.4)
			AudioManager.play_sfx("roar", -24.0, 0.55, 0.05)
			_hud_objective("DESTROY THE LEVIATHAN", "THE WARDEN STIRS")
		"open":
			match _rng.randi_range(0, 3):
				0:
					spawn_ring(p, Color(0.5, 1.0, 0.9), 50.0, 380.0, 1.4, 1.4)
					AudioManager.play_sfx("sonar", -28.0, 1.5, 0.02)
				1:
					var ang := _rng.randf() * TAU
					spawn_ring(p + Vector2(cos(ang), sin(ang)) * 600.0, Color(1.0, 0.45, 0.42), 90.0, 620.0, 2.2, 2.0)
					AudioManager.play_sfx("roar", -27.0, 0.6, 0.03)
				2:
					AudioManager.play_sfx("dive", -26.0, 0.8, 0.05)
					hud.notify("A CURRENT ROLLS THROUGH THE OPEN TRENCH", UI.MUTED, 2.4)
				_:
					spawn_ring(p, Color(0.55, 0.95, 0.55), 40.0, 340.0, 1.8, 1.4)
					AudioManager.play_sfx("shard", -26.0, 1.2, 0.03)
		_:
			match _rng.randi_range(0, 2):
				0:
					var ang := _rng.randf() * TAU
					var rp := p + Vector2(cos(ang), sin(ang)) * _rng.randf_range(700.0, 1100.0)
					spawn_ring(rp, Color(1.0, 0.45, 0.42), 90.0, 620.0, 2.2, 2.0)
					AudioManager.play_sfx("roar", -27.0, 0.6, 0.03)
				1:
					AudioManager.play_sfx("alarm", -30.0, 0.55, 0.05)
					hud.notify("HULL STRESS  //  THE TRENCH SHIFTS", UI.MUTED, 2.0)
				_:
					spawn_ring(p, Color(0.5, 1.0, 0.9), 30.0, 320.0, 1.2, 1.5)
					AudioManager.play_sfx("sonar", -28.0, 1.6, 0.02)


func _open_ending_choice() -> void:
	if _ended or beacon == null or _paused:
		return
	_paused = true
	get_tree().paused = true
	hud.set_prompt("")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioManager.play_sfx("interact", -4.0)
	ending_choice.open()


func _on_ending_chosen(ending: String) -> void:
	_paused = false
	get_tree().paused = false
	_activate_beacon(ending)


func _play_cutscene(id: String, done := Callable()) -> void:
	if GameState.test_mode or cinematic == null or GameState.cutscene(id).is_empty():
		if done.is_valid():
			done.call()
		return
	cinematic.play(id, done)


func _depth_at(pos: Vector2) -> float:
	var f := clampf(pos.y / (float(gen.height) * CELL), 0.0, 1.0)
	return lerpf(float(info.get("depth_start", 0.0)), float(info.get("depth_end", 1000.0)), f)


func _reveal_around(pos: Vector2, radius: float) -> void:
	var c := gen.cell_of(pos)
	var r := int(ceil(radius))
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			if x < 0 or y < 0 or x >= gen.width or y >= gen.height:
				continue
			if Vector2(x - c.x, y - c.y).length() <= radius:
				var idx := y * gen.width + x
				if explored[idx] == 0:
					explored[idx] = 1
					explored_version += 1


# ---------------------------------------------------------------- combat / fx

func spawn_torpedo(pos: Vector2, dir: Vector2) -> void:
	var t := Torpedo.new()
	t.world = self
	t.position = pos
	t.direction = dir
	t.speed = 830.0
	var hull_ratio := 1.0
	if player:
		hull_ratio = player.hull / maxf(1.0, player.max_hull)
	var dmg := GameState.torpedo_damage(hull_ratio)
	if randf() < GameState.crit_chance():
		dmg *= 2.0
	t.damage = dmg
	add_child(t)


func spawn_pellet(pos: Vector2, dir: Vector2) -> void:
	var t := Torpedo.new()
	t.world = self
	t.position = pos
	t.direction = dir
	t.speed = 940.0
	t.life = 0.5
	t.size = 0.5
	t.quiet = true
	var hull_ratio := 1.0
	if player:
		hull_ratio = player.hull / maxf(1.0, player.max_hull)
	t.damage = GameState.torpedo_damage(hull_ratio) * 0.42
	add_child(t)


## Piercing energy lance: damages every predator along the ray, stops at rock.
func fire_lance(origin: Vector2, dir: Vector2) -> void:
	var max_len := 620.0
	var dist := 0.0
	while dist < max_len:
		var probe := dist + 12.0
		if gen and gen.is_wall_at(origin + dir * probe):
			break
		dist = probe
	var beam := BeamFx.new()
	beam.position = origin
	beam.end_offset = dir * maxf(dist, 40.0)
	beam.color = Color(0.55, 0.95, 1.0)
	beam.width = 8.0
	add_child(beam)
	var hull_ratio := 1.0
	if player:
		hull_ratio = player.hull / maxf(1.0, player.max_hull)
	var dmg := GameState.torpedo_damage(hull_ratio) * 2.1
	if randf() < GameState.crit_chance():
		dmg *= 2.0
	_damage_along_ray(origin, dir, dist, 34.0, dmg)
	add_trauma(0.3)


func _damage_along_ray(origin: Vector2, dir: Vector2, length: float, half_width: float, damage: float) -> void:
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var rel: Vector2 = e.global_position - origin
		var t := clampf(rel.dot(dir), 0.0, length)
		if (rel - dir * t).length() < half_width + e.body_radius:
			e.take_damage(damage, origin)
	if boss and is_instance_valid(boss) and boss.health > 0.0:
		var rel: Vector2 = boss.global_position - origin
		var t := clampf(rel.dot(dir), 0.0, length)
		if (rel - dir * t).length() < half_width + 56.0:
			boss.take_damage(damage)
	for p in pylons:
		if is_instance_valid(p):
			var pr: Vector2 = p.global_position - origin
			var pt := clampf(pr.dot(dir), 0.0, length)
			if (pr - dir * pt).length() < half_width + p.body_radius:
				p.take_damage(damage)


# ---------------------------------------------------------------- deep charges

func spawn_mine(pos: Vector2) -> void:
	if mines.size() >= 4:
		var old: Node = mines.pop_front()
		if is_instance_valid(old):
			old._explode()
	var m := Mine.new()
	m.world = self
	m.position = _nearest_floor(pos)
	add_child(m)
	mines.append(m)


## Called by a Mine when it detonates. Heavy blast with distance falloff.
func detonate_mine(mine: Node) -> void:
	mines.erase(mine)
	var pos: Vector2 = mine.global_position
	spawn_explosion(pos, 1.8, Color(1.0, 0.55, 0.35))
	spawn_ring(pos, Color(1.0, 0.6, 0.4), 20.0, 240.0, 0.5, 3.0)
	add_trauma(0.5)
	AudioManager.play_sfx("explosion", -4.0, 1.0, 0.06)
	var hull_ratio := 1.0
	if player:
		hull_ratio = player.hull / maxf(1.0, player.max_hull)
	var base := GameState.torpedo_damage(hull_ratio) * 1.9
	for e in enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var d: float = e.global_position.distance_to(pos)
		if d < Mine.BLAST_RADIUS + e.body_radius:
			e.take_damage(base * lerpf(1.0, 0.45, d / (Mine.BLAST_RADIUS + e.body_radius)), pos)
	if boss and is_instance_valid(boss) and boss.health > 0.0:
		var db: float = boss.global_position.distance_to(pos)
		if db < Mine.BLAST_RADIUS + 60.0:
			boss.take_damage(base * lerpf(1.0, 0.45, db / (Mine.BLAST_RADIUS + 60.0)), pos)
	for p in pylons:
		if is_instance_valid(p):
			var dp: float = p.global_position.distance_to(pos)
			if dp < Mine.BLAST_RADIUS + p.body_radius:
				p.take_damage(base * lerpf(1.0, 0.45, dp / (Mine.BLAST_RADIUS + p.body_radius)))


func spawn_hostile_projectile(pos: Vector2, dir: Vector2, damage: float) -> void:
	var t := Torpedo.new()
	t.world = self
	t.hostile = true
	t.position = pos
	t.direction = dir
	t.speed = 330.0
	t.damage = damage
	t.life = 4.0
	add_child(t)


func spawn_pickup(kind: String, amount: int, pos: Vector2) -> void:
	if gen and gen.is_wall_at(pos):
		pos = _nearest_floor(pos)
	var p := Pickup.new()
	p.world = self
	p.kind = kind
	p.amount = amount
	p.position = pos
	add_child(p)


func spawn_enemy(kind: String, pos: Vector2, max_count := 30, elite := false) -> void:
	if enemies.size() >= max_count:
		return
	if gen and gen.is_wall_at(pos):
		pos = _nearest_floor(pos)
	var e := Enemy.new()
	e.kind = kind
	e.elite = elite
	e.world = self
	e.position = pos
	add_child(e)
	enemies.append(e)


## A kaiju-class breacher: huge, slow, and it announces itself.
func spawn_kaiju(pos: Vector2) -> Enemy:
	var k := Enemy.new()
	k.kind = "kaiju"
	k.world = self
	k.position = _nearest_floor(pos)
	add_child(k)
	enemies.append(k)
	if hud:
		hud.notify("KAIJU SIGNATURE DETECTED IN THE TRENCH", UI.RED, 3.2)
	AudioManager.play_sfx("alarm", -10.0, 0.8, 0.04)
	return k


func _spawn_domains() -> void:
	var specs := [
		["TRIAL OF THE TIDEWARDEN", Color(0.40, 1.0, 0.92)],
		["TRIAL OF THE HOLLOW CHOIR", Color(0.78, 0.58, 1.0)],
	]
	for i in specs.size():
		var gate := DomainGate.new()
		gate.world = self
		gate.domain_name = String(specs[i][0])
		gate.element = specs[i][1]
		gate.position = _far_floor_cell(1000.0 + i * 400.0)
		add_child(gate)
		domains.append(gate)


func _nearest_domain() -> DomainGate:
	if player == null:
		return null
	var best: DomainGate = null
	var best_d := 150.0
	for gate in domains:
		if not is_instance_valid(gate) or gate.cleared or gate.active:
			continue
		var d := player.global_position.distance_to(gate.global_position)
		if d < best_d:
			best_d = d
			best = gate
	return best


func start_domain(gate: DomainGate) -> void:
	if gate == null or not is_instance_valid(gate) or gate.cleared or gate.active or boss != null:
		return
	gate.active = true
	AudioManager.play_sfx("interact", -4.0)
	AudioManager.play_sfx("roar", -8.0, 0.8, 0.03)
	var b := DomainBoss.new()
	b.world = self
	b.domain = gate
	b.boss_name = gate.domain_name
	b.element = gate.element
	b.position = _nearest_floor(gate.global_position + Vector2(0, -260))
	add_child(b)
	boss = b
	b.start()
	hud.show_boss()
	hud.boss_name.text = gate.domain_name
	hud.set_boss_mode(true)
	hud.notify("DOMAIN CHALLENGE  //  " + gate.domain_name, gate.element, 3.2)
	_hud_objective("DEFEAT " + gate.domain_name, "DOMAIN CHALLENGE  //  THREE PHASES")
	AudioManager.play_music("domain", 1.2)
	spawn_ring(gate.global_position, gate.element, 60.0, 980.0, 1.8, 5.0)
	add_trauma(0.4)


func spawn_domain_pylons(b: DomainBoss) -> void:
	for i in 3:
		var ang := -PI * 0.5 + TAU * i / 3.0
		var p := DomainPylon.new()
		p.world = self
		p.boss = b
		p.element = b.element
		p.position = _nearest_floor(b.global_position + Vector2(cos(ang), sin(ang)) * 280.0)
		add_child(p)
		pylons.append(p)
		b.pylons.append(p)
		spawn_ring(p.position, b.element, 20.0, 200.0, 0.6, 3.0)


func on_domain_boss_died(b: DomainBoss) -> void:
	if boss == b:
		boss = null
	for p in pylons.duplicate():
		if is_instance_valid(p):
			p.queue_free()
	pylons.clear()
	if hud:
		hud.hide_boss()
		hud.set_boss_mode(false)
	AudioManager.play_music("dive", 2.0)
	var gate = b.domain
	if gate and is_instance_valid(gate):
		gate.active = false
		gate.cleared = true
	gain_xp(320.0, b.global_position)
	GameState.add_resource("crystal", 10)
	GameState.add_resource("bio", 8)
	var choices: Array = GameState.roll_boon_choices(1)
	if choices.size() > 0:
		GameState.grant_boon(String(choices[0]))
	for i in 6:
		var loot := "crystal" if i % 2 == 0 else "bio"
		spawn_pickup(loot, 1, b.global_position + Vector2(_rng.randf_range(-90, 90), _rng.randf_range(-60, 60)))
	_refresh_objective()
	if hud:
		hud.notify("DOMAIN CLEARED  //  EVOLUTION GRANTED", UI.AMBER, 3.6)
		if gate:
			hud.show_location(String(gate.domain_name) + " CLEARED", "DOMAIN COMPLETE")


func _spawn_kaiju_roaming() -> void:
	if gen.enemy_cells.is_empty():
		return
	var cell: Vector2i = gen.enemy_cells[0]
	for c in gen.enemy_cells:
		if c.y > cell.y:
			cell = c
	spawn_kaiju(gen.world_pos(cell))


func on_kaiju_aggro(_k: Enemy) -> void:
	if kaiju_active:
		return
	kaiju_active = true
	AudioManager.play_music("kaiju", 1.0)
	if hud:
		hud.show_comms("NEREID // BREACH WARNING", "KAIJU-CLASS LIFEFORM AGGRO. IT CAME UP THROUGH THE SEAM — KILL IT OR RUN.", 5.0)
		hud.notify("KAIJU AGGRO  //  DOOM PROTOCOL ENGAGED", UI.RED, 3.0)


func _nearest_floor(pos: Vector2) -> Vector2:
	var c := gen.cell_of(pos)
	for radius in range(1, 8):
		for y in range(c.y - radius, c.y + radius + 1):
			for x in range(c.x - radius, c.x + radius + 1):
				if gen.is_floor(x, y):
					return gen.world_pos(Vector2i(x, y))
	return gen.world_pos(gen.spawn)


func spawn_muzzle(pos: Vector2, dir: Vector2) -> void:
	Fx.burst(self, pos, Color(0.7, 1.0, 1.0), 7, 190.0, 0.55, 0.28)
	var ring := FxRing.new()
	add_child(ring)
	ring.setup(pos, Color(0.6, 1.0, 1.0), 4.0, 34.0, 0.18, 2.0)


func spawn_impact(pos: Vector2, color: Color, count := 5) -> void:
	Fx.burst(self, pos, color, count, 110.0, 0.5, 0.4)


func spawn_explosion(pos: Vector2, scale := 1.0, color := Color(1.0, 0.6, 0.35)) -> void:
	var ring := FxRing.new()
	add_child(ring)
	ring.setup(pos, color, 6.0, 100.0 * scale, 0.5 * scale, 3.0)
	Fx.burst(self, pos, color, int(12 * scale) + 4, 210.0 * scale, 1.0 * scale, 0.7)
	Fx.burst(self, pos, Color(0.5, 0.7, 0.7), int(7 * scale) + 2, 120.0 * scale, 0.8 * scale, 0.9)
	add_trauma(0.18 * scale)


func spawn_ring(pos: Vector2, color: Color, from_r: float, to_r: float, dur: float, width := 3.0) -> void:
	var ring := FxRing.new()
	add_child(ring)
	ring.setup(pos, color, from_r, to_r, dur, width)


func sonar_pulse(pos: Vector2) -> void:
	sonar_time = 8.0
	_flash_sonar_light(pos)
	# Active sonar is loud. Anything nearby now knows where you are.
	if player != null:
		player.noise = 1.0
	for e in enemies:
		if is_instance_valid(e) and e.global_position.distance_to(pos) < 1100.0:
			e._aggro = true
			e._growl_cd = 0.0
	spawn_ring(pos, Color(0.6, 1.0, 0.95), 22.0, 1200.0, 1.5, 4.0)
	spawn_ring(pos, Color(0.45, 0.9, 1.0), 10.0, 760.0, 1.0, 2.0)
	_reveal_around(pos, 18.0)
	var shock := GameState.sonar_damage()
	if shock > 0.0:
		for e in enemies.duplicate():
			if is_instance_valid(e) and e.global_position.distance_to(pos) < 540.0:
				e.take_damage(shock, pos)
				spawn_ring(e.global_position, Color(0.72, 0.62, 1.0), 12.0, 46.0, 0.35, 2.0)
		hud.notify("ECHO ARRAY  //  CONTACTS SHOCKED", UI.VIOLET, 2.0)
		hud.notify("SONAR PING  //  CONTACTS REVEALED", UI.VIOLET, 1.8)
	else:
		hud.notify("SONAR PING  //  CONTACTS REVEALED", UI.VIOLET, 1.8)


## The ping is a real light pulse, not just rings: it sweeps the room and
## briefly reveals geometry that the headlamp cannot reach.
func _flash_sonar_light(pos: Vector2) -> void:
	if _sonar_light == null:
		_sonar_light = PointLight2D.new()
		_sonar_light.name = "SonarLight"
		_sonar_light.texture = LightKit.radial()
		_sonar_light.color = Color(0.45, 0.95, 1.0)
		_sonar_light.shadow_enabled = false
		_sonar_light.enabled = false
		add_child(_sonar_light)
	_sonar_light.global_position = pos
	_sonar_light.texture_scale = 0.6
	_sonar_light.energy = 3.4
	_sonar_light.enabled = true
	_sonar_light_t = 0.0


func float_text(pos: Vector2, text: String, color: Color, font_size := 16) -> void:
	if not is_inside_tree():
		return
	var l := UI.label(text, font_size, color, UI.BODY_BOLD)
	l.size = Vector2(120, 24)
	l.position = pos + Vector2(-60, -26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.z_index = 40
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 30.0, 0.9).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.25)
	tw.chain().tween_callback(func():
		if is_instance_valid(l):
			l.queue_free()
	)


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


func notify(text: String, color := UI.CYAN, duration := 2.8) -> void:
	if hud:
		hud.notify(text, color, duration)


# ---------------------------------------------------------------- events

func collect_shard(shard: ResonanceShard) -> void:
	if _ended:
		return
	shards_collected += 1
	shard_positions.erase(shard.position)
	shard_nodes.erase(shard)
	spawn_explosion(shard.global_position, 1.2, Color(0.55, 1.0, 0.9))
	spawn_ring(shard.global_position, Color(0.6, 1.0, 0.9), 20.0, 420.0, 0.8, 3.0)
	float_text(shard.global_position, "RESONANCE SHARD", Color(0.6, 1.0, 0.9), 17)
	GameState.run["stats"]["cores"] = int(GameState.run["stats"].get("cores", 0)) + 1
	gain_xp(30.0, shard.global_position)
	if _shard_voice < GameState.SHARD_COMMS.size():
		hud.show_comms("HALCYON // DR. IMARA VALE", String(GameState.SHARD_COMMS[_shard_voice]), 5.5)
		_shard_voice += 1
	if shards_collected >= shards_required:
		if gate and not gate.is_open:
			gate.open()
			gain_xp(45.0)
			hud.notify("ALL SHARDS RECOVERED  //  DIVE GATE UNSEALED", UI.GREEN, 4.0)
			AudioManager.play_sfx("upgrade", -2.0)
			add_trauma(0.3)
	else:
		hud.notify("RESONANCE SHARD %d / %d  SECURED" % [shards_collected, shards_required], UI.CYAN, 3.0)
	_refresh_objective()
	GameState.save_run()


func on_ore_destroyed(pos: Vector2) -> void:
	gain_xp(4.0, pos)


func enemy_died(e: Enemy) -> void:
	if e == null or not is_instance_valid(e):
		return
	var kind := e.kind
	var elite := e.elite
	var pos := e.global_position
	enemies.erase(e)
	var base: float = {"angler": 16.0, "jelly": 12.0, "eel": 22.0, "kaiju": 140.0}.get(kind, 15.0)
	if elite:
		base *= 2.5
	gain_xp(base, pos)
	if kind == "kaiju":
		# The doom track fades once the last kaiju is down.
		var remaining := false
		for other in enemies:
			if is_instance_valid(other) and other.kind == "kaiju" and not other._dead:
				remaining = true
				break
		if not remaining:
			kaiju_active = false
			AudioManager.play_music("dive", 2.0)
			if hud:
				hud.notify("KAIJU DOWN  //  THE SEAM GOES QUIET", UI.CYAN, 3.0)
	if player and player.alive:
		var heal := GameState.heal_on_kill()
		if heal > 0.0:
			player.heal(heal)
		var shock := GameState.shockwave_damage()
		if shock > 0.0:
			_rupture_shockwave(pos, shock)


func on_player_hurt(amount: float) -> void:
	if hud:
		hud.flash_damage(clampf(amount / 30.0, 0.25, 1.0))


func on_player_death(pos: Vector2) -> void:
	if _ended:
		return
	_ended = true
	var iron := GameState.is_iron_dive()
	var tier := GameState.tier()
	var cargo := GameState.total_cargo()
	spawn_explosion(pos, 2.2, Color(1.0, 0.5, 0.3))
	for i in 5:
		spawn_explosion(pos + Vector2(_rng.randf_range(-50, 50), _rng.randf_range(-50, 50)), 1.0)
	add_trauma(1.0)
	hud.set_prompt("")
	AudioManager.stop_music(2.0)
	AudioManager.stop_ambience(2.0)
	var stats: Dictionary = GameState.run.get("stats", {})
	stats["deaths"] = int(stats.get("deaths", 0)) + 1
	GameState.run["stats"] = stats
	_sync_run_state()
	if iron:
		GameState.save_meta()
		GameState.delete_run()
	else:
		GameState.save_run()
	await get_tree().create_timer(1.9).timeout
	if not is_inside_tree():
		return
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var cause := "NEREID's hull failed at %s metres. Vale's last transmission is still looping in the dark." % _thousands(int(current_depth))
	if player.o2 <= 0.0:
		cause = "Oxygen reserves depleted at %s metres. The pressure finished what the trench started." % _thousands(int(current_depth))
	if iron:
		cause = "IRON DIVE LOST. The trench keeps NEREID. Your resonance record survives."
	game_over.show_result(current_depth, String(info.get("name", "")), int(stats.get("kills", 0)), cargo, float(stats.get("time", 0.0)), cause, iron, tier)


func on_boss_defeated(pos: Vector2) -> void:
	if _ended:
		return
	boss_defeated = true
	boss = null
	hud.hide_boss()
	hud.set_boss_mode(false)
	hud.set_objective("ACTIVATE THE ABYSSAL BEACON", "THE LEVIATHAN IS SILENT")
	GameState.add_kill()
	gain_xp(300.0, pos)
	GameState.save_run()
	AudioManager.stop_music(3.0)
	hud.notify("LEVIATHAN DESTROYED  //  THE CORE IS SILENT", UI.GREEN, 4.0)
	hud.show_comms("HALCYON // DR. IMARA VALE", "It is done. The warden is silent. The lattice is open, NEREID. Come to the beacon. We decide the rest together.", 8.0)
	add_trauma(1.0)
	beacon = AbyssalBeacon.new()
	beacon.world = self
	beacon.position = _nearest_floor(pos)
	add_child(beacon)
	for i in 4:
		var drop_pos := _nearest_floor(beacon.position + Vector2(_rng.randf_range(-90, 90), _rng.randf_range(-70, 70)))
		spawn_pickup(_random_pickup_kind(), 1, drop_pos)


func _activate_beacon(ending := "ignite") -> void:
	if beacon == null or _ended:
		return
	_ended = true
	beacon.activate()
	hud.set_prompt("")
	if player:
		player.velocity = Vector2.ZERO
		player.set_physics_process(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var stats: Dictionary = (GameState.run.get("stats", {}) as Dictionary).duplicate()
	stats["cargo"] = GameState.total_cargo()
	stats["sector_reached"] = sector_index + 1
	stats["tier"] = GameState.tier()
	stats["xp_total"] = GameState.xp_total()
	stats["boons"] = GameState.boon_total()
	stats["contract"] = GameState.contract_name()
	stats["iron"] = GameState.is_iron_dive()
	stats["ending"] = ending
	GameState.finish_victory(ending)
	GameState.save_meta()
	await get_tree().create_timer(1.8).timeout
	if not is_inside_tree():
		return
	get_tree().paused = true
	hud.visible = false
	AudioManager.stop_ambience(1.0)
	var cid := "dawn" if ending == "ignite" else "sever"
	_play_cutscene(cid, func(): victory.show_result(stats, ending))


# ---------------------------------------------------------------- UI flow

func _hud_objective(text: String, progress: String) -> void:
	if hud:
		hud.set_objective(text, progress)


func _refresh_objective() -> void:
	if hud == null:
		return
	if open_map:
		_hud_objective("EXPLORE THE OPEN TRENCH", "FREE DIVE  //  CODEX %d / %d" % [GameState.codex_count(), GameState.CODEX.size()])
		return
	if is_boss:
		if beacon:
			_hud_objective("MAKE THE FINAL CHOICE", "THE WARDEN IS SILENT")
		elif boss_defeated:
			_hud_objective("REACH THE ABYSSAL BEACON", "SIGNAL ACQUIRED")
		else:
			_hud_objective("DESTROY THE LEVIATHAN", "THREAT LEVEL  //  EXTREME")
		return
	if gate and gate.is_open:
		_hud_objective("DOCK AT THE DIVE STATION", "SECTOR CLEARED  //  GATE UNSEALED")
	else:
		_hud_objective("RECOVER RESONANCE SHARDS", "SHARDS  %d / %d" % [shards_collected, shards_required])


func get_objective() -> String:
	if open_map:
		return "EXPLORE THE OPEN TRENCH"
	if is_boss:
		if beacon or boss_defeated:
			return "MAKE THE FINAL CHOICE"
		return "DESTROY THE LEVIATHAN"
	if gate and gate.is_open:
		return "DOCK AT THE DIVE STATION"
	return "RECOVER RESONANCE SHARDS"


func get_progress() -> String:
	if open_map:
		return "FREE DIVE  //  CODEX %d / %d  //  NO GATE" % [GameState.codex_count(), GameState.CODEX.size()]
	if is_boss:
		if beacon or boss_defeated:
			return "THE WARDEN IS SILENT"
		return "THREAT LEVEL  //  EXTREME"
	if gate and gate.is_open:
		return "SECTOR CLEARED  //  GATE UNSEALED"
	return "SHARDS  %d / %d" % [shards_collected, shards_required]


func _open_station() -> void:
	if _ended or not gate or not gate.is_open:
		return
	_paused = true
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	station.open()
	AudioManager.play_sfx("interact", -6.0)


func _on_station_closed() -> void:
	station.visible = false
	get_tree().paused = false
	_paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _on_dive_requested() -> void:
	station.visible = false
	_paused = false
	AudioManager.play_sfx("dive", -2.0)
	GameState.advance_sector()
	var next_id := "to_%d" % GameState.sector_index()
	_play_cutscene(next_id, func():
		get_tree().paused = false
		Fader.go_to("res://scenes/World.tscn")
	)


func _on_surface_requested() -> void:
	_sync_run_state()
	GameState.save_run()
	GameState.save_meta()
	GameState.load_meta()
	get_tree().paused = false
	Fader.go_to("res://scenes/MainMenu.tscn")


func _on_new_dive() -> void:
	GameState.start_new_run()
	get_tree().paused = false
	Fader.go_to("res://scenes/World.tscn")


func _pause() -> void:
	if _ended or _paused:
		return
	_paused = true
	_sync_run_state()
	GameState.save_run()
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	pause_menu.open()
	AudioManager.play_sfx("interact", -10.0)


func _resume() -> void:
	pause_menu.visible = false
	get_tree().paused = false
	_paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


func _restart_sector() -> void:
	if GameState.is_iron_dive():
		_on_surface_requested()
		return
	_sync_run_state()
	GameState.run["hull"] = GameState.max_hull()
	GameState.run["o2"] = GameState.max_o2()
	GameState.run["battery"] = GameState.max_battery()
	GameState.save_run()
	get_tree().paused = false
	Fader.go_to("res://scenes/World.tscn")


func _retry_sector() -> void:
	if GameState.run.is_empty():
		get_tree().paused = false
		Fader.go_to("res://scenes/MainMenu.tscn")
		return
	GameState.run["hull"] = GameState.max_hull()
	GameState.run["o2"] = GameState.max_o2()
	GameState.run["battery"] = GameState.max_battery()
	GameState.save_run()
	get_tree().paused = false
	Fader.go_to("res://scenes/World.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _ended and not _paused:
		get_viewport().set_input_as_handled()
		_pause()
	elif event.is_action_pressed("interact") and not _ended and not _paused:
		get_viewport().set_input_as_handled()
		_handle_interact()
	elif event.is_action_pressed("scan") and not _ended and not _paused:
		get_viewport().set_input_as_handled()
		try_scan()
	elif event.is_action_pressed("map") and not _ended and not _paused:
		get_viewport().set_input_as_handled()
		_toggle_map()


func _sync_checkpoint() -> void:
	player.refill()
	_sync_run_state()
	GameState.save_run()


func _sync_run_state() -> void:
	if GameState.run.is_empty() or player == null:
		return
	GameState.run["hull"] = player.hull
	GameState.run["o2"] = player.o2
	GameState.run["battery"] = player.battery
	GameState.run["stats"]["depth"] = maxf(float(GameState.run["stats"].get("depth", 0.0)), current_depth)
	GameState.run["stats"]["time"] = maxf(0.0, float(GameState.run["stats"].get("time", 0.0)))


func _autosave() -> void:
	_sync_run_state()
	GameState.save_run()
	GameState.save_meta()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_sync_run_state()
		GameState.save_meta()


func is_boss_sector() -> bool:
	return is_boss


func _random_ore_kind() -> String:
	# Richer, stranger salvage as the trench deepens.
	var t := float(sector_index) / maxf(1.0, float(GameState.SECTORS.size() - 1))
	var r := _rng.randf()
	if r < lerpf(0.62, 0.30, t):
		return "ferrite"
	if r < lerpf(0.80, 0.62, t):
		return "crystal"
	return "bio"


func _random_pickup_kind() -> String:
	var r := _rng.randf()
	if r < 0.30:
		return "o2"
	if r < 0.52:
		return "battery"
	if r < 0.64:
		return "hull"
	if r < 0.84:
		return "ferrite"
	return "crystal"


func _thousands(v: int) -> String:
	var s := str(v)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


# ---------------------------------------------------------------- debug

func debug_teleport_to_shard() -> void:
	if shard_nodes.size() > 0 and is_instance_valid(shard_nodes[0]):
		player.global_position = shard_nodes[0].global_position + Vector2(60, 40)
		camera.global_position = player.global_position
		camera.reset_smoothing()


func debug_collect_all_shards() -> void:
	for s in shard_nodes.duplicate():
		if is_instance_valid(s):
			collect_shard(s)
			s.queue_free()


func debug_spawn_boss_near_player() -> void:
	if boss == null:
		boss = Leviathan.new()
		boss.world = self
		boss.position = player.global_position + Vector2(200, 0)
		add_child(boss)
		boss.begin()
