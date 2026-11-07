extends CharacterBody3D
class_name HunterDrone
@export var max_health := 100.0
@export var move_speed := 2.4
@export var detection_range := 22.0
@export var attack_range := 3.0
@export var attack_damage := 8.0
@export var attack_interval := 1.8
var health := 100.0
var target: Node3D
var attack_timer := 0.0
var strafe_phase := 0.0
var dead := false
func _ready() -> void:
	health = max_health
	add_to_group("hostile")
func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(target):
		return
	attack_timer = maxf(0.0, attack_timer - delta)
	var offset := target.global_position - global_position
	var distance := offset.length()
	if distance <= detection_range:
		var direction := offset.normalized()
		strafe_phase += delta * 1.4
		var strafe := global_transform.basis.x * sin(strafe_phase) * 0.45
		if distance > attack_range:
			velocity = velocity.lerp((direction + strafe).normalized() * move_speed, delta * 2.0)
			look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z), Vector3.UP)
		else:
			velocity = Vector3.ZERO
			if attack_timer <= 0.0 and target.has_method("take_damage"):
				target.take_damage(attack_damage)
				attack_timer = attack_interval
	else:
		velocity = velocity.move_toward(Vector3.ZERO, delta * 2.0)
	move_and_slide()
func take_damage(amount: float) -> void:
	if dead:
		return
	health -= amount
	if health <= 0.0:
		dead = true
		queue_free()
