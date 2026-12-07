class_name Sub3D
extends CharacterBody3D
## Third-person NEREID: camera-relative thrust, mouse aim, corridor clamping.
##
## Collision is resolved against TrenchField3D rather than mesh bodies, so the
## hull can slide along rock and can never lock itself into a wall.

signal fired(from: Vector3, dir: Vector3)

const HULL_RADIUS := 1.15
const BASE_SPEED := 11.0
const BOOST_SPEED := 18.0
const ACCEL := 30.0
const FIRE_DELAY := 0.42

var field: TrenchField3D
var camera: Camera3D
var model: Node3D
var vel := Vector3.ZERO
var hull := 100.0
var max_hull := 100.0
var o2 := 100.0
var max_o2 := 100.0
var battery := 100.0
var max_battery := 100.0
var alive := true
var boosting := false
var aim := Vector3.FORWARD
var depth := 0.0
var lights_on := true
var controls := true
var damage_flash := 0.0
var depth_base := 0.0
var current := Vector3.ZERO

var _start_y := 0.0
var _fire_cd := 0.0
var _time := 0.0
var _lamp: SpotLight3D
var _engine_glow: OmniLight3D
var _engine: AudioStreamPlayer3D


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	max_hull = 100.0
	max_o2 = 100.0
	max_battery = 100.0
	hull = max_hull
	o2 = max_o2
	battery = max_battery
	_start_y = global_position.y

	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = HULL_RADIUS
	cap.height = 4.4
	shape.shape = cap
	shape.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	add_child(shape)

	var path := "res://assets/models/nereid.glb"
	if ResourceLoader.exists(path):
		var packed: PackedScene = load(path)
		if packed:
			model = packed.instantiate()
			model.scale = Vector3.ONE * 0.88
			add_child(model)

	_lamp = SpotLight3D.new()
	_lamp.position = Vector3(0.0, 0.15, -2.0)
	_lamp.spot_range = 90.0
	_lamp.spot_angle = 37.0
	_lamp.light_energy = 85.0
	_lamp.light_color = Color(0.80, 0.93, 1.0)
	_lamp.shadow_enabled = false
	add_child(_lamp)

	var bow_fill := OmniLight3D.new()
	bow_fill.position = Vector3(0.0, 0.2, -2.6)
	bow_fill.omni_range = 34.0
	bow_fill.light_energy = 4.0
	bow_fill.light_color = Color(0.55, 0.80, 0.90)
	bow_fill.shadow_enabled = false
	add_child(bow_fill)

	var loop := load("res://assets/audio/engine_loop.wav") as AudioStreamWAV
	if loop:
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = loop.data.size() / 2
		_engine = AudioStreamPlayer3D.new()
		_engine.stream = loop
		_engine.volume_db = -30.0
		_engine.unit_size = 6.0
		_engine.max_distance = 80.0
		add_child(_engine)
		_engine.play()

	_engine_glow = OmniLight3D.new()
	_engine_glow.position = Vector3(0.0, 0.0, 2.3)
	_engine_glow.omni_range = 9.0
	_engine_glow.light_energy = 0.8
	_engine_glow.light_color = Color(1.0, 0.55, 0.22)
	add_child(_engine_glow)


func _physics_process(delta: float) -> void:
	if not alive or field == null:
		return
	_time += delta
	_fire_cd = maxf(0.0, _fire_cd - delta)
	damage_flash = maxf(0.0, damage_flash - delta * 2.2)

	var input_dir := Vector2.ZERO
	if controls and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var cam_basis := camera.global_basis if camera != null else global_basis
	var fwd := -cam_basis.z
	var right := cam_basis.x
	var desired := right * input_dir.x + fwd * (-input_dir.y)
	if desired.length() > 1.0:
		desired = desired.normalized()

	boosting = (Input.is_action_pressed("boost") and battery > 2.0
		and desired.length() > 0.1 and controls)
	if boosting:
		battery = maxf(0.0, battery - 17.0 * delta)
	var target_speed := BOOST_SPEED if boosting else BASE_SPEED
	vel = vel.move_toward(desired * target_speed, ACCEL * delta)
	if current.length() > 0.01:
		vel += current * delta

	global_position += vel * delta
	_clamp_to_trench()

	aim = fwd
	var face := aim
	if vel.length() > 2.2:
		face = vel.normalized()
	var up := Vector3.UP
	if absf(face.dot(up)) > 0.97:
		up = Vector3.FORWARD
	var target_basis := Basis.looking_at(face, up)
	global_basis = global_basis.slerp(target_basis, 1.0 - exp(-7.0 * delta)).orthonormalized()

	depth = depth_base + (_start_y - global_position.y)
	o2 = maxf(0.0, o2 - 0.45 * delta)
	if lights_on:
		battery = maxf(0.0, battery - 0.25 * delta)
	_engine_glow.light_energy = 0.7 + (1.6 if boosting else 0.0) + sin(_time * 9.0) * 0.18
	if _engine:
		var spd_now := vel.length()
		_engine.pitch_scale = 0.82 + spd_now * 0.022
		_engine.volume_db = clampf(-34.0 + spd_now * 0.55, -34.0, -16.0)

	if controls and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if Input.is_action_just_pressed("fire") and _fire_cd <= 0.0:
			_fire_cd = FIRE_DELAY
			fired.emit(global_position + face * 2.4, face)
		if Input.is_action_just_pressed("toggle_light"):
			toggle_lights()


func _clamp_to_trench() -> void:
	var q := field.query(global_position)
	if q.clearance < HULL_RADIUS:
		var push: float = HULL_RADIUS - q.clearance
		global_position -= q.normal * push
		var vn: float = vel.dot(q.normal)
		if vn > 0.0:
			vel -= q.normal * vn


func snap_depth() -> void:
	_start_y = global_position.y


func toggle_lights() -> void:
	lights_on = not lights_on
	if _lamp:
		_lamp.visible = lights_on


func take_hit(amount: float) -> void:
	if not alive:
		return
	hull = maxf(0.0, hull - amount)
	damage_flash = 0.55
	AudioManager.play_sfx("hull_hit", -7.0, randf_range(0.9, 1.15))
	if hull <= 0.0:
		alive = false
		vel = Vector3.ZERO
