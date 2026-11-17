extends Node2D
## Abyssal Frontier — main dive scene. Owns the world, player, enemies and run flow.

const CELL := LevelGenerator.CELL
const AUTOSAVE_INTERVAL := 25.0

var info: Dictionary = {}
var sector_index := 0
var is_boss := false
var gen: LevelGenerator
var cave_layer: Node2D
var player: Player
var camera: Camera2D
var hud: HUD
var station: StationMenu
var pause_menu: PauseMenu
var game_over: GameOverScreen
var victory: VictoryScreen

var enemies: Array = []
var shard_nodes: Array = []
var shard_positions: Array[Vector2] = []
var shards_collected := 0
var shards_required := 3
var gate: ExitGate
var beacon: AbyssalBeacon
var boss: Leviathan = null
var boss_defeated := false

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


func _ready() -> void:
	randomize()
	_rng.randomize()
	GameState.ensure_run()
	_fps_log = OS.is_debug_build() and "--fpslog" in OS.get_cmdline_user_args()
	sector_index = GameState.sector_index()
	info = GameState.sector_data(sector_index)
	is_boss = sector_index == GameState.SECTORS.size() - 1
	depth_factor = float(sector_index) * 0.25
	gen = LevelGenerator.new()
	gen.generate(sector_index, int(GameState.run.get("seed", 12345)), is_boss)
	explored.resize(gen.width * gen.height)
	explored.fill(0)

	_setup_background()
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
	hud.show_intro(depth_text, String(info["name"]), String(info["brief"]), info.get("accent", UI.CYAN))
	_setup_tutorials()
	AudioManager.play_sfx("dive", -10.0, 1.0, 0.02)

	if is_boss:
		_hud_objective("DESTROY THE LEVIATHAN", "THREAT LEVEL  //  EXTREME")
		_run_boss_intro()
	else:
		hud.show_hint("RECOVER %d RESONANCE SHARDS TO UNSEAL THE DIVE GATE." % shards_required, 4.5)


# ---------------------------------------------------------------- setup

func _setup_background() -> void:
	var clears := [
		Color(0.018, 0.07, 0.09),
		Color(0.008, 0.035, 0.055),
		Color(0.035, 0.012, 0.02),
		Color(0.012, 0.008, 0.03),
		Color(0.025, 0.006, 0.012),
	]
	RenderingServer.set_default_clear_color(clears[clampi(sector_index, 0, 4)])
	var cm := CanvasModulate.new()
	var mods := [
		Color(0.92, 0.95, 0.95),
		Color(0.74, 0.82, 0.86),
		Color(0.84, 0.65, 0.65),
		Color(0.62, 0.60, 0.80),
		Color(0.92, 0.58, 0.66),
	]
	cm.color = mods[clampi(sector_index, 0, 4)]
	add_child(cm)


func _build_cave() -> void:
	var baked := CaveBaker.new().bake(gen, info)
	if baked == null:
		return
	cave_layer = baked
	add_child(cave_layer)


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
	layer.add_child(_snow)


func _spawn_entities() -> void:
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
		# A guaranteed oxygen cache near each shard keeps long dives fair.
		var cache := _nearest_floor(pos + Vector2(_rng.randf_range(-110, 110), _rng.randf_range(-110, 110)))
		spawn_pickup("o2", 1, cache)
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
		vent.position = gen.world_pos(c)
		add_child(vent)
	for c in gen.enemy_cells:
		var kinds: Array = info.get("enemies", ["angler"])
		spawn_enemy(String(kinds[_rng.randi_range(0, kinds.size() - 1)]), gen.world_pos(c))
	gate = ExitGate.new()
	gate.world = self
	gate.position = gen.world_pos(gen.exit_cell)
	add_child(gate)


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
		vent.position = gen.world_pos(c)
		add_child(vent)
	for c in gen.pickup_cells:
		spawn_pickup(_random_pickup_kind(), 1, gen.world_pos(c))
	boss = Leviathan.new()
	boss.world = self
	boss.position = gen.world_pos(gen.boss_cell)
	add_child(boss)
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
	]


# ---------------------------------------------------------------- runtime

func _process(delta: float) -> void:
	if player == null:
		return
	elapsed += delta
	if not GameState.run.is_empty():
		var stats: Dictionary = GameState.run["stats"]
		stats["time"] = float(stats.get("time", 0.0)) + delta
	if player.alive:
		current_depth = _depth_at(player.global_position)
		sonar_time = maxf(0.0, sonar_time - delta)
		explored_timer -= delta
		if explored_timer <= 0.0:
			explored_timer = 0.2
			_reveal_around(player.global_position, 7.0)
		depth_timer -= delta
		if depth_timer <= 0.0:
			depth_timer = 0.5
			GameState.record_depth(current_depth)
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
	# Camera.
	if camera:
		var target := player.global_position + player.aim_dir * 34.0
		var target_zoom := Vector2.ONE
		if boss and boss.active and not boss.dead:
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
			text = "ACTIVATE ABYSSAL BEACON"
			_interact_target = "beacon"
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
			_activate_beacon()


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
	t.damage = GameState.torpedo_damage()
	add_child(t)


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


func spawn_enemy(kind: String, pos: Vector2, max_count := 30) -> void:
	if enemies.size() >= max_count:
		return
	if gen and gen.is_wall_at(pos):
		pos = _nearest_floor(pos)
	var e := Enemy.new()
	e.kind = kind
	e.world = self
	e.position = pos
	add_child(e)
	enemies.append(e)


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
	spawn_ring(pos, Color(0.6, 1.0, 0.95), 22.0, 1200.0, 1.5, 4.0)
	spawn_ring(pos, Color(0.45, 0.9, 1.0), 10.0, 760.0, 1.0, 2.0)
	_reveal_around(pos, 18.0)
	hud.notify("SONAR PING  //  CONTACTS REVEALED", UI.VIOLET, 1.8)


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
	if shards_collected >= shards_required:
		if gate and not gate.is_open:
			gate.open()
			hud.notify("ALL SHARDS RECOVERED  //  DIVE GATE UNSEALED", UI.GREEN, 4.0)
			AudioManager.play_sfx("upgrade", -2.0)
			add_trauma(0.3)
	else:
		hud.notify("RESONANCE SHARD %d / %d  SECURED" % [shards_collected, shards_required], UI.CYAN, 3.0)
	_refresh_objective()
	GameState.save_run()


func on_ore_destroyed(_pos: Vector2) -> void:
	pass


func enemy_died(e: Enemy) -> void:
	enemies.erase(e)


func on_player_hurt(amount: float) -> void:
	if hud:
		hud.flash_damage(clampf(amount / 30.0, 0.25, 1.0))


func on_player_death(pos: Vector2) -> void:
	if _ended:
		return
	_ended = true
	spawn_explosion(pos, 2.2, Color(1.0, 0.5, 0.3))
	for i in 5:
		spawn_explosion(pos + Vector2(_rng.randf_range(-50, 50), _rng.randf_range(-50, 50)), 1.0)
	add_trauma(1.0)
	hud.set_prompt("")
	AudioManager.stop_music(2.0)
	AudioManager.stop_ambience(2.0)
	var stats: Dictionary = GameState.run.get("stats", {})
	stats["deaths"] = int(stats.get("deaths", 0)) + 1
	_sync_run_state()
	GameState.save_run()
	await get_tree().create_timer(1.9).timeout
	if not is_inside_tree():
		return
	get_tree().paused = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var cause := "NEREID's hull failed at %s metres." % _thousands(int(current_depth))
	if player.o2 <= 0.0:
		cause = "Oxygen reserves depleted. The pressure finished the hull at %s metres." % _thousands(int(current_depth))
	game_over.show_result(current_depth, String(info.get("name", "")), int(stats.get("kills", 0)), GameState.total_cargo(), float(stats.get("time", 0.0)), cause)


func on_boss_defeated(pos: Vector2) -> void:
	if _ended:
		return
	boss_defeated = true
	boss = null
	hud.hide_boss()
	hud.set_boss_mode(false)
	hud.set_objective("ACTIVATE THE ABYSSAL BEACON", "THE LEVIATHAN IS SILENT")
	GameState.add_kill()
	GameState.save_run()
	AudioManager.stop_music(3.0)
	hud.notify("LEVIATHAN DESTROYED  //  THE CORE IS SILENT", UI.GREEN, 4.0)
	add_trauma(1.0)
	beacon = AbyssalBeacon.new()
	beacon.world = self
	beacon.position = _nearest_floor(pos)
	add_child(beacon)
	for i in 4:
		var drop_pos := _nearest_floor(beacon.position + Vector2(_rng.randf_range(-90, 90), _rng.randf_range(-70, 70)))
		spawn_pickup(_random_pickup_kind(), 1, drop_pos)


func _activate_beacon() -> void:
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
	GameState.finish_victory()
	GameState.save_meta()
	await get_tree().create_timer(1.8).timeout
	if not is_inside_tree():
		return
	get_tree().paused = true
	hud.visible = false
	AudioManager.stop_ambience(1.0)
	victory.show_result(stats)


# ---------------------------------------------------------------- UI flow

func _hud_objective(text: String, progress: String) -> void:
	if hud:
		hud.set_objective(text, progress)


func _refresh_objective() -> void:
	if hud == null:
		return
	if is_boss:
		if beacon:
			_hud_objective("ACTIVATE THE ABYSSAL BEACON", "THE CORE IS SILENT")
		elif boss_defeated:
			_hud_objective("ACTIVATE THE ABYSSAL BEACON", "SIGNAL ACQUIRED")
		else:
			_hud_objective("DESTROY THE LEVIATHAN", "THREAT LEVEL  //  EXTREME")
		return
	if gate and gate.is_open:
		_hud_objective("DOCK AT THE DIVE STATION", "SECTOR CLEARED  //  GATE UNSEALED")
	else:
		_hud_objective("RECOVER RESONANCE SHARDS", "SHARDS  %d / %d" % [shards_collected, shards_required])


func get_objective() -> String:
	if is_boss:
		if beacon or boss_defeated:
			return "ACTIVATE THE ABYSSAL BEACON"
		return "DESTROY THE LEVIATHAN"
	if gate and gate.is_open:
		return "DOCK AT THE DIVE STATION"
	return "RECOVER RESONANCE SHARDS"


func get_progress() -> String:
	if is_boss:
		if beacon or boss_defeated:
			return "BEACON AWAITING ACTIVATION"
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
	GameState.advance_sector()
	get_tree().paused = false
	_paused = false
	AudioManager.play_sfx("dive", -2.0)
	Fader.go_to("res://scenes/World.tscn")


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
	_sync_run_state()
	GameState.run["hull"] = GameState.max_hull()
	GameState.run["o2"] = GameState.max_o2()
	GameState.run["battery"] = GameState.max_battery()
	GameState.save_run()
	get_tree().paused = false
	Fader.go_to("res://scenes/World.tscn")


func _retry_sector() -> void:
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
	var r := _rng.randf()
	match sector_index:
		0: return "ferrite" if r < 0.62 else ("crystal" if r < 0.8 else "bio")
		1: return "ferrite" if r < 0.42 else ("crystal" if r < 0.66 else "bio")
		2: return "ferrite" if r < 0.38 else ("crystal" if r < 0.68 else "bio")
		_: return "ferrite" if r < 0.28 else ("crystal" if r < 0.64 else "bio")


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
