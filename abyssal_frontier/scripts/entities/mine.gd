class_name Mine
extends Area2D
## Deep charge: drifts, arms, then detonates when a predator comes close.

const BLAST_RADIUS := 165.0
const TRIGGER_RADIUS := 56.0

var world = null
var armed := false
var arm_time := 0.7
var life := 14.0
var _time := 0.0
var _done := false
var _pulse := 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 4
	monitoring = true
	z_index = 14
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_time += delta
	_pulse += delta * (9.0 if armed else 4.0)
	life -= delta
	if life <= 0.0:
		_explode()
		return
	if not armed:
		arm_time -= delta
		if arm_time <= 0.0:
			armed = true
	else:
		if world:
			for e in world.enemies:
				if is_instance_valid(e) and e.global_position.distance_to(global_position) < TRIGGER_RADIUS + e.body_radius:
					_explode()
					return
	if Engine.get_process_frames() % 4 == 0:
		queue_redraw()


func _on_body_entered(body: Node) -> void:
	if armed and body is Enemy:
		_explode()


func _explode() -> void:
	if _done:
		return
	_done = true
	if world and world.has_method("detonate_mine"):
		world.detonate_mine(self)
	queue_free()


func _draw() -> void:
	var blink := 0.5 + 0.5 * sin(_pulse)
	if armed:
		draw_circle(Vector2.ZERO, 20.0, Color(1.0, 0.45, 0.30, 0.10))
		draw_arc(Vector2.ZERO, 16.0, 0, TAU, 18, Color(1.0, 0.5, 0.35, 0.35 + 0.25 * blink), 1.5, true)
	draw_circle(Vector2.ZERO, 9.0, Color(0.08, 0.10, 0.13, 0.95))
	draw_circle(Vector2.ZERO, 6.0, Color(0.16, 0.2, 0.24, 0.95))
	draw_circle(Vector2(0, -2), 3.0, Color(1.0, 0.55 + 0.4 * blink, 0.3, 0.9))
	for i in 4:
		var ang := i * TAU / 4.0 + _time * 0.6
		draw_line(Vector2(cos(ang), sin(ang)) * 9.0, Vector2(cos(ang), sin(ang)) * 12.0, Color(0.4, 0.5, 0.55, 0.7), 2.0)
