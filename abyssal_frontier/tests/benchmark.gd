extends Node
## Performance benchmark. Uses wall-clock timing so it still reports on slow
## devices and software renderers.
##   godot --path . --display-driver x11 --position 100,100 \
##     res://tests/Benchmark.tscn -- --sector=2

var _frames := 0
var _samples: Array[int] = []
var _state := "warmup"
var _phase_start := 0
var _last_usec := 0
var _world: Node = null
var _stress := true


func _ready() -> void:
	GameState.use_test_profile()
	Engine.max_fps = 0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_position(Vector2i(100, 100))
		DisplayServer.window_move_to_foreground()
	var sector := 2
	var hide := ""
	var stress := true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sector="):
			sector = int(arg.substr(9))
		elif arg.begins_with("--hide="):
			hide = arg.substr(7)
		elif arg == "--nostress":
			stress = false
	_stress = stress
	if GameState.run.is_empty():
		GameState.start_new_run()
	GameState.run["sector"] = sector
	GameState.run["seed"] = 90210
	GameState.run["resources"] = {"ferrite": 60, "crystal": 40, "bio": 35}
	GameState.run["upgrades"] = {"hull": 1, "o2": 1, "battery": 1, "damage": 1, "engine": 1, "lamp": 0}
	GameState.save_run()
	_world = load("res://scenes/World.tscn").instantiate()
	add_child(_world)
	print("BENCHMARK sector=%d viewport=%s renderer=%s hide=%s" % [
		sector + 1, str(get_viewport().get_visible_rect().size),
		RenderingServer.get_video_adapter_name(), hide,
	])
	if hide.contains("cave") and _world.cave_layer:
		_world.cave_layer.visible = false
	if hide.contains("hud") and _world.hud:
		_world.hud.visible = false
		_world.hud.set_process(false)
		_disable_process_recursive(_world.hud)
	if hide.contains("minimap") and _world.hud and _world.hud.minimap:
		_world.hud.minimap.set_process(false)
	if hide.contains("snow"):
		for c in _world.get_children():
			if c is CanvasLayer and c.layer == 2:
				c.visible = false
				_disable_process_recursive(c)
	if hide.contains("enemies"):
		for e in _world.enemies:
			e.set_physics_process(false)
			e.set_process(false)
	if hide.contains("player"):
		_world.player.set_physics_process(false)
		_world.player.set_process(false)
	if hide.contains("audio"):
		AudioManager.stop_music(0.01)
		AudioManager.stop_ambience(0.01)
	if hide.contains("lights"):
		for c in _world.player.get_children():
			if c is PointLight2D:
				c.visible = false
		for c in _world.get_children():
			if c is PointLight2D:
				c.visible = false
	if _stress:
		for i in 10:
			_world.spawn_enemy(["angler", "jelly", "eel"][i % 3], _world.player.global_position + Vector2(180 + i * 45, -180 + i * 35))
		_world.sonar_pulse(_world.player.global_position)
		_world.player.hull = 99999.0
		_world.player.max_hull = 99999.0
		_world.player.o2 = 99999.0
		_world.player.max_o2 = 99999.0
	_phase_start = Time.get_ticks_msec()
	_last_usec = Time.get_ticks_usec()
	set_process(true)


func _disable_process_recursive(n: Node) -> void:
	n.set_process(false)
	n.set_physics_process(false)
	for c in n.get_children():
		_disable_process_recursive(c)


func _process(_delta: float) -> void:
	var now_ms := Time.get_ticks_msec()
	var now_us := Time.get_ticks_usec()
	var frame_us := now_us - _last_usec
	_last_usec = now_us
	if _state == "warmup":
		if now_ms - _phase_start >= 2000:
			_state = "measure"
			_phase_start = now_ms
			_frames = 0
			_samples.clear()
		return
	if frame_us > 0 and frame_us < 10_000_000:
		_samples.append(frame_us)
	_frames += 1
	if now_ms - _phase_start >= 10000:
		_finish()


func _finish() -> void:
	set_process(false)
	var total_us := 0
	var worst := 0
	for s in _samples:
		total_us += s
		worst = maxi(worst, s)
	var n := _samples.size()
	var avg_fps := 1_000_000.0 * n / maxf(1.0, float(total_us))
	_samples.sort()
	var p99 := _samples[int(max(0, n * 0.99 - 1))] if n > 10 else worst
	print("BENCHMARK RESULT  frames=%d  avg_fps=%.1f  worst=%.1fms  p99=%.1fms" % [
		n, avg_fps, worst / 1000.0, p99 / 1000.0
	])
	print("MONITOR process=%.2fms physics=%.2fms nodes=%d objects=%d prims=%d" % [
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
	])
	get_tree().quit()
