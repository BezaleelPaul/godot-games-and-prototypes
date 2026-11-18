class_name DomainPylon
extends StaticBody2D
## Resonance pylon summoned by a domain guardian. Break all three to drop its shield.

var world = null
var boss: DomainBoss = null
var element := Color(0.45, 1.0, 0.9)
var health := 150.0
var max_health := 150.0
var body_radius := 20.0
var _time := 0.0
var _flash := 0.0
var _dead := false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	z_index = 8
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	shape.shape = circle
	add_child(shape)
	_time = randf() * 6.0


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	queue_redraw()


func take_damage(amount: float, _source := Vector2.ZERO) -> void:
	if _dead:
		return
	health = maxf(0.0, health - amount)
	_flash = 1.0
	if world:
		world.float_text(global_position + Vector2(randf_range(-8, 8), -30), str(int(amount)), element, 15)
		world.spawn_impact(global_position, element, 5)
	queue_redraw()
	if health <= 0.0:
		_die()


func _die() -> void:
	if _dead:
		return
	_dead = true
	collision_layer = 0
	if world:
		world.spawn_explosion(global_position, 1.1, element)
		world.spawn_ring(global_position, element, 20.0, 260.0, 0.6, 3.0)
		world.add_trauma(0.3)
		world.pylons.erase(self)
	AudioManager.play_sfx("shard", -6.0, 0.7, 0.04)
	if boss and is_instance_valid(boss):
		boss.on_pylon_destroyed(self)
	queue_free()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	# Beam to the guardian while the shield holds.
	if boss and is_instance_valid(boss) and boss.shielded:
		var to := to_local(boss.global_position)
		draw_line(Vector2.ZERO, to, Color(element.r, element.g, element.b, 0.10 + pulse * 0.10), 3.0)
	# Rune ring.
	draw_arc(Vector2.ZERO, 34.0, 0, TAU, 24, Color(element.r, element.g, element.b, 0.20 + pulse * 0.15), 2.0, true)
	# Crystal pylon.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-12, 16), Vector2(-6, -22), Vector2(0, -34), Vector2(6, -22), Vector2(12, 16),
	]), Color(0.10, 0.22, 0.24, 0.95))
	draw_line(Vector2(0, -32), Vector2(0, 14), Color(element.r, element.g, element.b, 0.55 + pulse * 0.3), 2.0)
	draw_circle(Vector2(0, -30), 6.0, Color(element.r, element.g, element.b, 0.15 + pulse * 0.15))
	# Health bar.
	var w := 40.0
	draw_rect(Rect2(-w * 0.5, -50, w, 4), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-w * 0.5, -50, w * clampf(health / max_health, 0.0, 1.0), 4), element)
	# Hit flash.
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, 36.0, Color(1, 1, 1, 0.10 * _flash))
