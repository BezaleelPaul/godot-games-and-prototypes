extends Node
## Development screenshot harness. Run with:
##   godot --path . res://tests/ScreenshotRunner.tscn -- --mode=game
## Saves PNGs to /tmp/opencode/shots.

var _out := "/tmp/opencode/shots"
var _world: Node = null


func _ready() -> void:
	GameState.use_test_profile()
	GameState.settings["show_fps"] = false
	Engine.max_fps = 60
	await get_tree().process_frame
	var mode := "menu"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			mode = arg.substr(7)
	DirAccess.make_dir_recursive_absolute(_out)
	match mode:
		"menu":
			await _menu()
		"confirm":
			await _confirm()
		"game":
			await _game(0, true)
		"clean":
			await _game(0, false)
		"sector2":
			await _game(1, true)
		"sector3":
			await _game(2, true)
		"sector5":
			await _game(4, true)
		"sector7":
			await _game(6, true)
		"boss":
			await _boss()
		"leviathan":
			await _leviathan_shot()
		"openmap":
			await _open_map()
		"chart":
			await _chart()
		"kaiju":
			await _kaiju()
		"angler":
			await _angler_ring()
		"city":
			await _city()
		"domain":
			await _domain()
		"station":
			await _station()
		"death":
			await _death()
		"pause":
			await _pause()
		"victory":
			await _victory()
	get_tree().paused = false
	get_tree().quit()


func _menu() -> void:
	var scene: Node = load("res://scenes/MainMenu.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.2).timeout
	await _shot("01_menu.png")
	scene._on_settings()
	await get_tree().create_timer(0.35).timeout
	await _shot("02_settings.png")
	scene._settings._close()
	await get_tree().create_timer(0.2).timeout
	scene._on_help()
	await get_tree().create_timer(0.35).timeout
	await _shot("03_help.png")
	scene._help._close()


func _confirm() -> void:
	if GameState.run.is_empty():
		GameState.start_new_run()
	GameState.run["sector"] = 2
	GameState.save_run()
	var scene: Node = load("res://scenes/MainMenu.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	scene._on_new_dive()
	await get_tree().create_timer(0.35).timeout
	await _shot("05_confirm.png")


func _prepare(sector: int) -> void:
	if GameState.run.is_empty():
		GameState.start_new_run()
	GameState.run["sector"] = sector
	GameState.run["seed"] = 90210 + sector * 31
	GameState.run["resources"] = {"ferrite": 60, "crystal": 40, "bio": 35}
	GameState.run["upgrades"] = {"hull": 1, "o2": 1, "battery": 1, "damage": 1, "engine": 1, "lamp": 0}
	GameState.save_run()
	_world = load("res://scenes/World.tscn").instantiate()
	add_child(_world)


func _game(sector: int, combat := false) -> void:
	_prepare(sector)
	await get_tree().create_timer(5.0).timeout
	if combat and _world:
		var p: Player = _world.player
		for i in 3:
			_world.spawn_enemy(["angler", "jelly", "eel"][i % 3], p.global_position + Vector2(220 + i * 90, -120 + i * 110))
		_world.spawn_pickup("crystal", 1, p.global_position + Vector2(80, 40))
		await get_tree().create_timer(0.6).timeout
	await _shot("10_game_%d.png" % sector)
	# Reveal the route for a map shot.
	_world.sonar_pulse(_world.player.global_position)
	await get_tree().create_timer(0.35).timeout
	await _shot("11_sonar_%d.png" % sector)


func _open_map() -> void:
	GameState.start_open_map()
	GameState.run["seed"] = 90210
	GameState.run["resources"] = {"ferrite": 40, "crystal": 30, "bio": 20}
	GameState.save_run()
	_world = load("res://scenes/World.tscn").instantiate()
	add_child(_world)
	await get_tree().create_timer(5.0).timeout
	if _world:
		var p: Player = _world.player
		for i in 3:
			_world.spawn_enemy(["angler", "jelly", "eel"][i], p.global_position + Vector2(200 + i * 110, -100 + i * 90))
	await get_tree().create_timer(0.5).timeout
	await _shot("21_openmap.png")


func _chart() -> void:
	GameState.start_open_map()
	GameState.run["seed"] = 90210
	GameState.save_run()
	_world = load("res://scenes/World.tscn").instantiate()
	add_child(_world)
	await get_tree().create_timer(4.0).timeout
	if _world:
		_world.explored.fill(1)
		_world.explored_version += 1
		for mark in _world.landmark_nodes:
			mark.discovered = true
			GameState.discover_place(mark.place_id, mark.place_name, mark.style, _world.sector_index)
		_world._toggle_map()
	await get_tree().create_timer(0.5).timeout
	await _shot("22_chart.png")


func _kaiju() -> void:
	_prepare(4)
	await get_tree().create_timer(4.5).timeout
	if _world:
		var p: Player = _world.player
		_world.spawn_kaiju(p.global_position + Vector2(340, -40))
		await get_tree().create_timer(0.8).timeout
	await _shot("23_kaiju.png")


## Visual check for the Doom-style turntable: one angler per facing angle.
func _angler_ring() -> void:
	_prepare(0)
	await get_tree().create_timer(4.5).timeout
	if _world == null:
		return
	var p: Player = _world.player
	var dirs: Array[Vector2] = [
		Vector2.RIGHT, Vector2(1, 1), Vector2.DOWN, Vector2(-1, 1),
		Vector2.LEFT, Vector2(-1, -1), Vector2.UP, Vector2(1, -1),
	]
	var slots: Array[Vector2] = [
		Vector2(-170, -170), Vector2(0, -190), Vector2(170, -170),
		Vector2(-200, 0), Vector2(200, 0),
		Vector2(-170, 170), Vector2(0, 190), Vector2(170, 170),
	]
	for i in slots.size():
		_world.spawn_enemy("angler", p.global_position + slots[i])
	await get_tree().process_frame
	for i in mini(dirs.size(), _world.enemies.size()):
		var e = _world.enemies[_world.enemies.size() - 1 - i]
		if is_instance_valid(e):
			e.speed = 0.0
			e.velocity = Vector2.ZERO
			e._facing = dirs[i]
			if e._directional:
				e._directional.face(dirs[i])
				e.rotation = dirs[i].angle()
				e._sprite.rotation = -e.rotation
	await get_tree().create_timer(0.4).timeout
	await _shot("25_angler_ring.png")


func _city() -> void:
	_prepare(7)
	await get_tree().create_timer(3.0).timeout
	if _world:
		for mark in _world.landmark_nodes:
			if String(mark.style) == "city":
				_world.player.global_position = mark.global_position + Vector2(0, 140)
				_world.camera.global_position = _world.player.global_position
				_world.camera.reset_smoothing()
				break
		await get_tree().create_timer(0.8).timeout
	await _shot("24_city.png")


func _domain() -> void:
	GameState.start_open_map()
	GameState.run["seed"] = 90210
	GameState.save_run()
	_world = load("res://scenes/World.tscn").instantiate()
	add_child(_world)
	await get_tree().create_timer(4.0).timeout
	if _world and _world.domains.size() > 0:
		var gate = _world.domains[0]
		_world.player.global_position = gate.global_position + Vector2(0, 210)
		_world.camera.global_position = _world.player.global_position
		_world.camera.reset_smoothing()
		await get_tree().create_timer(0.4).timeout
		await _shot("25_domain_gate.png")
		_world.start_domain(gate)
		await get_tree().create_timer(2.4).timeout
		await _shot("26_domain_boss.png")


func _station() -> void:
	_prepare(0)
	await get_tree().create_timer(0.7).timeout
	_world.debug_collect_all_shards()
	await get_tree().create_timer(0.3).timeout
	_world._open_station()
	await get_tree().create_timer(0.6).timeout
	await _shot("20_station.png")


func _boss() -> void:
	_prepare(4)
	await get_tree().create_timer(6.0).timeout
	if _world.boss:
		_world.player.global_position = _world.boss.global_position + Vector2(0, 300)
		_world.player.aim_dir = Vector2.UP
		_world.camera.global_position = _world.player.global_position
		_world.camera.reset_smoothing()
	await get_tree().create_timer(1.2).timeout
	await _shot("30_boss.png")


## Guarantees the leviathan is on screen, independent of sector setup.
func _leviathan_shot() -> void:
	_prepare(4)
	await get_tree().create_timer(4.5).timeout
	if _world == null:
		return
	var p: Player = _world.player
	var b := Leviathan.new()
	b.world = _world
	b.position = p.global_position + Vector2(470, -60)
	_world.add_child(b)
	_world.boss = b
	b.begin()
	await get_tree().create_timer(1.6).timeout
	await _shot("31_leviathan.png")


func _death() -> void:
	_prepare(1)
	await get_tree().create_timer(4.5).timeout
	_world.player.invuln = 0.0
	_world.player.take_damage(9999.0, _world.player.global_position + Vector2(100, 0))
	await get_tree().create_timer(2.8).timeout
	await _shot("40_game_over.png")


func _pause() -> void:
	_prepare(0)
	await get_tree().create_timer(4.5).timeout
	_world._pause()
	await get_tree().create_timer(0.4).timeout
	await _shot("41_pause.png")


func _victory() -> void:
	_prepare(4)
	await get_tree().create_timer(6.0).timeout
	_world.boss.take_damage(99999.0, _world.player.global_position)
	await get_tree().create_timer(3.0).timeout
	if _world.beacon:
		_world.player.global_position = _world.beacon.global_position + Vector2(40, 40)
		_world._activate_beacon()
	await get_tree().create_timer(2.6).timeout
	await _shot("50_victory.png")


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s" % [_out, name])
	print("SHOT ", name)
