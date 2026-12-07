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

## 3D campaign slice: nine sectors, third-person NEREID.
##
## Run directly:  godot --path abyssal_frontier res://scenes3d/Dive3D.tscn
##
## Sector shape and mood come from GameData.SECTORS; each gate rebuilds the
## trench at the next depth. The 2D game on `main` is untouched.

const TEX_ROCK := preload("res://assets/textures3d/rock_albedo.png")
const TEX_ROCK_NORMAL := preload("res://assets/textures3d/rock_normal.png")
const TEX_ROCK_AO := preload("res://assets/textures3d/rock_ao.png")
const TEX_ROCK_ROUGH := preload("res://assets/textures3d/rock_rough.png")
const TEX_SEDIMENT := preload("res://assets/textures3d/sediment_albedo.png")
const SHADER_ROCK := preload("res://shaders/rock_triplanar.gdshader")
const SHADER_POST := preload("res://shaders/post_grade.gdshader")
const TEX_CRACK := preload("res://assets/textures3d/crack_overlay.png")

const SECTOR_COUNT := 9
const SECTOR_MOOD := [0.10, 0.18, 0.30, 0.12, 0.40, 0.14, 0.08, 0.26, 0.45]

const SECTOR_PROPS := [
	{"kelp": 3, "coral": 1, "vent": 0, "crystal": 0, "salt": 0, "ember": 0, "jelly": 0, "current": 0.0},
	{"kelp": 7, "coral": 1, "vent": 0, "crystal": 0, "salt": 0, "ember": 0, "jelly": 1, "current": 0.4},
	{"kelp": 2, "coral": 6, "vent": 0, "crystal": 0, "salt": 0, "ember": 0, "jelly": 3, "current": 0.3},
	{"kelp": 0, "coral": 0, "vent": 0, "crystal": 0, "salt": 0, "ember": 0, "jelly": 0, "current": 0.0},
	{"kelp": 0, "coral": 0, "vent": 5, "crystal": 0, "salt": 0, "ember": 2, "jelly": 0, "current": 0.5},
	{"kelp": 1, "coral": 0, "vent": 0, "crystal": 0, "salt": 6, "ember": 0, "jelly": 0, "current": 2.2},
	{"kelp": 0, "coral": 0, "vent": 0, "crystal": 0, "salt": 0, "ember": 0, "jelly": 0, "current": 0.0},
	{"kelp": 0, "coral": 0, "vent": 0, "crystal": 7, "salt": 0, "ember": 0, "jelly": 1, "current": 0.2},
	{"kelp": 0, "coral": 0, "vent": 3, "crystal": 0, "salt": 0, "ember": 6, "jelly": 0, "current": 0.6},
]
const RUN_SEED := 90210

var field: TrenchField3D
var sub: Sub3D
var camera: Camera3D
var sector_root: Node3D
var sector_index := 0

var yaw := 0.0
var pitch := -0.05

var _env: Environment
var _rock_mat: ShaderMaterial
var _post_mat: ShaderMaterial
var _systems: Label
var _crack: TextureRect
var _enemies: Array[Creature3D] = []
var _kills := 0
var _dead := false
var _shard_taken := false
var _sector_clear := false
var _torpedoes: Array[Dictionary] = []
var _hazards: Array[Dictionary] = []
var _jellies: Array[Dictionary] = []
var _hazard_cd := 0.0
var _resonance := 0.0
var _surge := 0
var _surge_next := 100.0
var _recorded := false
var _paused := false
var _pause_layer: CanvasLayer
var _surge_label: Label
var _time := 0.0

var _hud_root: Control
var _bar_hull: StatBar
var _bar_o2: StatBar
var _bar_power: StatBar
var _objective: Label
var _progress: Label
var _depth_label: Label
var _sector_label: Label
var _kills_label: Label
var _contacts: Label
var _banner: Label
var _hint: Label
var _crosshair: Control
var _damage_layer: ColorRect
var _shard: Node3D
var _gate: Node3D
var _gate_mat: StandardMaterial3D


func _ready() -> void:
	_build_environment()
	_build_post()
	_build_damage_overlay()
	_build_sub()
	_build_camera()
	snow_setup()
	_build_hud()
	_build_pause()
	GameState.meta["3d_runs"] = int(GameState.meta.get("3d_runs", 0)) + 1
	GameState.save_meta()
	_load_sector(0)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.003, 0.012, 0.020)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.10, 0.24, 0.28)
	_env.ambient_light_energy = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = _env
	add_child(we)


# ---------------------------------------------------------------- sector

func _load_sector(index: int) -> void:
	sector_index = clampi(index, 0, SECTOR_COUNT - 1)
	_shard_taken = false
	_sector_clear = false
	_dead = false
	_enemies.clear()
	_hazards.clear()
	_jellies.clear()
	for t in _torpedoes:
		if is_instance_valid(t["node"]):
			t["node"].free()
	_torpedoes.clear()
	if sector_root != null:
		remove_child(sector_root)
		sector_root.free()
	sector_root = Node3D.new()
	sector_root.name = "Sector%02d" % (sector_index + 1)
	add_child(sector_root)

	field = TrenchField3D.new()
	# Authored map first; generation is the fallback so a sector without a map
	# (or with a broken one) still plays.
	var authored := MapLibrary.load_sector(sector_index)
	if authored.is_empty() or not field.load_map(authored):
		field.build_sector(sector_index, RUN_SEED + sector_index * 977)

	var dir := (field.route[1] - field.route[0]).normalized()
	sub.field = field
	sub.global_position = field.start_pos + dir * 14.0
	sub.vel = Vector3.ZERO
	sub.alive = true
	sub.controls = true
	sub.hull = sub.max_hull
	sub.o2 = sub.max_o2
	sub.battery = sub.max_battery
	sub.snap_depth()
	var cfg: Dictionary = SECTOR_PROPS[sector_index]
	var flow := (field.route[1] - field.route[0]).normalized().cross(Vector3.UP).normalized()
	sub.current = flow * float(cfg["current"])

	_build_shell()
	_build_sector_lights()
	_scatter_detail()
	_build_props()
	_scatter_props()
	CaveAssembler.decorate(sector_root, field, sector_index, _rock_mat,
		int(cfg["kelp"]), int(cfg["coral"]))
	_spawn_creatures()
	_apply_sector_mood()
	_update_sector_hud()
	_snap_camera()
	_show_banner("SECTOR %02d  //  %s" % [sector_index + 1,
		String(_sector_info()["name"]).to_upper()])


func _sector_info() -> Dictionary:
	if GameState.SECTORS.is_empty():
		return {"code": "SECTOR 01", "name": "THE SUNLIT SHELF",
			"depth_start": 0.0, "depth_end": 350.0, "accent": UI.CYAN}
	return GameState.SECTORS[clampi(sector_index, 0, GameState.SECTORS.size() - 1)]


func _apply_sector_mood() -> void:
	var accent: Color = _sector_info().get("accent", UI.CYAN)
	var deep := Color(0.016, 0.052, 0.066)
	var mood: float = SECTOR_MOOD[clampi(sector_index, 0, SECTOR_MOOD.size() - 1)]
	var fog := deep.lerp(accent, 0.10 + mood)
	if _env:
		_env.fog_light_color = fog
		_env.background_color = fog.darkened(0.72)
		_env.ambient_light_color = Color(0.10, 0.24, 0.28).lerp(accent, mood * 0.8)
		# Deep sectors are dark by design, but never so dark the room is unreadable.
		_env.ambient_light_energy = 0.80 + mood * 0.85
	if _rock_mat:
		_rock_mat.set_shader_parameter("fog_col", fog)
		_rock_mat.set_shader_parameter("fog_end", 54.0 + (1.0 - mood) * 22.0)
	if _post_mat:
		_post_mat.set_shader_parameter("tint", Color(1, 1, 1).lerp(accent, 0.08))
		_post_mat.set_shader_parameter("contrast", 1.06 + mood * 0.10)


func _build_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color.WHITE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = SHADER_POST
	rect.material = _post_mat


func _build_damage_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_crack = TextureRect.new()
	_crack.texture = TEX_CRACK
	_crack.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crack.stretch_mode = TextureRect.STRETCH_SCALE
	_crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crack.modulate = Color(1, 1, 1, 0.0)
	layer.add_child(_crack)
	_crack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_shell() -> void:
	var rock := ShaderMaterial.new()
	rock.shader = SHADER_ROCK
	rock.set_shader_parameter("albedo_tex", TEX_ROCK)
	rock.set_shader_parameter("normal_tex", TEX_ROCK_NORMAL)
	rock.set_shader_parameter("ao_tex", TEX_ROCK_AO)
	rock.set_shader_parameter("rough_tex", TEX_ROCK_ROUGH)
	rock.set_shader_parameter("sand_tex", TEX_SEDIMENT)
	rock.set_shader_parameter("texture_gain", 2.7)
	rock.set_shader_parameter("macro_scale", 0.085)
	rock.set_shader_parameter("micro_scale", 0.52)
	_rock_mat = rock

	var joint := StandardMaterial3D.new()
	joint.albedo_color = Color(0.10, 0.12, 0.125)
	joint.roughness = 0.98
	sector_root.add_child(TrenchView3D.build(field, rock, joint))


func _build_sector_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58.0, 32.0, 0.0)
	sun.light_color = Color(0.58, 0.84, 1.0)
	sun.light_energy = 0.45
	sun.shadow_enabled = false
	sector_root.add_child(sun)

	for i in range(field.route.size()):
		if i % 4 != 0:
			continue
		var lamp := OmniLight3D.new()
		lamp.position = field.route[i] + Vector3(0.0, 2.0, 0.0)
		lamp.omni_range = 34.0
		lamp.light_energy = 6.0
		lamp.light_color = Color(0.18, 0.48, 0.54)
		lamp.shadow_enabled = false
		sector_root.add_child(lamp)

	# One lamp at the gate node so the hall and its ring always read, even in
	# the darkest sectors.
	var hall := OmniLight3D.new()
	hall.position = field.exit_pos + Vector3(0.0, 2.0, 0.0)
	hall.omni_range = 30.0
	hall.light_energy = 14.0
	hall.light_color = Color(0.24, 0.46, 0.54)
	hall.shadow_enabled = false
	sector_root.add_child(hall)


func _scatter_detail() -> void:
	var mat: Material = _rock_mat
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.albedo_texture = TEX_ROCK
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(0.09, 0.09, 0.09)
		mat.uv1_world_triplanar = true
		mat.roughness = 0.96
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
	rng.seed = 4242 + sector_index * 13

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
			var sc := rng.randf_range(0.7, 2.1)
			inst.scale = Vector3(sc * 1.35, sc * 0.8, sc)
			inst.position = c + surf * r * 0.94
			inst.rotation = Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), 0)
			sector_root.add_child(inst)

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
			sector_root.add_child(st)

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
			sector_root.add_child(rb)


func _build_props() -> void:
	_shard = Node3D.new()
	var shard_node := field.nearest_node(field.shard_pos)
	var shard_dir := Vector3.FORWARD
	for i in range(field.segment_count()):
		if field.seg_b[i] == shard_node:
			shard_dir = (field.b[i] - field.a[i]).normalized()
			break
		if field.seg_a[i] == shard_node:
			shard_dir = (field.a[i] - field.b[i]).normalized()
			break
	_shard.position = field.node_pos[shard_node] + shard_dir * 6.5
	sector_root.add_child(_shard)

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.05, 0.28, 0.33)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.18, 0.78, 0.92)
	crystal_mat.emission_energy_multiplier = 0.9
	crystal_mat.roughness = 0.34
	crystal_mat.metallic = 0.25

	# A real cluster: nine prisms of different heights and widths, tilted out
	# from a common core, so it reads as a formation and not a flat decal.
	var spec := [
		[0.0, 0.0, 5.2, 0.55, 0.0, 0.0],
		[-2.4, 0.55, 4.1, 0.44, 16.0, 0.0],
		[2.3, -0.45, 3.7, 0.40, -18.0, 0.3],
		[0.8, 2.6, 3.0, 0.34, 24.0, -0.2],
		[-2.9, -1.5, 2.6, 0.30, -12.0, 0.2],
		[3.2, 1.2, 2.1, 0.26, 12.0, -0.3],
		[-0.4, -2.9, 2.3, 0.26, -8.0, 0.4],
		[2.4, 3.1, 1.5, 0.19, 18.0, 0.1],
		[-3.3, 2.2, 1.3, 0.17, -20.0, -0.4],
	]
	for i in range(spec.size()):
		var q: Array = spec[i]
		var h: float = q[2]
		var prism := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(float(q[3]) * 3.2, h, float(q[3]) * 3.2)
		prism.mesh = mesh
		prism.material_override = crystal_mat
		prism.position = Vector3(float(q[0]), float(q[1]) + h * 0.5 - 0.6,
			float(q[4]) * 0.0)
		prism.rotation = Vector3(deg_to_rad(float(q[4])), float(i) * 1.27,
			deg_to_rad(float(q[5]) * 40.0))
		_shard.add_child(prism)

	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.42
	core_mesh.height = 0.84
	core_mesh.radial_segments = 16
	core_mesh.rings = 8
	core.mesh = core_mesh
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.55, 0.95, 1.0)
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(0.75, 1.0, 1.0)
	core.material_override = core_mat
	core.position = Vector3(0, 0.4, 0)
	_shard.add_child(core)

	var shard_light := OmniLight3D.new()
	shard_light.light_color = Color(0.35, 0.95, 1.0)
	shard_light.light_energy = 30.0
	shard_light.omni_range = 26.0
	shard_light.shadow_enabled = false
	shard_light.position = Vector3(0, 1.2, 0)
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

	_gate = Node3D.new()
	_gate.position = field.exit_pos
	sector_root.add_child(_gate)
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
	_gate.add_child(ring)
	var q := field.query(field.exit_pos)
	ring.look_at(field.exit_pos + q.dir, Vector3.UP)
	ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var gate_light := OmniLight3D.new()
	gate_light.light_color = Color(1.0, 0.25, 0.2)
	gate_light.light_energy = 16.0
	gate_light.omni_range = 20.0
	gate_light.shadow_enabled = false
	_gate.add_child(gate_light)


func _mat(albedo: Color, rough: float, emission := Color(0, 0, 0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 1.7
	return m


func _spot(rng: RandomNumberGenerator) -> Dictionary:
	var i := rng.randi_range(0, field.segment_count() - 1)
	var t := rng.randf_range(0.15, 0.85)
	var c: Vector3 = field.a[i].lerp(field.b[i], t)
	var dir := (field.b[i] - field.a[i]).normalized()
	var right := dir.cross(Vector3.UP)
	if right.length() < 0.01:
		right = dir.cross(Vector3.RIGHT)
	right = right.normalized()
	var up := right.cross(dir).normalized()
	var r := lerpf(field.ra[i], field.rb[i], t)
	var ang := rng.randf_range(0.0, TAU)
	var p := c + (right * cos(ang) * 1.2 + up * sin(ang) * 1.0) * r * 0.92
	return {"p": p, "right": right, "up": up, "r": r, "dir": dir}


func _scatter_props() -> void:
	var cfg: Dictionary = SECTOR_PROPS[sector_index]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1200 + sector_index * 31
	var kelp_mat := _mat(Color(0.07, 0.26, 0.15), 0.72, Color(0.02, 0.10, 0.05))
	var coral_mat := _mat(Color(0.50, 0.24, 0.36), 0.62, Color(0.18, 0.05, 0.10))
	var vent_mat := _mat(Color(0.11, 0.10, 0.095), 0.92)
	var salt_mat := _mat(Color(0.50, 0.48, 0.43), 0.9)
	var crystal_mat := _mat(Color(0.15, 0.55, 0.60), 0.25, Color(0.30, 0.92, 1.0))
	var ember_mat := _mat(Color(0.35, 0.10, 0.06), 0.6, Color(1.0, 0.30, 0.10))
	var jelly_mat := _mat(Color(0.35, 0.55, 0.85, 0.55), 0.35, Color(0.25, 0.45, 1.0))

	for i in range(int(cfg["vent"])):
		_vent(_spot(rng), rng, vent_mat)
	for i in range(int(cfg["crystal"])):
		_crystal(_spot(rng), rng, crystal_mat)
	for i in range(int(cfg["salt"])):
		_salt(_spot(rng), rng, salt_mat)
	for i in range(int(cfg["ember"])):
		_ember(_spot(rng), rng, ember_mat)
	for i in range(int(cfg["jelly"])):
		_jelly(_spot(rng), rng, jelly_mat)


func _kelp(spot: Dictionary, rng: RandomNumberGenerator, mat: Material) -> void:
	var base: Vector3 = spot["p"]
	for i in range(rng.randi_range(3, 5)):
		var h := rng.randf_range(3.0, 7.5)
		var quad := QuadMesh.new()
		quad.size = Vector2(rng.randf_range(0.25, 0.55), h)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.position = base + Vector3(rng.randf_range(-1.0, 1.0), h * 0.5 - 0.4,
			rng.randf_range(-1.0, 1.0))
		mi.rotation = Vector3(rng.randf_range(-0.12, 0.12),
			rng.randf_range(0, TAU), rng.randf_range(-0.12, 0.12))
		sector_root.add_child(mi)


func _coral(spot: Dictionary, rng: RandomNumberGenerator, mat: Material) -> void:
	var base: Vector3 = spot["p"]
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.05
	trunk.bottom_radius = 0.17
	trunk.height = 1.0
	trunk.radial_segments = 6
	for i in range(rng.randi_range(4, 7)):
		var h := rng.randf_range(0.8, 2.2)
		var mi := MeshInstance3D.new()
		mi.mesh = trunk
		mi.material_override = mat
		mi.scale = Vector3(1.0, h, 1.0)
		mi.position = base + Vector3(rng.randf_range(-0.5, 0.5), h * 0.5 - 0.3,
			rng.randf_range(-0.5, 0.5))
		mi.rotation = Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0, TAU),
			rng.randf_range(-0.45, 0.45))
		sector_root.add_child(mi)


func _vent(spot: Dictionary, rng: RandomNumberGenerator, mat: Material) -> void:
	var base: Vector3 = spot["p"]
	var h := rng.randf_range(3.0, 6.0)
	var chimney := CylinderMesh.new()
	chimney.top_radius = 0.35
	chimney.bottom_radius = 1.15
	chimney.height = h
	chimney.radial_segments = 10
	var mi := MeshInstance3D.new()
	mi.mesh = chimney
	mi.material_override = mat
	mi.position = base + Vector3(0, h * 0.5 - 0.5, 0)
	sector_root.add_child(mi)

	var mouth := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.30
	disc.bottom_radius = 0.30
	disc.height = 0.10
	mouth.mesh = disc
	var glow := _mat(Color(0.9, 0.35, 0.12), 0.3, Color(1.0, 0.38, 0.10))
	mouth.material_override = glow
	mouth.position = base + Vector3(0, h - 0.48, 0)
	sector_root.add_child(mouth)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.40, 0.16)
	light.light_energy = 26.0
	light.omni_range = 14.0
	light.shadow_enabled = false
	light.position = mouth.position
	sector_root.add_child(light)
	_hazards.append({"node": mi, "radius": 5.0, "dps": 8.0, "kind": "vent"})


func _crystal(spot: Dictionary, rng: RandomNumberGenerator, mat: Material) -> void:
	var base: Vector3 = spot["p"]
	for i in range(rng.randi_range(4, 7)):
		var prism := MeshInstance3D.new()
		var mesh := PrismMesh.new()
		mesh.size = Vector3(rng.randf_range(0.25, 0.5), rng.randf_range(1.0, 3.0),
			rng.randf_range(0.25, 0.5))
		prism.mesh = mesh
		prism.material_override = mat
		prism.position = base + Vector3(rng.randf_range(-0.9, 0.9), 0.6,
			rng.randf_range(-0.9, 0.9))
		prism.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, TAU),
			rng.randf_range(-0.5, 0.5))
		sector_root.add_child(prism)
	var light := OmniLight3D.new()
	light.light_color = Color(0.35, 0.92, 1.0)
	light.light_energy = 18.0
	light.omni_range = 12.0
	light.shadow_enabled = false
	light.position = base + Vector3(0, 1.2, 0)
	sector_root.add_child(light)


func _salt(spot: Dictionary, rng: RandomNumberGenerator, mat: Material) -> void:
	var base: Vector3 = spot["p"]
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	for i in range(rng.randi_range(2, 4)):
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.material_override = mat
		var s := rng.randf_range(0.6, 1.8)
		mi.scale = Vector3(s * 1.5, s * 0.35, s * 1.2)
		mi.position = base + Vector3(rng.randf_range(-1.2, 1.2), 0.2,
			rng.randf_range(-1.2, 1.2))
		sector_root.add_child(mi)


func _ember(spot: Dictionary, rng: RandomNumberGenerator, mat: Material) -> void:
	var base: Vector3 = spot["p"]
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(rng.randf_range(2.0, 4.0), 0.08, rng.randf_range(0.25, 0.5))
	mi.mesh = box
	mi.material_override = mat
	var dir: Vector3 = spot["dir"]
	mi.position = base + Vector3(0, 0.12, 0)
	sector_root.add_child(mi)
	mi.look_at(base + dir, Vector3.UP)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.30, 0.12)
	light.light_energy = 14.0
	light.omni_range = 10.0
	light.shadow_enabled = false
	light.position = mi.position + Vector3(0, 0.6, 0)
	sector_root.add_child(light)


func _jelly(spot: Dictionary, rng: RandomNumberGenerator, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.1
	sphere.height = 2.2
	sphere.radial_segments = 12
	sphere.rings = 6
	mi.mesh = sphere
	mi.material_override = mat
	var p: Vector3 = spot["p"] + Vector3(0, rng.randf_range(1.5, 3.5), 0)
	mi.position = p
	mi.scale = Vector3(1.2, 0.75, 1.2)
	sector_root.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color(0.30, 0.48, 1.0)
	light.light_energy = 8.0
	light.omni_range = 9.0
	light.shadow_enabled = false
	mi.add_child(light)
	_jellies.append({"node": mi, "base": p, "phase": rng.randf_range(0.0, TAU)})
	_hazards.append({"node": mi, "radius": 2.9, "dps": 5.0, "kind": "jelly"})


func _add_resonance(amount: float) -> void:
	_resonance += amount
	while _resonance >= _surge_next:
		_resonance -= _surge_next
		_surge += 1
		_surge_next = round(_surge_next * 1.55)
	if _surge_label:
		_surge_label.text = "SURGE %02d  //  %d%%" % [_surge,
			int(_resonance / _surge_next * 100.0)]


func _record_run() -> void:
	if _recorded:
		return
	_recorded = true
	GameState.meta["3d_best_depth"] = maxf(
		float(GameState.meta.get("3d_best_depth", 0.0)), sub.depth)
	GameState.meta["3d_kills"] = int(GameState.meta.get("3d_kills", 0)) + _kills
	GameState.meta["3d_sectors"] = int(GameState.meta.get("3d_sectors", 0)) + sector_index
	GameState.save_meta()


func _spawn_creatures() -> void:
	for i in range(field.enemy_pos.size()):
		var c := Creature3D.new()
		sector_root.add_child(c)
		c.setup(field, sub, field.enemy_pos[i])
		c.died.connect(_on_enemy_died)
		_enemies.append(c)


func _part_name(id: String) -> String:
	match id:
		"viewport":
			return "VIEWPORT"
		"lights":
			return "FLOODLIGHTS"
		"thruster_port":
			return "THRUSTER P"
		"thruster_stbd":
			return "THRUSTER S"
		"tank_port":
			return "TANK P"
		"tank_stbd":
			return "TANK S"
		"reactor":
			return "REACTOR"
		"arm":
			return "MANIPULATOR"
	return id.to_upper()


func _on_part_damaged(part: String, at: Vector3) -> void:
	_burst(at)
	AudioManager.play_sfx("hull_scrape", -10.0, randf_range(0.85, 1.05))


func _on_enemy_died(pos: Vector3) -> void:
	_kills += 1
	_add_resonance(35.0)
	if _kills_label:
		_kills_label.text = "KILLS  %d" % _kills
	_burst(pos)
	AudioManager.play_sfx("explosion", -9.0)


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
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(2.2).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- actors

func _build_sub() -> void:
	sub = Sub3D.new()
	sub.position = Vector3.ZERO
	add_child(sub)
	sub.fired.connect(_on_fired)
	sub.part_damaged.connect(_on_part_damaged)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.08
	camera.far = 320.0
	camera.current = true
	add_child(camera)
	sub.camera = camera
	_snap_camera()

	var fill := OmniLight3D.new()
	fill.light_color = Color(0.30, 0.55, 0.62)
	fill.light_energy = 3.2
	fill.omni_range = 18.0
	fill.shadow_enabled = false
	camera.add_child(fill)


func _snap_camera() -> void:
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var fwd := -basis.z
	camera.global_position = sub.global_position - fwd * 6.6 + basis * Vector3(3.4, 2.4, 0.0)
	camera.look_at(sub.global_position + fwd * 5.2 + Vector3.UP * 0.35, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0024
		pitch = clampf(pitch - event.relative.y * 0.0019, -0.95, 0.65)
	elif event is InputEventMouseButton and event.pressed and not _paused:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_toggle_pause()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_time += delta
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var fwd := -basis.z
	var desired := sub.global_position - fwd * 6.6 + basis * Vector3(3.4, 2.4, 0.0)
	var q := field.query(desired)
	if q.clearance < 1.2:
		desired = q.nearest + q.normal * maxf(0.4, q.radius - 1.2)
	camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-9.0 * delta))
	camera.look_at(sub.global_position + fwd * 5.2 + Vector3.UP * 0.35, Vector3.UP)

	if _shard:
		_shard.rotate_y(delta * 0.55)
	for j in _jellies:
		var node: Node3D = j["node"]
		if is_instance_valid(node):
			var b: Vector3 = j["base"]
			var ph: float = j["phase"]
			node.global_position = b + Vector3(sin(_time * 0.5 + ph) * 2.2,
				sin(_time * 0.8 + ph) * 1.2, cos(_time * 0.6 + ph) * 2.2)
	_update_torpedoes(delta)
	_update_combat(delta)
	_update_hud()
	_check_gate()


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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.95, 1.0)
	mat.emission_energy_multiplier = 3.0
	torpedo.material_override = mat
	add_child(torpedo)
	torpedo.global_position = from
	var b := Basis.looking_at(dir, Vector3.UP)
	torpedo.global_basis = b * Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0))
	AudioManager.play_sfx("fire", -9.0, randf_range(0.95, 1.05))
	_torpedoes.append({"node": torpedo, "vel": dir * 46.0, "life": 2.6})


func _on_shard_body(body: Node) -> void:
	if _shard_taken or body != sub:
		return
	_shard_taken = true
	_add_resonance(150.0)
	if _shard:
		_shard.visible = false
	_progress.text = "SHARDS  1 / 1"
	_objective.text = "REACH THE DIVE GATE"
	if _gate_mat:
		_gate_mat.albedo_color = Color(0.04, 0.20, 0.16)
		_gate_mat.emission = Color(0.35, 1.0, 0.75)
	AudioManager.play_sfx("shard", -5.0)
	_show_banner("SHARD RECOVERED  //  GATE OPEN")


func _check_gate() -> void:
	if not _shard_taken or _sector_clear:
		return
	if sub.global_position.distance_to(field.exit_pos) < 4.6:
		_sector_clear = true
		_add_resonance(200.0)
		# Dock repair: a gate patches the boat before the next sector.
		sub.repair(0.30)
		AudioManager.play_sfx("dive", -5.0)
		if sector_index + 1 >= SECTOR_COUNT:
			_objective.text = "TRENCH COMPLETE"
			sub.controls = false
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			_banner.text = "TRENCH COMPLETE  //  R TO DIVE AGAIN"
			_banner.visible = true
			_banner.modulate.a = 1.0
			_record_run()
		else:
			_objective.text = "SECTOR CLEAR"
			get_tree().create_timer(1.8).timeout.connect(_advance_sector)


func _advance_sector() -> void:
	if _dead:
		return
	_load_sector(sector_index + 1)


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
	_hazard_cd = maxf(0.0, _hazard_cd - delta)
	if _hazard_cd <= 0.0:
		for h in _hazards:
			var node: Node3D = h["node"]
			if is_instance_valid(node) and sub.global_position.distance_to(
					node.global_position + Vector3(0, 1.5, 0)) < float(h["radius"]):
				sub.take_hit(float(h["dps"]))
				_hazard_cd = 0.7
				break
	if not sub.alive and not _dead:
		_dead = true
		_record_run()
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

	var hurt: Array = sub.damaged_parts(3)
	if _systems:
		if hurt.is_empty():
			_systems.text = "SYSTEMS  //  NOMINAL"
			_systems.add_theme_color_override("font_color", Color(0.55, 0.82, 0.84))
		else:
			var bits: Array[String] = []
			for entry in hurt:
				bits.append("%s %d%%" % [_part_name(String(entry["part"])),
					int(round(float(entry["value"]) * 100.0))])
			_systems.text = "DMG  //  " + "  ·  ".join(bits)
			var worst := float(hurt[0]["value"])
			_systems.add_theme_color_override("font_color",
				UI.RED if worst < 0.5 else UI.AMBER)
	if _crack:
		var glass := float(sub.parts.get("viewport", 1.0))
		_crack.modulate.a = clampf((1.0 - glass) * 0.62, 0.0, 0.62)


func _update_sector_hud() -> void:
	var info := _sector_info()
	_sector_label.text = "%s  //  %s" % [String(info.get("code", "SECTOR 01")),
		String(info.get("name", "")).to_upper()]
	sub.depth_base = float(info.get("depth_start", 0.0))
	sub.snap_depth()


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true
	_banner.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.4)
	tw.tween_interval(2.8)
	tw.tween_property(_banner, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): _banner.visible = false)


# ---------------------------------------------------------------- hud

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
	_systems = UI.micro("SYSTEMS  //  NOMINAL", Color(0.55, 0.82, 0.84), 9)
	sys.add_child(_systems)
	_surge_label = UI.micro("SURGE 00  //  0%", Color(0.62, 0.56, 0.86), 9)
	sys.add_child(_surge_label)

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

	var depth_box := VBoxContainer.new()
	_hud_root.add_child(depth_box)
	depth_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	depth_box.offset_left = -300
	depth_box.offset_right = -28
	depth_box.offset_top = 26
	depth_box.add_theme_constant_override("separation", 0)
	depth_box.add_child(UI.micro("DEPTH", Color(0.55, 0.8, 0.82), 10))
	_depth_label = UI.title("0 M", 30, UI.WHITE)
	depth_box.add_child(_depth_label)
	_sector_label = UI.micro("SECTOR 01  //  THE SUNLIT SHELF", UI.AMBER, 10)
	depth_box.add_child(_sector_label)
	_kills_label = UI.micro("KILLS  0", Color(0.52, 0.72, 0.75), 10)
	depth_box.add_child(_kills_label)

	_crosshair = Crosshair.new()
	_hud_root.add_child(_crosshair)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_banner = UI.title("", 26, UI.CYAN)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_root.add_child(_banner)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -380
	_banner.offset_right = 380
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


func _build_pause() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 20
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)
	var root := Control.new()
	_pause_layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.008, 0.014, 0.82)
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := UI.panel(UI.CYAN)
	panel.custom_minimum_size = Vector2(440, 0)
	center.add_child(panel)
	var v := UI.vbox(8)
	panel.add_child(v)
	v.add_child(UI.micro("DIVE PAUSED", UI.CYAN, 10))
	v.add_child(UI.title("NEREID // STANDBY", 22, UI.WHITE))
	v.add_child(UI.hsep(UI.HAIR))
	v.add_child(UI.spacer(6))
	var resume := UI.button("RESUME DIVE", UI.CYAN, 360, 42, 17)
	resume.pressed.connect(_toggle_pause)
	v.add_child(resume)
	var restart := UI.button("RESTART RUN", UI.AMBER, 360, 42, 17)
	restart.pressed.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	v.add_child(restart)
	var menu := UI.button("TITLE SCREEN", UI.MUTED, 360, 42, 17)
	menu.pressed.connect(func():
		get_tree().paused = false
		Fader.go_to("res://scenes/MainMenu.tscn"))
	v.add_child(menu)
	v.add_child(UI.spacer(6))
	var hint := UI.micro("ESC TO RESUME", Color(0.45, 0.62, 0.66), 9)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	_pause_layer.visible = false


func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	_pause_layer.visible = _paused
	if _paused:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func snow_setup() -> void:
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
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.62, 0.82, 0.88, 0.55)
	snow.mesh = quad
	snow.material_override = mat
	camera.add_child(snow)
