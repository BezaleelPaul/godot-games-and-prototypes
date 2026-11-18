class_name BubblePlant
extends Node2D
## Oxygen flora. A cluster of gas pods that vents breathable oxygen when the
## sub drifts close — Subnautica's brain coral, abyssal edition.

var world = null
var radius := 82.0
var rate := 8.5
var variant := 0
var _time := 0.0
var _active := false
var _particles: CPUParticles2D


func _ready() -> void:
	z_index = 1
	_time = randf() * 6.0
	_particles = CPUParticles2D.new()
	_particles.texture = Fx.soft_texture()
	_particles.amount = 14
	_particles.lifetime = 1.8
	_particles.local_coords = false
	_particles.position = Vector2(0, -6)
	_particles.direction = Vector2(0, -1)
	_particles.spread = 26.0
	_particles.gravity = Vector2(0, -30)
	_particles.initial_velocity_min = 18.0
	_particles.initial_velocity_max = 42.0
	_particles.scale_amount_min = 0.4
	_particles.scale_amount_max = 1.4
	_particles.color = Color(0.5, 1.0, 0.7, 0.22)
	add_child(_particles)


func _physics_process(delta: float) -> void:
	if world == null or world.player == null or not world.player.alive:
		_active = false
		return
	var p: Player = world.player
	var d := global_position.distance_to(p.global_position)
	_active = d < radius
	if _active and p.o2 < p.max_o2:
		p.o2 = minf(p.max_o2, p.o2 + rate * delta)


func _process(delta: float) -> void:
	_time += delta
	_particles.emitting = _active
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * (3.4 if _active else 1.6))
	var green := Color(0.45, 1.0, 0.65)
	# Ambient bloom.
	draw_circle(Vector2(0, -4), 34.0 + pulse * 8.0, Color(green.r, green.g, green.b, 0.03 + pulse * 0.03))
	# Gas pods on stalks — the cluster grows differently each time.
	var pods := 3 + variant
	for i in pods:
		var ang := -2.4 + i * (1.8 / float(pods))
		var base := Vector2(cos(ang) * 14.0, 6.0 + i * 3.0)
		var stem := 18.0 + ((i + variant) % 3) * 5.0
		var top := base + Vector2(sin(_time * 1.2 + i) * 3.0, -stem)
		draw_line(base, top, Color(0.18, 0.45, 0.30), 2.5)
		draw_circle(top, 5.5, Color(0.55, 1.0, 0.7, 0.22 + pulse * 0.12))
		draw_circle(top, 3.2, Color(0.75, 1.0, 0.82, 0.55 + pulse * 0.35))
	# Ripe pod above the cluster.
	draw_circle(Vector2(0, -24), 7.0, Color(0.6, 1.0, 0.75, 0.20 + pulse * 0.16))
	draw_circle(Vector2(0, -24), 4.0, Color(0.8, 1.0, 0.86, 0.6 + pulse * 0.4))
