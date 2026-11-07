extends CharacterBody3D
class_name ExosuitController
signal suit_state_changed
@export var walk_speed := 5.0
@export var swim_speed := 7.0
@export var boost_speed := 15.0
@export var acceleration := 8.0
@export var water_drag := 2.2
@export var mouse_sensitivity := 0.0022
@export var oxygen_max := 100.0
@export var energy_max := 100.0
@export var health_max := 100.0
@export var weapon_damage := 34.0
@export var weapon_range := 90.0
var oxygen := 100.0
var energy := 100.0
var health := 100.0
var boost_active := false
var is_swimming := true
var drone_deployed := false
var fire_cooldown := 0.0
var scan_cooldown := 0.0
var look_pitch := 0.0
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
func _ready() -> void:
	oxygen = oxygen_max
	energy = energy_max
	health = health_max
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		look_pitch = clampf(look_pitch - event.relative.y * mouse_sensitivity, -1.48, 1.48)
		head.rotation.x = look_pitch
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			fire_weapon()
func _physics_process(delta: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	scan_cooldown = maxf(0.0, scan_cooldown - delta)
	oxygen = maxf(0.0, oxygen - delta * 0.12)
	if oxygen <= 0.0:
		health = maxf(0.0, health - delta * 4.0)
	if health <= 0.0:
		health = health_max
		oxygen = oxygen_max
		energy = energy_max
		global_position = Vector3(0, 1.2, 7)
	var input_2d := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))).normalized()
	var wish := global_transform.basis.x * input_2d.x + -global_transform.basis.z * input_2d.y
	var vertical := float(Input.is_key_pressed(KEY_SPACE)) - float(Input.is_key_pressed(KEY_CTRL))
	var moving := wish.length_squared() > 0.001 or absf(vertical) > 0.01
	boost_active = Input.is_key_pressed(KEY_SHIFT) and energy > 1.0 and moving
	var target_speed := boost_speed if boost_active else (swim_speed if is_swimming else walk_speed)
	var desired := wish * target_speed
	if is_swimming:
		desired.y = vertical * target_speed * 0.72
		velocity = velocity.lerp(desired, clampf(acceleration * delta, 0.0, 1.0))
		velocity *= 1.0 / (1.0 + water_drag * delta)
	else:
		if not is_on_floor():
			velocity.y -= 9.8 * delta
		else:
			velocity.y = -0.2
		velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
		velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)
		if Input.is_key_pressed(KEY_SPACE) and is_on_floor():
			velocity.y = 5.0
	if boost_active:
		energy = maxf(0.0, energy - delta * 24.0)
	else:
		energy = minf(energy_max, energy + delta * 9.0)
	move_and_slide()
	if Input.is_key_pressed(KEY_F):
		is_swimming = true
	if Input.is_key_pressed(KEY_G):
		is_swimming = false
	if Input.is_key_pressed(KEY_Q) and not drone_deployed:
		drone_deployed = true
		suit_state_changed.emit()
	if Input.is_key_pressed(KEY_E) and scan_cooldown <= 0.0:
		scan_cooldown = 1.0
		suit_state_changed.emit()
func fire_weapon() -> void:
	if fire_cooldown > 0.0 or energy < 8.0:
		return
	fire_cooldown = 0.28
	energy -= 8.0
	var from := camera.global_position
	var to := from + -camera.global_transform.basis.z * weapon_range
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit and hit.collider.has_method("take_damage"):
		hit.collider.take_damage(weapon_damage)
	suit_state_changed.emit()
func take_damage(amount: float) -> void:
	health = maxf(0.0, health - amount)
	suit_state_changed.emit()
