extends Node3D
class Crosshair extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.55, 0.92, 0.95, 0.75)
		draw_circle(c, 1.8, col)
		for i in range(4):
			var a := TAU * float(i) / 4.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * 8.0, c + d * 14.0, col, 1.0)

## 3D vertical slice: one trench sector, third-person NEREID.
##
## Run directly:  godot --path abyssal_frontier res://scenes3d/Dive3D.tscn
##
## This scene is intentionally self-contained: it builds its trench, sub,
## camera and HUD in code and reuses the project's UI kit and data where it can.
## The 2D game on `main` is untouched.

const SECTOR := 0

var field: TrenchField3D
var sub: Sub3D
var camera: Camera3D

var yaw := 0.0
var pitch := -0.05

var _enemies: Array[Creature3D] = []
var _kills := 0
var _dead := false
var _contacts: Label
var _kills_label: Label
var _damage_layer: ColorRect
var _shard_taken := false
var _sector_clear := false
var _torpedoes: Array[Dictionary] = []
var _time := 0.0

var _hud_root: Control
var _bar_hull: StatBar
var _bar_o2: StatBar
var _bar_power: StatBar
var _objective: Label
var _progress: Label
var _depth_label: Label
var _banner: Label
var _hint: Label
var _crosshair: Control
var _shard: Node3D
var _gate: Node3D
var _gate_mat: StandardMaterial3D


func _ready() -> void:
	field = TrenchField3D.new()
	field.build_slice(90210)
	_build_environment()
	_build_shell()
	_build_lights()
	_build_sub()
	_build_camera()
	snow_setup()
	_build_props()
	_spawn_creatures()
	_build_hud()
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.003, 0.012, 0.020)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.10, 0.24, 0.28)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.020, 0.085, 0.105)
	env.fog_light_energy = 0.65
	env.fog_density = 0.012
	env.fog_aerial_perspective = 0.0
	we.environment = env
	add_child(we)


func _build_shell() -> void:
	var rock := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

varying vec3 v_col;
uniform vec3 fog_col = vec3(0.016, 0.052, 0.066);

void vertex() {
	v_col = COLOR.rgb;
}

void fragment() {
	// Two-sided lighting: derive a camera-facing normal per pixel so neither
	// winding order nor a mirrored face can leave a black patch.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	// Distance haze so the passage recedes instead of ending in black.
	float d = length(VERTEX);
	float fog = clamp((d - 14.0) / 46.0, 0.0, 0.88);
	ALBEDO = mix(v_col * 0.9, fog_col, fog);
	EMISSION = fog_col * fog * 0.75;
	ROUGHNESS = 0.97;
	METALLIC = 0.0;
}
"""
	rock.shader = sh
	var joint := StandardMaterial3D.new()
	joint.albedo_color = Color(0.105, 0.135, 0.138)
	joint.roughness = 0.98
	add_child(TrenchView3D.build(field, rock, joint))
	_scatter_detail()


func _scatter_detail() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.19, 0.19)
	mat.roughness = 1.0
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 9
	sphere.rings = 5
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = 0.30
	cone.height = 1.0
	cone.radial_segments = 7
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	for i in range(field.segment_count()):
		var a: Vector3 = field.a[i]
		var b: Vector3 = field.b[i]
		var dir := (b - a).normalized()
		var right := dir.cross(Vector3.UP)
		if right.length() < 0.01:
			right = dir.cross(Vector3.RIGHT)
		right = right.normalized()
		var up := right.cross(dir).normalized()

		for j in range(3):
			var t := rng.randf_range(0.12, 0.88)
			var c := a.lerp(b, t)
			var r := lerpf(field.ra[i], field.rb[i], t)
			var ang := rng.randf_range(0.0, TAU)
			var surf := right * cos(ang) * 1.22 + up * sin(ang) * 0.98
			var inst := MeshInstance3D.new()
			inst.mesh = sphere
			inst.material_override = mat
			var s := rng.randf_range(0.7, 2.1)
			inst.scale = Vector3(s * 1.35, s * 0.8, s)
			inst.position = c + surf * r * 0.94
			inst.rotation = Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), 0)
			add_child(inst)

		# Stalactites hang from the ceiling.
		for j in range(2):
			var t := rng.randf_range(0.1, 0.9)
			var c := a.lerp(b, t)
			var r := lerpf(field.ra[i], field.rb[i], t)
			var ang := PI * 0.5 + rng.randf_range(-0.45, 0.45)
			var surf := right * cos(ang) * 1.15 + up * sin(ang) * 0.96
			var h := rng.randf_range(1.2, 3.6)
			var st := MeshInstance3D.new()
			st.mesh = cone
			st.material_override = mat
			st.scale = Vector3(rng.randf_range(0.6, 1.2), h, rng.randf_range(0.6, 1.2))
			st.position = c + surf * r * 0.97 - Vector3(0, h * 0.5, 0)
			st.rotation = Vector3(PI, 0, 0)
			add_child(st)

		# Rubble gathers on the lower wall.
		for j in range(3):
			var t := rng.randf_range(0.1, 0.9)
			var c := a.lerp(b, t)
			var r := lerpf(field.ra[i], field.rb[i], t)
			var ang := -PI * 0.5 + rng.randf_range(-0.5, 0.5)
			var surf := right * cos(ang) * 1.2 + up * sin(ang) * 0.98
			var rb := MeshInstance3D.new()
			rb.mesh = sphere
			rb.material_override = mat
			var rs := rng.randf_range(0.35, 1.1)
			rb.scale = Vector3(rs * 1.4, rs * 0.55, rs)
			rb.position = c + surf * r * 0.93
			rb.rotation = Vector3(0, rng.randf_range(0, TAU), 0)
			add_child(rb)


func snow_setup() -> void:
	# Marine snow that follows the camera.
	var snow := CPUParticles3D.new()
	snow.amount = 180
	snow.lifetime = 7.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(16, 9, 16)
	snow.direction = Vector3(0, -1, 0)
	snow.spread = 180.0
	snow.initial_velocity_min = 0.02
	snow.initial_velocity_max = 0.18
	snow.gravity = Vector3(0, -0.015, 0)
	snow.scale_amount_min = 0.5
	snow.scale_amount_max = 1.6
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.055)
	var snow_mat := StandardMaterial3D.new()
	snow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	snow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow_mat.albedo_color = Color(0.62, 0.82, 0.88, 0.55)
	snow.mesh = quad
	snow.material_override = snow_mat
	camera.add_child(snow)


func _build_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, 32.0, 0.0)
	sun.light_color = Color(0.58, 0.84, 1.0)
	sun.light_energy = 0.45
	sun.shadow_enabled = false
	add_child(sun)

	for i in field.route.size():
		if i % 4 != 0:
			continue
		var lamp := OmniLight3D.new()
		lamp.position = field.route[i] + Vector3(0.0, 2.0, 0.0)
		lamp.omni_range = 34.0
		lamp.light_energy = 3.0
		lamp.light_color = Color(0.18, 0.48, 0.54)
		lamp.shadow_enabled = false
		add_child(lamp)


func _build_sub() -> void:
	sub = Sub3D.new()
	sub.field = field
	# Spawn inside the first corridor so the chase camera stays in the tunnel.
	var dir := (field.route[1] - field.route[0]).normalized()
	sub.position = field.start_pos + dir * 15.0
	add_child(sub)
	sub.fired.connect(_on_fired)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.08
	camera.far = 320.0
	camera.current = true
	add_child(camera)
	sub.camera = camera
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	camera.global_position = sub.global_position - (-basis.z) * 8.4 + basis * Vector3(2.8, 3.6, 0.0)
	camera.look_at(sub.global_position + (-basis.z) * 8.0, Vector3.UP)
	# A soft fill so nearby rock reads when the headlamp is pointed away.
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.30, 0.55, 0.62)
	fill.light_energy = 9.0
	fill.omni_range = 22.0
	fill.shadow_enabled = false
	camera.add_child(fill)


func _build_props() -> void:
	# --- resonance shard -------------------------------------------------
	_shard = Node3D.new()
	_shard.position = field.shard_pos
	add_child(_shard)

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.10, 0.55, 0.60)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.35, 0.95, 1.0)
	crystal_mat.emission_energy_multiplier = 2.2
	crystal_mat.roughness = 0.2
	for i in range(5):
		var prism := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(0.55, 2.4 - i * 0.25, 0.55)
		prism.mesh = mesh
		prism.material_override = crystal_mat
		prism.position = Vector3(cos(i * 1.9) * 0.6, 0.0, sin(i * 1.9) * 0.6)
		prism.rotation = Vector3(cos(i) * 0.25, i * 0.9, sin(i) * 0.25)
		_shard.add_child(prism)

	var shard_light := OmniLight3D.new()
	shard_light.light_color = Color(0.35, 0.95, 1.0)
	shard_light.light_energy = 32.0
	shard_light.omni_range = 18.0
	shard_light.shadow_enabled = false
	_shard.add_child(shard_light)

	var shard_area := Area3D.new()
	shard_area.collision_layer = 0
	shard_area.collision_mask = 2
	var shard_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 3.2
	shard_shape.shape = sphere
	shard_area.add_child(shard_shape)
	_shard.add_child(shard_area)
	shard_area.body_entered.connect(_on_shard_body)

	# --- sector gate -----------------------------------------------------
	_gate = Node3D.new()
	_gate.position = field.exit_pos
	add_child(_gate)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.4
	torus.outer_radius = 4.0
	ring.mesh = torus
	_gate_mat = StandardMaterial3D.new()
	_gate_mat.albedo_color = Color(0.20, 0.05, 0.05)
	_gate_mat.emission_enabled = true
	_gate_mat.emission = Color(1.0, 0.22, 0.18)
	_gate_mat.emission_energy_multiplier = 1.8
	ring.material_override = _gate_mat
	var q := field.query(field.exit_pos)
	ring.look_at(field.exit_pos + q.dir, Vector3.UP)
	ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_gate.add_child(ring)

	var gate_light := OmniLight3D.new()
	gate_light.light_color = Color(1.0, 0.25, 0.2)
	gate_light.light_energy = 30.0
	gate_light.omni_range = 20.0
	gate_light.shadow_enabled = false
	_gate.add_child(gate_light)

	var gate_area := Area3D.new()
	gate_area.collision_layer = 0
	gate_area.collision_mask = 2
	var gate_shape := CollisionShape3D.new()
	var gate_sphere := SphereShape3D.new()
	gate_sphere.radius = 4.6
	gate_shape.shape = gate_sphere
	gate_area.add_child(gate_shape)
	_gate.add_child(gate_area)


func _spawn_creatures() -> void:
	for i in range(field.enemy_pos.size()):
		var c := Creature3D.new()
		add_child(c)
		c.setup(field, sub, field.enemy_pos[i])
		c.died.connect(_on_enemy_died)
		_enemies.append(c)


func _on_enemy_died(pos: Vector3) -> void:
	_kills += 1
	if _kills_label:
		_kills_label.text = "KILLS  %d" % _kills
	_burst(pos)


func _burst(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 26
	p.lifetime = 1.1
	p.explosiveness = 1.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -2.5, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, 0.18)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 1.0, 0.95, 0.9)
	p.mesh = quad
	p.material_override = mat
	p.global_position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.2).timeout.connect(p.queue_free)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	_hud_root = Control.new()
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud_root)
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_damage_layer = ColorRect.new()
	_damage_layer.color = Color(1.0, 0.12, 0.10, 0.0)
	_damage_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_damage_layer)
	_damage_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Systems, top-left.
	var sys := VBoxContainer.new()
	sys.position = Vector2(28, 24)
	sys.custom_minimum_size = Vector2(300, 0)
	sys.add_theme_constant_override("separation", 6)
	_hud_root.add_child(sys)
	sys.add_child(UI.micro("NEREID  //  DIVE SYSTEMS", Color(0.55, 0.82, 0.84), 10))
	_bar_hull = StatBar.new()
	_bar_hull.title = "HULL INTEGRITY"
	_bar_hull.bar_color = UI.CYAN
	sys.add_child(_bar_hull)
	_bar_o2 = StatBar.new()
	_bar_o2.title = "OXYGEN"
	_bar_o2.bar_color = UI.GREEN
	sys.add_child(_bar_o2)
	_bar_power = StatBar.new()
	_bar_power.title = "REACTOR POWER"
	_bar_power.bar_color = UI.AMBER
	sys.add_child(_bar_power)

	# Objective, top-centre.
	var obj := VBoxContainer.new()
	_hud_root.add_child(obj)
	obj.set_anchors_preset(Control.PRESET_CENTER_TOP)
	obj.offset_left = -230
	obj.offset_right = 230
	obj.offset_top = 26
	obj.add_theme_constant_override("separation", 4)
	obj.add_child(UI.micro("PRIMARY OBJECTIVE", UI.AMBER, 10))
	_objective = UI.label("RECOVER THE RESONANCE SHARD", 17, UI.WHITE, UI.BODY_BOLD)
	obj.add_child(_objective)
	_progress = UI.micro("SHARDS  0 / 1", UI.CYAN, 10)
	obj.add_child(_progress)
	_contacts = UI.micro("", Color(0.9, 0.42, 0.36), 10)
	obj.add_child(_contacts)

	# Depth, top-right.
	var depth_box := VBoxContainer.new()
	_hud_root.add_child(depth_box)
	depth_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	depth_box.offset_left = -260
	depth_box.offset_right = -28
	depth_box.offset_top = 26
	depth_box.add_theme_constant_override("separation", 0)
	depth_box.add_child(UI.micro("DEPTH", Color(0.55, 0.8, 0.82), 10))
	_depth_label = UI.title("0 M", 30, UI.WHITE)
	depth_box.add_child(_depth_label)
	depth_box.add_child(UI.micro("SECTOR 01  //  THE SUNLIT SHELF", UI.AMBER, 10))
	_kills_label = UI.micro("KILLS  0", Color(0.52, 0.72, 0.75), 10)
	depth_box.add_child(_kills_label)

	# Crosshair.
	_crosshair = Crosshair.new()
	_hud_root.add_child(_crosshair)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Banner + hint.
	_banner = UI.title("", 26, UI.CYAN)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_banner)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -320
	_banner.offset_right = 320
	_banner.offset_top = 118
	_banner.visible = false

	_hint = UI.micro("WASD MOVE  ·  MOUSE AIM  ·  LMB FIRE  ·  SHIFT BOOST  ·  F LIGHTS  ·  ESC RELEASE",
		Color(0.45, 0.62, 0.66), 10)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_hint)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_left = -380
	_hint.offset_right = 380
	_hint.offset_top = -46
	_hint.offset_bottom = -28


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0024
		pitch = clampf(pitch - event.relative.y * 0.0019, -0.95, 0.65)
	elif event is InputEventMouseButton and event.pressed:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_time += delta
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var fwd := -basis.z
	var desired := sub.global_position - fwd * 8.4 + basis * Vector3(2.8, 3.6, 0.0)
	var q := field.query(desired)
	if q.clearance < 1.2:
		desired = q.nearest + q.normal * maxf(0.4, q.radius - 1.2)
	camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-9.0 * delta))
	camera.look_at(sub.global_position + fwd * 9.0 + Vector3.UP * 0.6, Vector3.UP)

	if _shard:
		_shard.rotate_y(delta * 0.55)
	_update_torpedoes(delta)
	_update_combat(delta)
	_update_hud()
	_check_gate()


func _update_combat(delta: float) -> void:
	var contacts := 0
	for e in _enemies:
		if is_instance_valid(e) and not e.dead:
			if e.global_position.distance_to(sub.global_position) < 42.0:
				contacts += 1
	if _contacts:
		_contacts.text = "CONTACTS  %d" % contacts if contacts > 0 else ""
	if _damage_layer:
		_damage_layer.color.a = clampf(sub.damage_flash * 0.45, 0.0, 0.45)
	if sub.damage_flash > 0.01:
		var shake := sub.damage_flash * 0.35
		camera.global_position += Vector3(randf_range(-shake, shake),
			randf_range(-shake, shake), randf_range(-shake, shake))
	if not sub.alive and not _dead:
		_dead = true
		sub.controls = false
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_banner.text = "HULL BREACH  //  R TO RETRY"
		_banner.visible = true
		_banner.modulate.a = 1.0


func _update_hud() -> void:
	_bar_hull.set_values(sub.hull, sub.max_hull)
	_bar_o2.set_values(sub.o2, sub.max_o2)
	_bar_power.set_values(sub.battery, sub.max_battery)
	_depth_label.text = "%d M" % int(maxf(0.0, sub.depth))


func _update_torpedoes(delta: float) -> void:
	for i in range(_torpedoes.size() - 1, -1, -1):
		var t: Dictionary = _torpedoes[i]
		var node: Node3D = t["node"]
		var v: Vector3 = t["vel"]
		node.global_position += v * delta
		t["life"] = float(t["life"]) - delta
		var dead := float(t["life"]) <= 0.0
		if not dead:
			var q := field.query(node.global_position)
			dead = q.clearance < 0.8
		if not dead:
			for e in _enemies:
				if is_instance_valid(e) and not e.dead and node.global_position.distance_to(e.global_position) < 2.8:
					e.take_hit(1.0)
					dead = true
					break
		if dead:
			node.queue_free()
			_torpedoes.remove_at(i)


func _on_fired(from: Vector3, dir: Vector3) -> void:
	var torpedo := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.14
	mesh.height = 1.1
	torpedo.mesh = mesh
	torpedo.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.95, 1.0)
	mat.emission_energy_multiplier = 3.0
	torpedo.material_override = mat
	add_child(torpedo)
	torpedo.global_position = from
	# Point the capsule along the travel direction.
	var basis := Basis.looking_at(dir, Vector3.UP)
	torpedo.global_basis = basis * Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0))
	_torpedoes.append({"node": torpedo, "vel": dir * 46.0, "life": 2.6})


func _on_shard_body(body: Node) -> void:
	if _shard_taken or body != sub:
		return
	_shard_taken = true
	if _shard:
		_shard.visible = false
	_progress.text = "SHARDS  1 / 1"
	_objective.text = "REACH THE DIVE GATE"
	if _gate_mat:
		_gate_mat.albedo_color = Color(0.04, 0.20, 0.16)
		_gate_mat.emission = Color(0.35, 1.0, 0.75)
	_show_banner("SHARD RECOVERED  //  GATE OPEN")


func _check_gate() -> void:
	if not _shard_taken or _sector_clear:
		return
	if sub.global_position.distance_to(field.exit_pos) < 4.6:
		_sector_clear = true
		_objective.text = "SECTOR CLEAR"
		_show_banner("SECTOR CLEAR  //  R TO DIVE AGAIN")


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true
	_banner.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.4)
	tw.tween_interval(3.2)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): _banner.visible = false)
