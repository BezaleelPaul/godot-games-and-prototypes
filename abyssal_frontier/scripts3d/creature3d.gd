class_name Creature3D
extends Node3D
## A trench angler: wanders its stretch of tunnel, chases the lit sub, bites.
## Two torpedo hits kill it. Jaw, tail and lure are separate import nodes, so
## the animation is procedural instead of skeletal.

signal died(pos: Vector3)

## A trench angler is roughly 2 m nose to tail: smaller than the 3.5 m NEREID,
## close enough to be dangerous, big enough to read.
const MODEL_SCALE := 1.0
const BITE_RANGE := 2.6
const BITE_DAMAGE := 6.0
const BITE_DELAY := 1.4

const FISH_ALBEDO := preload("res://assets/textures3d/fish_albedo.png")
const FISH_NORMAL := preload("res://assets/textures3d/fish_normal.png")

var field: TrenchField3D
var player: Node3D
var home := Vector3.ZERO
var health := 2
var speed := 4.2
var chase_speed := 7.2
var aggro_range := 26.0

var vel := Vector3.ZERO
var dead := false

var _rng := RandomNumberGenerator.new()
var _wander_target := Vector3.ZERO
var _wander_t := 0.0
var _bite_cd := 0.0
var _time := 0.0
var _flash := 0.0
var _model: Node3D
var _anim: AnimationPlayer
var _lure_light: OmniLight3D
var _base_scale := Vector3.ONE


func _ready() -> void:
	_rng.randomize()
	var path := "res://assets/models/angler3d.glb"
	if ResourceLoader.exists(path):
		var packed: PackedScene = load(path)
		if packed:
			_model = packed.instantiate()
			_model.scale = Vector3.ONE * MODEL_SCALE
			add_child(_model)
			_base_scale = _model.scale
			_apply_skin(_model)
	_setup_animation()
	_wander_target = home


## The fish is skinned to a spine, so motion comes from the baked Swim/Bite
## actions rather than rotating rigid chunks.
func _setup_animation() -> void:
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		var names := _anim.get_animation_list()
		if names.has("Swim"):
			_anim.get_animation("Swim").loop_mode = Animation.LOOP_LINEAR
			_anim.play("Swim")
		elif names.size() > 0:
			_anim.play(names[0])

	var skel := find_child("Skeleton3D", true, false) as Skeleton3D
	_lure_light = OmniLight3D.new()
	_lure_light.light_color = Color(0.42, 0.95, 1.0)
	_lure_light.light_energy = 26.0
	_lure_light.omni_range = 14.0
	_lure_light.shadow_enabled = false
	if skel != null and skel.find_bone("lure") >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = "lure"
		skel.add_child(att)
		att.add_child(_lure_light)
	else:
		_lure_light.position = Vector3(0.0, 0.34, -1.26)
		_model.add_child(_lure_light)


## Mottled hide via object-space triplanar, so the 2.4 m fish does not need UVs.
func _apply_skin(root: Node) -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = FISH_ALBEDO
	skin.normal_enabled = true
	skin.normal_texture = FISH_NORMAL
	skin.normal_scale = 0.9
	skin.uv1_triplanar = true
	skin.uv1_scale = Vector3(1.8, 1.8, 1.8)
	skin.roughness = 0.48
	skin.metallic_specular = 0.55
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for s in range(mesh.get_surface_count()):
			var m: Material = mesh.surface_get_material(s)
			if m == null:
				continue
			var n := m.resource_name.to_lower()
			if n.contains("hide") or n.contains("fin"):
				mi.set_surface_override_material(s, skin)


func setup(field_ref: TrenchField3D, player_ref: Node3D, home_pos: Vector3) -> void:
	field = field_ref
	player = player_ref
	home = home_pos
	global_position = home_pos
	_wander_target = home_pos


func _physics_process(delta: float) -> void:
	if dead or field == null or player == null:
		return
	_time += delta
	_bite_cd = maxf(0.0, _bite_cd - delta)
	_flash = maxf(0.0, _flash - delta * 3.0)
	if _model:
		_model.scale = _base_scale * (1.0 + _flash * 0.10)

	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var chasing := dist < aggro_range and bool(player.get("lights_on"))
	var target: Vector3
	if chasing:
		target = player.global_position
	else:
		_wander_t -= delta
		if _wander_t <= 0.0 or global_position.distance_to(_wander_target) < 2.5:
			_wander_t = _rng.randf_range(2.6, 5.2)
			_wander_target = _pick_wander()
		target = _wander_target

	var wanted := (target - global_position)
	if wanted.length() > 0.3:
		wanted = wanted.normalized() * (chase_speed if chasing else speed)
	else:
		wanted = Vector3.ZERO
	vel = vel.move_toward(wanted, 16.0 * delta)
	global_position += vel * delta
	_clamp_to_trench()

	if vel.length() > 0.8:
		var f := vel.normalized()
		var up := Vector3.UP
		if absf(f.dot(up)) > 0.97:
			up = Vector3.FORWARD
		var b := Basis.looking_at(f, up)
		global_basis = global_basis.slerp(b, 1.0 - exp(-8.0 * delta)).orthonormalized()

	if _lure_light:
		_lure_light.light_energy = 24.0 + sin(_time * 5.5) * 8.0

	if dist < BITE_RANGE and _bite_cd <= 0.0:
		_bite_cd = BITE_DELAY
		# The bite lands on the component facing the fish, not on a single pool.
		if player.has_method("bite"):
			player.bite(global_position, BITE_DAMAGE)
		elif player.has_method("take_hit"):
			player.take_hit(BITE_DAMAGE)
		if _anim and _anim.has_animation("Bite") and _anim.current_animation != "Bite":
			_anim.play("Bite", 0.06)
			_anim.queue("Swim")
		vel += (global_position - player.global_position).normalized() * 4.0


func _pick_wander() -> Vector3:
	var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 0.4),
		_rng.randf_range(-1, 1)).normalized()
	return home + dir * _rng.randf_range(6.0, 18.0)


func _clamp_to_trench() -> void:
	var q := field.query(global_position)
	var radius := 0.90
	if q.clearance < radius:
		global_position -= q.normal * (radius - q.clearance)
		var vn := vel.dot(q.normal)
		if vn > 0.0:
			vel -= q.normal * vn


func take_hit(amount: float) -> void:
	if dead:
		return
	health -= amount
	_flash = 1.0
	if health <= 0.0:
		dead = true
		died.emit(global_position)
		queue_free()
