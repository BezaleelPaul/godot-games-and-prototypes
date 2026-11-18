class_name HazardVent
extends Node2D
## Hydrothermal vent. Damages the hull if the sub drifts too close.

var world = null
var power := 1.0
var tint := Color(1.0, 0.45, 0.18)
var variant := 0
var _time := 0.0
var _cooldown := 0.0
var _particles: CPUParticles2D


func _ready() -> void:
	z_index = 1
	_time = randf() * 10.0
	scale = Vector2.ONE * randf_range(0.85, 1.3)
	_particles = CPUParticles2D.new()
	_particles.texture = Fx.soft_texture()
	_particles.amount = 16
	_particles.lifetime = 2.4
	_particles.local_coords = false
	_particles.position = Vector2(0, -14)
	_particles.direction = Vector2(0, -1)
	_particles.spread = 18.0
	_particles.gravity = Vector2(0, -28)
	_particles.initial_velocity_min = 22.0
	_particles.initial_velocity_max = 55.0
	_particles.scale_amount_min = 0.5
	_particles.scale_amount_max = 1.8
	_particles.color = Color(tint.r, tint.g, tint.b, 0.20)
	add_child(_particles)


func _process(delta: float) -> void:
	_time += delta
	_cooldown = maxf(0.0, _cooldown - delta)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if world == null or world.player == null or not world.player.alive:
		return
	if _cooldown > 0.0:
		return
	if global_position.distance_to(world.player.global_position) < 52.0 * scale.x:
		_cooldown = 0.9
		world.player.take_damage((7.0 + world.sector_index * 1.6) * power, global_position)
		world.spawn_impact(world.player.global_position, tint, 8)
		AudioManager.play_sfx("hit", -8.0, 1.2, 0.05)


func _draw() -> void:
	var pulsate := 0.5 + 0.5 * sin(_time * 2.4)
	draw_circle(Vector2(0, -8), 62.0 + pulsate * 10.0, Color(tint.r, tint.g * 0.8, tint.b * 0.6, 0.025 + pulsate * 0.02))
	draw_circle(Vector2(0, -8), 30.0, Color(tint.r, tint.g, tint.b, 0.05))
	# Chimney silhouette — three shapes for the same hazard.
	match variant:
		1:
			for sx in [-11.0, 11.0]:
				draw_colored_polygon(PackedVector2Array([
					Vector2(sx - 9, 16), Vector2(sx + 9, 16), Vector2(sx + 5, -22), Vector2(sx - 5, -22),
				]), Color(0.16, 0.08, 0.07))
				draw_rect(Rect2(sx - 6, -25, 12, 5), Color(0.26, 0.11, 0.08))
				draw_circle(Vector2(sx, -20), 3.0 + pulsate * 1.6, Color(tint.r, tint.g * 0.9, tint.b * 0.7, 0.8))
		2:
			draw_colored_polygon(PackedVector2Array([
				Vector2(-34, 18), Vector2(34, 18), Vector2(22, -8), Vector2(9, -13), Vector2(-8, -12), Vector2(-24, -6),
			]), Color(0.16, 0.08, 0.07))
			draw_rect(Rect2(-8, -16, 15, 5), Color(0.26, 0.11, 0.08))
			draw_circle(Vector2(0, -15), 4.0 + pulsate * 2.4, Color(tint.r, tint.g * 0.9, tint.b * 0.7, 0.85))
		_:
			draw_colored_polygon(PackedVector2Array([
				Vector2(-20, 14), Vector2(20, 14), Vector2(9, -16), Vector2(-9, -16)
			]), Color(0.16, 0.08, 0.07))
			draw_rect(Rect2(-9, -18, 18, 5), Color(0.28, 0.12, 0.08))
			draw_circle(Vector2(0, -20), 4.0 + pulsate * 2.0, Color(tint.r, tint.g * 0.9, tint.b * 0.7, 0.8))
	# Glowing fissures.
	for i in 5:
		var ang := i * 2.1 + _time * 0.2
		var p := Vector2(cos(ang), sin(ang)) * (18.0 + i * 4.0)
		draw_circle(p + Vector2(0, 10), 2.2, Color(tint.r, tint.g, tint.b, 0.4 + pulsate * 0.3))
	for i in 4:
		var y := -30.0 - i * 18.0
		var off := sin(_time * 1.8 + i * 1.3) * 8.0
		draw_circle(Vector2(off, y), 3.5, Color(tint.r, tint.g * 0.9, tint.b * 0.7, 0.12))
