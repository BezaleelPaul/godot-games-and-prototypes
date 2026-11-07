extends Node3D
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy_drone.tscn")
var player: ExosuitController
var status_label: Label
var objective_label: Label
var mission_complete := false
func _ready() -> void:
	_build_atmosphere()
	_build_facility()
	player = PLAYER_SCENE.instantiate()
	player.position = Vector3(0, 1.15, 8)
	add_child(player)
	_spawn_enemy(Vector3(0, 1.5, -9))
	_spawn_enemy(Vector3(-7, 1.5, -15))
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	status_label.text = "SUIT  %03d%%   O2  %03d%%   ENERGY  %03d%%\nMODE  %s   DRONE  %s" % [int(player.health), int(player.oxygen), int(player.energy), "JET / SWIM" if player.is_swimming else "MAG-BOOTS", "DEPLOYED" if player.drone_deployed else "STOWED"]
	if get_tree().get_nodes_in_group("hostile").is_empty():
		mission_complete = true
	if mission_complete:
		objective_label.text = "OBJECTIVE COMPLETE  //  SECTOR SECURED"
	else:
		objective_label.text = "PRIMARY: NEUTRALISE HOSTILE SECURITY DRONES\nSECONDARY: REACH THE RESEARCH TERMINAL"
func _build_atmosphere() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.035, 0.055)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.12, 0.42, 0.52)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.035, 0.22, 0.29)
	env.fog_density = 0.018
	world.environment = env
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -25, 0)
	key.light_color = Color(0.22, 0.68, 0.78)
	key.light_energy = 0.65
	add_child(key)
func _build_facility() -> void:
	_box(Vector3(0, -0.5, -5), Vector3(24, 1, 42), Color(0.035, 0.09, 0.12))
	_box(Vector3(0, 5.5, -5), Vector3(24, 1, 42), Color(0.025, 0.07, 0.1))
	_box(Vector3(-12.5, 2.5, -5), Vector3(1, 6, 42), Color(0.025, 0.11, 0.14))
	_box(Vector3(12.5, 2.5, -5), Vector3(1, 6, 42), Color(0.025, 0.11, 0.14))
	_box(Vector3(0, 2.5, -26), Vector3(24, 6, 1), Color(0.025, 0.11, 0.14))
	for x in [-9.0, 9.0]:
		for z in [-19.0, -7.0, 5.0]:
			_box(Vector3(x, 2.4, z), Vector3(0.65, 4.8, 0.65), Color(0.08, 0.19, 0.22))
	for z in [-21.0, -12.0, -3.0, 6.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 4.5, z)
		lamp.light_color = Color(0.1, 0.78, 0.92)
		lamp.light_energy = 1.4
		lamp.omni_range = 9.0
		add_child(lamp)
	_box(Vector3(0, 0.7, -23.7), Vector3(5, 1.4, 0.7), Color(0.04, 0.25, 0.3))
	_box(Vector3(0, 1.8, -23.25), Vector3(3.2, 0.08, 0.04), Color(0.1, 0.9, 1.0), false)
func _box(pos: Vector3, size: Vector3, tint: Color, solid := true) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = 0.55
	material.roughness = 0.42
	if tint.g > 0.7 and tint.b > 0.7:
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = 1.8
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = pos
	add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		body.position = pos
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		add_child(body)
func _spawn_enemy(pos: Vector3) -> void:
	var enemy: HunterDrone = ENEMY_SCENE.instantiate()
	enemy.position = pos
	enemy.target = player
	add_child(enemy)
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	status_label = Label.new()
	status_label.position = Vector2(28, 24)
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color(0.42, 0.92, 1.0))
	hud.add_child(status_label)
	objective_label = Label.new()
	objective_label.position = Vector2(28, 92)
	objective_label.add_theme_font_size_override("font_size", 15)
	objective_label.add_theme_color_override("font_color", Color(0.76, 0.91, 0.94))
	hud.add_child(objective_label)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-7, -14)
	crosshair.add_theme_font_size_override("font_size", 28)
	crosshair.add_theme_color_override("font_color", Color(0.55, 0.96, 1.0))
	hud.add_child(crosshair)
	var help := Label.new()
	help.text = "WASD MOVE   SPACE / CTRL UP-DOWN   SHIFT BOOST   LMB FIRE   F SWIM   G MAG-BOOTS   Q DRONE   ESC RELEASE MOUSE"
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help.position = Vector2(20, -38)
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Color(0.55, 0.72, 0.77))
	hud.add_child(help)
