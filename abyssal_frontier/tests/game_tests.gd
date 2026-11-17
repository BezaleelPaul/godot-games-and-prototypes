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
	await _test_world()
	await _test_death()
	await _test_boss_and_victory()
	_test_audio()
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

	for idx in range(0, 5):
		var sector_gen := LevelGenerator.new()
		sector_gen.generate(idx, 1000 + idx, idx == 4)
		check(sector_gen.floor_cells.size() > 400, "sector %d generates a playable cave" % (idx + 1))

	var arena := LevelGenerator.new()
	arena.generate(4, 77, true)
	check(arena.width > 0 and arena.boss_cell.y > arena.spawn.y, "boss arena has boss below entry")
	check(arena.is_floor(arena.spawn.x, arena.spawn.y), "boss arena spawn is walkable")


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

	# Sonar.
	world.player.battery = world.player.max_battery
	world.player.sonar_cooldown = 0.0
	world.player._use_sonar()
	check(world.sonar_time > 0.0, "sonar ping reveals contacts")
	check(world.explored.count(1) > 20, "exploration map is populated")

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

	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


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
	GameState.run["sector"] = 4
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
