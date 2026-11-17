extends Node
## Persistent integration watcher: menu -> dive -> next sector.

var failures := 0


func _ready() -> void:
	GameState.use_test_profile()
	print("=== FLOW TEST ===")
	GameState.delete_run()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	await get_tree().create_timer(1.2).timeout
	check(get_tree().current_scene != null and get_tree().current_scene.name == "MainMenu", "main menu loads")
	check(Fader._rect != null and Fader._rect.size.x >= 640.0 and Fader._rect.size.y >= 360.0, "transition fader covers the viewport")
	var menu: Node = get_tree().current_scene
	menu._launch_new()
	await get_tree().create_timer(2.8).timeout
	check(get_tree().current_scene != null and get_tree().current_scene.name == "World", "new dive loads the world")
	check(GameState.run.get("active", false), "new run is active")
	check(GameState.sector_index() == 0, "new dive starts in sector 1")
	var world: Node = get_tree().current_scene
	world._sync_run_state()
	GameState.save_run()
	check(GameState.has_save(), "checkpoint save is written")
	world._on_dive_requested()
	await get_tree().create_timer(2.8).timeout
	check(get_tree().current_scene != null and get_tree().current_scene.name == "World", "sector transition reloads the world")
	check(GameState.sector_index() == 1, "dive advances to sector 2")
	try_quit()


func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS  ", label)
	else:
		failures += 1
		print("FAIL  ", label)


func try_quit() -> void:
	print("=== FLOW RESULT: %s ===" % ("OK" if failures == 0 else "%d FAILURES" % failures))
	get_tree().paused = false
	get_tree().quit(0 if failures == 0 else 1)
