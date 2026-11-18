class_name Torpedo
extends Area2D
## Player torpedo and hostile ink projectile.

var world = null
var direction := Vector2.RIGHT
var speed := 780.0
var damage := 25.0
var life := 1.6
var hostile := false
var size := 1.0
var quiet := false


func _ready() -> void:
	collision_layer = 16
	collision_mask = 2 if hostile else 5
	monitoring = true
	z_index = 20
	rotation = direction.angle()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0 if not hostile else 8.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		_detonate(false)


func _on_body_entered(body: Node) -> void:
	if hostile:
		if body is Player:
			body.take_damage(damage, global_position)
			_detonate(true)
			return
		if body is StaticBody2D:
			_detonate(true)
		return
	if body.has_method("take_damage"):
		body.take_damage(damage, global_position)
		_detonate(true)
		return
	if body is StaticBody2D:
		_detonate(true)


func _detonate(impact: bool) -> void:
	if not is_inside_tree():
		return
	if world:
		if hostile:
			world.spawn_impact(global_position, Color(1.0, 0.3, 0.35))
		else:
			world.spawn_explosion(global_position, size)
		if not quiet:
			AudioManager.play_sfx("explosion", -13.0 if not hostile else -9.0, 1.4 if hostile else 1.0, 0.08)
	queue_free()


func _draw() -> void:
	if hostile:
		draw_circle(Vector2.ZERO, 12.0, Color(1.0, 0.25, 0.35, 0.10))
		draw_circle(Vector2.ZERO, 8.0, Color(0.35, 0.02, 0.08, 0.9))
		draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.35, 0.4, 0.9))
		draw_circle(Vector2.ZERO, 2.0, Color(1, 0.9, 0.85))
		for i in 4:
			var ang := i * TAU / 4.0
			draw_line(Vector2(cos(ang), sin(ang)) * 9.0, Vector2(cos(ang), sin(ang)) * 13.0, Color(1.0, 0.4, 0.45, 0.6), 1.5)
	else:
		draw_circle(Vector2(-14, 0), 3.0 + sin(Time.get_ticks_msec() * 0.04) * 0.6, Color(0.5, 1.0, 1.0, 0.18))
		draw_line(Vector2(-20, 0), Vector2(-8, 0), Color(0.55, 1.0, 1.0, 0.35), 3.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(10, 0), Vector2(4, -4), Vector2(-7, -4), Vector2(-9, 0), Vector2(-7, 4), Vector2(4, 4)
		]), Color(0.72, 0.86, 0.88))
		draw_circle(Vector2(10, 0), 3.5, Color(0.9, 1.0, 1.0, 0.95))
		draw_circle(Vector2(10, 0), 7.0, Color(0.5, 1.0, 1.0, 0.15))
