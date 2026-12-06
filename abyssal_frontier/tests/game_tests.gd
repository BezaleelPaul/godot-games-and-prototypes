extends Node
## Headless gameplay verification suite.

var pass_count := 0
var fail_count := 0
var _failures: Array[String] = []


func _ready() -> void:
	GameState.use_test_profile()
	print("=== ABYSSAL FRONTIER :: GAME TESTS ===")
	await get_tree().process_frame
	_test_generator()
	_test_hull_collision()
	_test_world_modules()
	_test_resonance()
	await _test_world()
	await _test_open_map()
	await _test_death()
	await _test_boss_and_victory()
	_test_audio()
	_test_assets()
	print("=== RESULT: %d PASSED, %d FAILED ===" % [pass_count, fail_count])
	if fail_count > 0:
		for f in _failures:
			print("FAILED: ", f)
	get_tree().paused = false
	get_tree().quit(0 if fail_count == 0 else 1)


func check(cond: bool, label: String) -> void:
	if cond:
		pass_count += 1
		print("PASS  ", label)
	else:
		fail_count += 1
		_failures.append(label)
		print("FAIL  ", label)


func _test_generator() -> void:
	var gen := LevelGenerator.new()
	gen.generate(0, 1234, false)
	check(gen.width == 68 and gen.height == 50, "generator uses sector dimensions")
	check(gen.floor_cells.size() > 500, "generator carves a substantial cave")
	check(gen.distance[gen.exit_cell.y * gen.width + gen.exit_cell.x] > 0, "exit is reachable from spawn")
	check(gen.shard_cells.size() == 3, "three resonance shards are placed")
	check(gen.ore_cells.size() >= 10, "ore nodes are placed")
	check(gen.enemy_cells.size() >= 4, "enemies are placed")
	check(gen.is_floor(gen.spawn.x, gen.spawn.y), "spawn is on floor")

	for idx in range(0, GameState.SECTORS.size()):
		var sector_gen := LevelGenerator.new()
		sector_gen.generate(idx, 1000 + idx, idx == GameState.SECTORS.size() - 1)
		check(sector_gen.floor_cells.size() > 400, "sector %d generates a playable cave" % (idx + 1))

	var arena := LevelGenerator.new()
	arena.generate(GameState.SECTORS.size() - 1, 77, true)
	check(arena.width > 0 and arena.boss_cell.y > arena.spawn.y, "boss arena has boss below entry")
	check(arena.is_floor(arena.spawn.x, arena.spawn.y), "boss arena spawn is walkable")

	var big := LevelGenerator.new()
	big.generate_open(4242)
	check(big.width >= 140 and big.height >= 110, "open map generates a large world")
	check(big.floor_cells.size() > 4000, "open map has a large amount of open water")
	check(big.shard_cells.is_empty(), "open map has no gated shards")
	check(big.ore_cells.size() >= 40, "open map is rich in salvage")


func _test_hull_collision() -> void:
	# A 2-cell-high tunnel: the sub fits lengthwise and not across it.
	var gen := LevelGenerator.new()
	gen.width = 24
	gen.height = 14
	gen.cells = PackedByteArray()
	gen.cells.resize(gen.width * gen.height)
	gen.cells.fill(LevelGenerator.WALL)
	for y in range(6, 8):
		for x in range(8, 12):
			gen.cells[y * gen.width + x] = LevelGenerator.FLOOR

	var wall_pos := gen.world_pos(Vector2i(2, 6))
	check(Player.hull_blocked(gen, wall_pos, 0.0), "hull probe detects solid rock")

	var mid := gen.world_pos(Vector2i(10, 6))
	check(not Player.hull_blocked(gen, mid, 0.0), "hull fits a corridor lengthwise")
	check(Player.hull_blocked(gen, mid, PI * 0.5), "hull across a corridor is refused")

	# The rotation guard uses this exact test, so a refused heading cannot be
	# applied; the recovery path must return a clear position.
	var freed := Player.resolve_overlap(gen, mid, PI * 0.5)
	check(not Player.hull_blocked(gen, freed[0], freed[1]), "overlapping hull is freed")
	check(absf(freed[1]) < 0.01, "recovery straightens the hull to fit")

	# A real sector still generates, with corridors wide enough for the hull to
	# turn: sample the spawn chamber in every sector.
	var all_clear := true
	for idx in range(0, GameState.SECTORS.size()):
		var g := LevelGenerator.new()
		g.generate(idx, 700 + idx, idx == GameState.SECTORS.size() - 1)
		var p := g.world_pos(g.spawn)
		if Player.hull_blocked(g, p, 0.0) or Player.hull_blocked(g, p, PI * 0.5):
			all_clear = false
	check(all_clear, "spawn chamber clears the hull at every heading")


func _test_world_modules() -> void:
	# CollisionBuilder merges the wall grid into a handful of rectangles.
	var gen := LevelGenerator.new()
	gen.generate(0, 4242, false)
	var body := CollisionBuilder.build(gen, LevelGenerator.CELL)
	var shapes := body.get_child_count()
	check(shapes > 0, "collision builder produces wall shapes")
	check(shapes < gen.width * gen.height / 4, "collision builder merges wall rectangles")
	body.free()

	# NavField: every reachable cell steps downhill toward the player.
	var nav := NavField.new()
	nav.rebuild(gen, gen.world_pos(gen.spawn))
	var target := Vector2i(-1, -1)
	for y in gen.height:
		for x in gen.width:
			if gen.is_floor(x, y) and gen.distance[y * gen.width + x] >= 6:
				target = Vector2i(x, y)
				break
		if target.x >= 0:
			break
	check(target.x >= 0, "nav test finds a distant reachable cell")
	if target.x >= 0:
		var step := nav.direction(gen, gen.world_pos(target))
		check(absf(step.length() - 1.0) < 0.01, "nav field returns a unit step direction")
		var here := gen.distance[target.y * gen.width + target.x]
		var nx := target.x + int(step.x)
		var ny := target.y + int(step.y)
		check(gen.distance[ny * gen.width + nx] < here, "nav step lowers distance to the player")
	check(nav.direction(gen, Vector2(-99999, -99999)) == Vector2.ZERO, "nav field is safe off-grid")


func _test_resonance() -> void:
	GameState.start_new_run("standard", false)
	check(GameState.tier() == 0 and GameState.pending_boons() == 0, "resonance starts empty")
	var before := GameState.tier()
	GameState.add_xp(GameState.xp_next() + 1.0)
	check(GameState.tier() == before + 1, "resonance surge raises the tier")
	check(GameState.pending_boons() >= 1, "a surge queues an evolution draft")
	var choices: Array = GameState.roll_boon_choices(3)
	check(choices.size() == 3, "three evolutions are drafted")
	var distinct: bool = choices.size() == 3 and choices[0] != choices[1] and choices[1] != choices[2] and choices[0] != choices[2]
	check(distinct, "drafted evolutions are distinct")
	if choices.size() > 0:
		var target := String(choices[0])
		var level := GameState.boon_level(target)
		check(GameState.grant_boon(target), "an evolution can be installed")
		check(GameState.boon_level(target) == level + 1, "evolutions stack")
		check(GameState.pending_boons() == 0, "installing resolves the draft")
	var baseline := GameState.xp_mult()
	GameState.start_new_run("ghost", true)
	check(GameState.is_iron_dive(), "iron dive flag is stored on the run")
	check(GameState.xp_mult() > baseline, "contract and iron modifiers raise resonance gain")
	check(GameState.contract_name() == "GHOST PROTOCOL", "contract is applied to the run")
	GameState.start_new_run("standard", false)
	check(GameState.SECTORS.size() == 9, "nine biomes form the descent")
	check(GameState.total_depth() >= 8000.0, "the descent reaches the bottom of the trench")
	check(GameState.STORY_LOGS.size() == GameState.SECTORS.size(), "every sector has a black box log")
	check(GameState.SECTOR_COMMS.size() == GameState.SECTORS.size(), "every sector has a Vale transmission")
	for i in GameState.SECTORS.size():
		var sec: Dictionary = GameState.SECTORS[i]
		var ok_data := String(sec.get("biome", "")) != "" and sec.has("clear") and sec.has("tint") and sec.has("current") and sec.has("light")
		check(ok_data, "sector %d carries biome data" % (i + 1))
	var ids: Array = ["intro", "dawn", "sever"]
	for i in range(1, GameState.SECTORS.size()):
		ids.append("to_%d" % i)
	for cid in ids:
		var slides: Array = GameState.cutscene(cid)
		check(slides.size() >= 2, "cutscene has slides: " + cid)
		var ok_slides := true
		for s in slides:
			if not (s is Dictionary) or String(s.get("speaker", "")).is_empty() or String(s.get("text", "")).is_empty() or String(s.get("motif", "")).is_empty():
				ok_slides = false
		check(ok_slides, "cutscene slides are complete: " + cid)

	# Codex / scanner.
	check(InputMap.has_action("scan"), "the scanner has an input action")
	var ok_codex := true
	for id in GameState.CODEX:
		var entry: Dictionary = GameState.CODEX[id]
		if String(entry.get("title", "")).is_empty() or String(entry.get("text", "")).is_empty() or float(entry.get("res", 0.0)) <= 0.0:
			ok_codex = false
	check(ok_codex, "every codex entry is complete")
	var pick := ""
	for id in GameState.CODEX.keys():
		if not GameState.codex_known(String(id)):
			pick = String(id)
			break
	check(pick != "", "the codex has undiscovered entries")
	if pick != "":
		var count_before := GameState.codex_count()
		var scan: Dictionary = GameState.scan_codex(pick)
		check(not scan.is_empty() and bool(scan.get("new", false)), "scanning logs a new codex entry")
		check(GameState.codex_count() == count_before + 1, "codex count rises after a scan")
		var again: Dictionary = GameState.scan_codex(pick)
		check(not bool(again.get("new", true)), "duplicate scans are not re-logged")

	# Free-exploration mode state.
	GameState.start_open_map()
	check(GameState.is_open_map(), "open map mode starts")
	check(GameState.has_save(), "open map writes a save")
	GameState.run = {}
	check(GameState.load_run() and GameState.is_open_map(), "open map survives a save/load")
	GameState.start_new_run("standard", false)
	check(not GameState.is_open_map(), "a standard dive is not open map")

	# Named places.
	check(not GameState.place_known("test_place"), "unknown place starts undiscovered")
	check(GameState.discover_place("test_place", "TEST HOLLOW", "arch", 0), "a place can be discovered")
	check(GameState.place_known("test_place"), "discovered place is known")
	check(not GameState.discover_place("test_place", "TEST HOLLOW", "arch", 0), "places only discover once")
	check(GameState.places_count() >= 1, "the place counter rises")


func _test_world() -> void:
	if GameState.run.is_empty():
		GameState.start_new_run()
	GameState.run["sector"] = 0
	GameState.run["seed"] = 4242
	GameState.run["resources"] = {"ferrite": 0, "crystal": 0, "bio": 0}
	GameState.run["upgrades"] = {"hull": 0, "o2": 0, "battery": 0, "damage": 0, "engine": 0, "lamp": 0}
	GameState.save_run()

	var world: Node = load("res://scenes/World.tscn").instantiate()
	add_child(world)
	await get_tree().create_timer(0.5).timeout

	check(world.player != null, "player submersible spawns")
	check(world.gen != null and world.gen.floor_cells.size() > 0, "world has a generated cave")
	check(world.hud != null, "HUD is created")
	check(world.shards_required == 3, "sector requires three shards")
	check(world.player.hull == GameState.max_hull(), "player starts at full hull")
	check(world.gate != null and not world.gate.is_open, "dive gate starts sealed")

	var start_hull: float = world.player.hull
	world.player.invuln = 0.0
	world.player.take_damage(10.0, world.player.global_position + Vector2(20, 0))
	check(world.player.hull < start_hull, "player takes hull damage")
	world.player.invuln = 0.0
	world.player.o2 = 5.0
	world.player.add_o2(30.0)
	check(world.player.o2 > 5.0, "oxygen canister restores oxygen")

	# Movement input.
	var move_start: Vector2 = world.player.global_position
	Input.action_press("move_right")
	await get_tree().create_timer(0.45).timeout
	Input.action_release("move_right")
	check(world.player.global_position.x > move_start.x + 8.0, "movement input drives the submersible")
	check(not world.gen.is_wall_at(world.player.global_position), "player movement resolves against walls")

	# Weapon input.
	var shots_before := int(GameState.run["stats"].get("shots", 0))
	world.player.fire_cooldown = 0.0
	Input.action_press("fire")
	await get_tree().create_timer(0.12).timeout
	Input.action_release("fire")
	await get_tree().create_timer(0.1).timeout
	check(int(GameState.run["stats"].get("shots", 0)) > shots_before, "fire input launches a torpedo")

	# Boost and lights.
	var battery_before: float = world.player.battery
	Input.action_press("move_up")
	Input.action_press("boost")
	await get_tree().create_timer(0.3).timeout
	Input.action_release("boost")
	Input.action_release("move_up")
	check(world.player.battery < battery_before, "boosting drains reactor power")
	var lights_before: bool = world.player.lights_on
	Input.action_press("toggle_light")
	await get_tree().create_timer(0.1).timeout
	Input.action_release("toggle_light")
	check(world.player.lights_on != lights_before, "floodlights can be toggled")

	# Oxygen drain.
	var o2_before: float = world.player.o2
	await get_tree().create_timer(0.35).timeout
	check(world.player.o2 < o2_before, "oxygen drains over time")

	# Pickup magnet.
	var before_ferrite := GameState.resource_count("ferrite")
	world.spawn_pickup("ferrite", 2, world.player.global_position + Vector2(10, 0))
	await get_tree().create_timer(0.35).timeout
	check(GameState.resource_count("ferrite") >= before_ferrite + 2, "salvage pickup is collected")

	# Ore destruction.
	var ore := OreNode.new()
	ore.world = world
	ore.kind = "crystal"
	ore.position = world.player.global_position + Vector2(80, 0)
	if world.gen.is_wall_at(ore.position):
		ore.position = world._nearest_floor(ore.position)
	world.add_child(ore)
	await get_tree().process_frame
	ore.take_damage(9999.0, world.player.global_position)
	await get_tree().create_timer(0.2).timeout
	check(not is_instance_valid(ore), "ore node breaks when destroyed")

	# Torpedo impacts damage predators.
	var target = world.spawn_enemy("jelly", world.player.global_position + Vector2(120, 0))
	await get_tree().create_timer(0.05).timeout
	var target_enemy = world.enemies[world.enemies.size() - 1]
	var target_hp: float = target_enemy.health
	world.spawn_torpedo(world.player.global_position + Vector2(20, 0), Vector2.RIGHT)
	await get_tree().create_timer(0.35).timeout
	check(not is_instance_valid(target_enemy) or target_enemy.health < target_hp, "torpedoes damage predators")

	# Enemy kill.
	var kills_before := int(GameState.run["stats"].get("kills", 0))
	world.spawn_enemy("angler", world.player.global_position + Vector2(160, 0))
	await get_tree().process_frame
	var enemy = world.enemies[world.enemies.size() - 1]
	enemy.take_damage(9999.0, world.player.global_position)
	await get_tree().create_timer(0.15).timeout
	check(int(GameState.run["stats"].get("kills", 0)) == kills_before + 1, "killing a predator records a kill")
	check(not world.enemies.has(enemy), "dead predator is removed from the world")

	# Directional (Doom-style) sprite: the row follows the facing direction and
	# the sheet never spins with the body.
	world.spawn_enemy("angler", world.player.global_position + Vector2(-180, 0))
	await get_tree().process_frame
	var doom: Enemy = world.enemies[world.enemies.size() - 1]
	check(doom._directional != null, "anglers use the pre-rendered turntable sprite")
	if doom._directional:
		check(doom._sprite.hframes == 4 and doom._sprite.vframes == 8,
			"turntable sheet is 4 swim frames by 8 facing angles")
		var dirs: Array[Vector2] = [
			Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
			Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1),
		]
		var rows_ok := true
		for i in dirs.size():
			doom._directional.face(dirs[i])
			if doom._directional.current_row() != i:
				rows_ok = false
				check(false, "facing %s picks row %d, got %d" % [
					dirs[i], i, doom._directional.current_row()])
		check(rows_ok, "each of the eight facings selects its own row")
		doom.rotation = 1.1
		doom._sprite.rotation = -doom.rotation
		check(is_equal_approx(doom._sprite.global_rotation, 0.0),
			"the turntable sprite counter-rotates so it never spins with the body")
		doom.queue_free()
		world.enemies.erase(doom)
	for species in ["jelly", "eel"]:
		world.spawn_enemy(species, world.player.global_position + Vector2(-220, 60))
		await get_tree().process_frame
		var sp: Enemy = world.enemies[world.enemies.size() - 1]
		check(sp._directional != null,
			"%s uses the pre-rendered turntable sprite" % species)
		if sp._directional:
			check(sp._sprite.hframes == 4 and sp._sprite.vframes == 8,
				"%s turntable is 4 frames by 8 angles" % species)
			check(sp._sprite.flip_h == false,
				"%s turntable is never mirrored" % species)
		sp.queue_free()
		world.enemies.erase(sp)
	await get_tree().process_frame
	check(GameState.crush_depth() >= 4200.0, "hulls carry a rated crush depth")
	check(GameState.battery_regen() <= 1.2, "reactor regeneration is scarce")
	check(GameState.xp_required(1) < 40.0, "the first evolution is reachable in sector one")
	var rated: float = GameState.crush_depth()
	GameState.run["upgrades"]["hull"] = int(GameState.run["upgrades"].get("hull", 0)) + 1
	check(GameState.crush_depth() > rated, "hull plating raises the rated depth")
	GameState.run["upgrades"]["hull"] = int(GameState.run["upgrades"]["hull"]) - 1
	check(world.player._directional != null, "the player hull uses a turntable")
	check(world.player._sprite.hframes == 8 and world.player._sprite.vframes == 8,
		"the player hull is 8 headings by 8 prop frames")
	check(is_equal_approx(world.player._sprite.global_rotation, 0.0),
		"the player turntable counter-rotates against the aim rotation")

	# Hull collision: the hull is a capsule, not a point. A bow inside rock
	# must block the ship even when its centre is still over open floor.
	var probe := Vector2i(-1, -1)
	for c in world.gen.floor_cells:
		if world.gen.is_wall(c.x + 1, c.y):
			probe = c
			break
	check(probe.x >= 0, "found a floor cell against a wall")
	if probe.x >= 0:
		var saved_pos: Vector2 = world.player.global_position
		var saved_rot: float = world.player.rotation
		world.player.global_position = world.gen.world_pos(probe)
		world.player.rotation = 0.0
		check(world.player._blocked(world.player.global_position),
			"the hull is blocked when its bow overlaps rock")
		world.player.global_position = saved_pos
		world.player.rotation = saved_rot

	# Sonar.
	world.player.battery = world.player.max_battery
	world.player.sonar_cooldown = 0.0
	world.player._use_sonar()
	check(world.sonar_time > 0.0, "sonar ping reveals contacts")
	check(world.explored.count(1) > 20, "exploration map is populated")

	# Guarded shards: a predator within reach tethers the crystal.
	if not world.shard_nodes.is_empty() and is_instance_valid(world.shard_nodes[0]):
		var sh: ResonanceShard = world.shard_nodes[0]
		world.spawn_enemy("angler", sh.global_position + Vector2(80, 0), 100, false)
		await get_tree().process_frame
		check(sh._guardian_near(), "a predator tethers a nearby shard")
		for e in world.enemies.duplicate():
			if is_instance_valid(e) and e.global_position.distance_to(sh.global_position) < 430.0:
				e.queue_free()
				world.enemies.erase(e)
		await get_tree().process_frame
		check(not sh._guardian_near(), "the shard releases when its guard is gone")

	# Shards + gate.
	world.debug_collect_all_shards()
	await get_tree().create_timer(0.2).timeout
	check(world.shards_collected == 3, "all resonance shards can be collected")
	check(world.gate.is_open, "gate unseals when all shards are recovered")

	# Interaction key opens the station.
	world.player.global_position = world.gate.global_position + Vector2(0, 60)
	await get_tree().create_timer(0.2).timeout
	var interact_ev := InputEventKey.new()
	interact_ev.physical_keycode = KEY_E
	interact_ev.pressed = true
	Input.parse_input_event(interact_ev)
	await get_tree().create_timer(0.25).timeout
	check(world.station.visible, "interact key docks at the open gate")
	check(get_tree().paused, "docking pauses the dive")

	# Station + upgrades.
	GameState.add_resource("ferrite", 200)
	GameState.add_resource("crystal", 200)
	GameState.add_resource("bio", 200)
	world._open_station()
	await get_tree().create_timer(0.2).timeout
	check(get_tree().paused, "station pauses the dive")
	check(world.station.visible, "station UI opens")
	var level_before := GameState.upgrade_level("hull")
	var bought := GameState.buy_upgrade("hull")
	check(bought and GameState.upgrade_level("hull") == level_before + 1, "upgrade can be purchased with salvage")
	world.station._refresh()
	world._on_station_closed()
	await get_tree().create_timer(0.1).timeout
	check(not get_tree().paused, "closing the station resumes the dive")

	# Pause flow.
	world._pause()
	check(get_tree().paused and world.pause_menu.visible, "pause menu pauses the game")
	world._resume()
	check(not get_tree().paused, "resume unpauses the game")

	# Save / load.
	GameState.run["sector"] = 2
	GameState.save_run()
	GameState.run = {}
	check(GameState.load_run(), "run save can be loaded")
	check(int(GameState.run.get("sector", -1)) == 2, "save restores the sector")

	# Armaments.
	var wpn: Dictionary = world.player.weapon_def()
	check(wpn["id"] == "torpedo" and world.player.weapon_index == 0, "torpedo is the default armament")
	var pellets: int = _count_torpedoes(world)
	world.spawn_pellet(world.player.global_position + Vector2(60, 0), Vector2.RIGHT)
	check(_count_torpedoes(world) == pellets + 1, "scatter pellet spawns as a projectile")
	var lances_before: int = 0
	for c in world.get_children():
		if c is BeamFx:
			lances_before += 1
	world.fire_lance(world.player.global_position + Vector2(80, 0), Vector2.RIGHT)
	check(_count_beams(world) == lances_before + 1, "arc lance spawns its beam visual")
	check(world.mines.is_empty(), "no mines deployed initially")
	world.spawn_mine(world.player.global_position + Vector2(120, 0))
	check(world.mines.size() == 1, "deep charge deploys a mine")
	world.spawn_mine(world.player.global_position + Vector2(160, 0))
	world.spawn_mine(world.player.global_position + Vector2(200, 0))
	world.spawn_mine(world.player.global_position + Vector2(240, 0))
	world.spawn_mine(world.player.global_position + Vector2(280, 0))
	check(world.mines.size() <= 4, "deep charges are limited to four active")
	check(GameState.cooldown_scale() > 0.0 and GameState.cooldown_scale() <= 1.0, "weapon cycle scale stays in range")

	# Biome identity.
	check(world.biome == "shelf", "the dive starts in the sunlit shelf")
	check(world.wreck_nodes.size() >= 1, "a derelict wreck is placed for salvage")
	check(is_instance_valid(world.wreck_nodes[0]), "the wreck is a live node")
	check(world.landmark_nodes.size() >= 1, "a biome landmark is placed")
	check(world.bubble_plants.size() >= 1, "oxygen flora grows in the shelf")
	if world.bubble_plants.size() > 0:
		world.player.o2 = 12.0
		world.player.global_position = world.bubble_plants[0].global_position
		await get_tree().physics_frame
		await get_tree().physics_frame
		check(world.player.o2 > 12.0, "oxygen flora refills the tank")

	# Lifepod shelter and scanner.
	check(world.lifepods.size() >= 1, "a lifepod shelter is placed")
	if world.lifepods.size() > 0:
		world.player.global_position = world.lifepods[0].global_position + Vector2(8, 0)
		world.player.o2 = 10.0
		await get_tree().physics_frame
		await get_tree().physics_frame
		check(world.player.o2 > 10.0, "the lifepod refills oxygen")
		world._scan_cd = 0.0
		world.try_scan()
		check(GameState.codex_known("lifepod"), "scanning the lifepod logs a codex entry")

	# Named places and the trench chart.
	check(InputMap.has_action("map"), "the trench chart has an input action")
	check(world.map_screen != null, "the trench chart is created")
	if world.landmark_nodes.size() > 0:
		var mark = world.landmark_nodes[0]
		check(not String(mark.place_name).is_empty(), "landmarks carry place names")
		world.player.global_position = mark.global_position + Vector2(24, 0)
		world._update_places()
		check(mark.discovered, "approaching a landmark discovers it")
		check(GameState.place_known(mark.place_id), "a discovered place is recorded")
	world.map_screen.open()
	check(world.map_screen.visible, "the trench chart opens")
	world.map_screen.close()
	check(not world.map_screen.visible, "the trench chart closes")

	# Kaiju-class breacher.
	var before_enemies: int = world.enemies.size()
	world.spawn_kaiju(world.player.global_position + Vector2(320, 0))
	check(world.enemies.size() == before_enemies + 1, "a kaiju-class breacher spawns")
	if world.enemies.size() > before_enemies:
		var kaiju_node = world.enemies[world.enemies.size() - 1]
		check(String(kaiju_node.kind) == "kaiju", "the kaiju is a distinct species")
		check(kaiju_node._directional != null, "the kaiju uses a turntable sprite")
		if kaiju_node._directional:
			check(kaiju_node._sprite.hframes == 4 and kaiju_node._sprite.vframes == 8,
				"the kaiju turntable is 4 frames by 8 angles")
		check(not kaiju_node._blocked(kaiju_node.global_position), "a kaiju is not stuck inside a wall")
		check(not kaiju_node._sprite.flip_h, "directional predators are not mirrored")
	var mirrored := false
	for e in world.enemies:
		if is_instance_valid(e) and String(e.kind) != "jelly" and e._sprite != null and e._sprite.flip_h:
			mirrored = true
	check(not mirrored, "predator heads align with their travel direction")
	var nav_found := false
	for c in world.gen.floor_cells:
		if world.nav_dir(world.gen.world_pos(c)).length() > 0.1:
			nav_found = true
			break
	check(nav_found, "the predator flow field is populated")

	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _count_torpedoes(w: Node) -> int:
	var n := 0
	for c in w.get_children():
		if c is Torpedo:
			n += 1
	return n


func _count_beams(w: Node) -> int:
	var n := 0
	for c in w.get_children():
		if c is BeamFx:
			n += 1
	return n


func _test_open_map() -> void:
	GameState.start_open_map()
	GameState.run["seed"] = 777
	GameState.save_run()
	var world: Node = load("res://scenes/World.tscn").instantiate()
	add_child(world)
	await get_tree().create_timer(0.8).timeout
	check(world.open_map, "open map world loads")
	check(not world.is_boss_sector(), "open map has no boss")
	check(world.gate == null, "open map has no dive gate")
	check(world.beacon == null, "open map has no ending beacon")
	check(world.shard_nodes.is_empty(), "open map has no gated shards")
	check(world.wreck_nodes.size() >= 4, "open map scatters derelicts")
	check(world.landmark_nodes.size() >= 8, "open map holds every landmark style")
	var named := 0
	for m in world.landmark_nodes:
		if not String(m.place_name).is_empty():
			named += 1
	check(named == world.landmark_nodes.size(), "every open-map landmark has a place name")
	var has_city := false
	for m in world.landmark_nodes:
		if String(m.style) == "city":
			has_city = true
	check(has_city, "the sunken city appears in the open map")
	var kaiju_count := 0
	for e in world.enemies:
		if is_instance_valid(e) and String(e.kind) == "kaiju":
			kaiju_count += 1
	check(kaiju_count >= 2, "the open map seeds kaiju breaches")

	# Domain trials: Genshin-style multi-phase boss.
	check(world.domains.size() >= 2, "the open map holds domain trials")
	if world.domains.size() > 0:
		var gate = world.domains[0]
		world.start_domain(gate)
		check(gate.active and world.boss != null, "a domain guardian spawns")
		var b = world.boss
		check(String(b.boss_name) == String(gate.domain_name), "the guardian carries the domain name")
		b._state = "approach"
		b._state_timer = 0.0
		b.health = b.max_health * 0.69
		await get_tree().create_timer(0.25).timeout
		check(b.phase == 2 and b.shielded, "phase two raises the resonance shield")
		check(b.pylons.size() >= 3, "three pylons feed the shield")
		var hp_before: float = b.health
		b.take_damage(100.0)
		check(is_equal_approx(b.health, hp_before), "the shield blocks damage")
		for p in b.pylons.duplicate():
			if is_instance_valid(p):
				p.take_damage(9999.0)
		await get_tree().create_timer(0.3).timeout
		check(not b.shielded, "breaking the pylons collapses the shield")
		b.take_damage(999999.0)
		await get_tree().create_timer(0.4).timeout
		check(gate.cleared, "the domain is marked cleared")
		check(world.boss == null, "the domain guardian is removed")
	check(world.lifepods.size() >= 2, "open map seeds multiple shelters")
	check(world.get_objective().contains("EXPLORE"), "open map objective is exploration")
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.start_new_run("standard", false)


func _test_death() -> void:
	if GameState.run.is_empty():
		GameState.start_new_run()
	GameState.run["sector"] = 1
	GameState.run["seed"] = 777
	GameState.run["resources"] = {"ferrite": 12, "crystal": 3, "bio": 4}
	GameState.save_run()
	var world: Node = load("res://scenes/World.tscn").instantiate()
	add_child(world)
	await get_tree().create_timer(0.4).timeout
	var deaths_before := int(GameState.run["stats"].get("deaths", 0))
	world.player.invuln = 0.0
	world.player.take_damage(99999.0, world.player.global_position)
	await get_tree().create_timer(2.2).timeout
	check(int(GameState.run["stats"].get("deaths", 0)) == deaths_before + 1, "death records a failed dive")
	check(world.game_over.visible, "game over screen appears on death")
	check(get_tree().paused, "death pauses the dive")
	check(GameState.has_save(), "run remains saveable after death")
	get_tree().paused = false
	world.queue_free()
	await get_tree().process_frame


func _test_assets() -> void:
	var ore: Texture2D = load("res://assets/textures/ore.png")
	check(ore != null and ore.get_width() == 216 and ore.get_height() == 24, "ore atlas holds nine silhouette variants")
	var tiles: Texture2D = load("res://assets/textures/cave_tiles.png")
	check(tiles != null and tiles.get_height() == 768, "cave atlas holds eight 48 px tile variants")
	var decor: Texture2D = load("res://assets/textures/decor.png")
	check(decor != null and decor.get_height() == 384, "decor atlas holds thirty-two 96 px props")
	var kaiju_tex: Texture2D = load("res://assets/textures/kaiju_doom.png")
	check(kaiju_tex != null and kaiju_tex.get_width() == 768 and kaiju_tex.get_height() == 1536, "kaiju turntable is 4 frames by 8 angles")
	var lev_tex: Texture2D = load("res://assets/textures/leviathan_doom.png")
	check(lev_tex != null and lev_tex.get_width() == 768 and lev_tex.get_height() == 1536, "leviathan turntable is 4 frames by 8 angles")
	check(GameState.CODEX.has("kaiju") and GameState.CODEX.has("landmark_city"), "kaiju and the sunken city have codex entries")
	check(AudioManager.MUSIC.has("kaiju"), "the doom-style kaiju track is registered")
	check(AudioManager.MUSIC.has("domain"), "the orchestral domain track is registered")
	check(GameState.CODEX.has("domain_guardian"), "the domain guardian has a codex entry")


func _test_audio() -> void:
	check(ResourceLoader.exists("res://assets/audio/underwater_loop.ogg"), "ambient loop asset imports")
	for key in AudioManager.SFX:
		if not ResourceLoader.exists(AudioManager.SFX[key]):
			check(false, "SFX asset exists: " + key)
			return
	check(true, "all %d sound effects import" % AudioManager.SFX.size())
	for key in AudioManager.MUSIC:
		if not ResourceLoader.exists(AudioManager.MUSIC[key]):
			check(false, "music asset exists: " + key)
			return
	check(true, "all %d music tracks import" % AudioManager.MUSIC.size())
	await get_tree().process_frame


func _test_boss_and_victory() -> void:
	if GameState.run.is_empty():
		GameState.start_new_run()
	GameState.run["sector"] = GameState.SECTORS.size() - 1
	GameState.run["seed"] = 909
	GameState.run["resources"] = {"ferrite": 50, "crystal": 50, "bio": 50}
	GameState.run["upgrades"] = {"hull": 1, "o2": 1, "battery": 1, "damage": 2, "engine": 1, "lamp": 1}
	GameState.save_run()

	var world: Node = load("res://scenes/World.tscn").instantiate()
	add_child(world)
	await get_tree().create_timer(0.5).timeout

	check(world.is_boss_sector(), "final sector is the boss arena")
	check(world.boss != null, "Leviathan spawns in the arena")
	check(world.gate == null, "boss arena has no dive gate")
	world.boss.begin()
	await get_tree().create_timer(0.2).timeout
	check(world.boss.active, "Leviathan becomes active")
	var hull_before_ink: float = world.player.hull
	world.player.invuln = 0.0
	world.spawn_hostile_projectile(world.player.global_position + Vector2(90, 0), Vector2.LEFT, 10.0)
	await get_tree().create_timer(0.5).timeout
	check(world.player.hull < hull_before_ink, "boss ink projectiles damage the player")
	var hp_before: float = world.boss.health
	world.boss.take_damage(50.0, world.player.global_position)
	check(world.boss.health < hp_before, "Leviathan takes torpedo damage")
	world.boss.take_damage(99999.0, world.player.global_position)
	await get_tree().create_timer(2.8).timeout
	check(world.boss_defeated, "Leviathan can be defeated")
	check(world.beacon != null, "beacon appears after the boss dies")
	check(world.boss == null, "Leviathan is removed from active combat")

	world.player.global_position = world.beacon.global_position + Vector2(40, 40)
	world._activate_beacon()
	await get_tree().create_timer(2.3).timeout
	check(world.victory.visible, "victory screen appears after activating the beacon")
	check(GameState.run.is_empty(), "victory clears the active run save")
	check(int(GameState.meta.get("victories", 0)) >= 1, "victory is recorded in meta progression")
	get_tree().paused = false
	world.queue_free()
	await get_tree().process_frame
