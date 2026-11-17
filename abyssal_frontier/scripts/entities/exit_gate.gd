class_name ExitGate
extends Node2D
## Dive station gate. Unseals when all resonance shards are recovered.

var world = null
var is_open := false
var _time := 0.0
var _light: PointLight2D
var _pulse := 0.0


func _ready() -> void:
	z_index = 2
	_time = 0.0
	_light = PointLight2D.new()
	_light.texture = Fx.soft_texture()
	_light.energy = 0.4
	_light.color = Color(1.0, 0.4, 0.35)
	_light.texture_scale = 1.6
	add_child(_light)
	set_process(true)


func open() -> void:
	if is_open:
		return
	is_open = true
	_pulse = 1.0
	_light.color = Color(0.45, 1.0, 0.85)
	_light.energy = 1.0
	if world:
		world.spawn_ring(global_position, Color(0.5, 1.0, 0.9), 30.0, 240.0, 0.9)
		AudioManager.play_sfx("interact", -2.0, 0.7, 0.02)


func _process(delta: float) -> void:
	_time += delta
	_pulse = maxf(0.0, _pulse - delta)
	queue_redraw()


func _draw() -> void:
	var col := Color(0.5, 1.0, 0.85) if is_open else Color(1.0, 0.38, 0.36)
	var glow := 0.10 if is_open else 0.05
	draw_circle(Vector2.ZERO, 74.0, Color(col.r, col.g, col.b, glow * 0.6))
	draw_circle(Vector2.ZERO, 48.0, Color(col.r, col.g, col.b, glow))
	# Base pylon.
	draw_rect(Rect2(-10, 20, 20, 26), Color(0.05, 0.12, 0.14))
	draw_rect(Rect2(-14, 44, 28, 6), Color(0.08, 0.18, 0.2))
	# Rotating arcs.
	for i in 3:
		var start := _time * (0.9 if is_open else 0.35) + i * TAU / 3.0
		draw_arc(Vector2.ZERO, 46.0 + i * 6.0, start, start + 1.25, 28, Color(col.r, col.g, col.b, 0.65), 3.0, true)
	# Inner spokes.
	for i in 6:
		var ang := -_time * 0.4 + i * TAU / 6.0
		draw_line(Vector2(cos(ang), sin(ang)) * 30.0, Vector2(cos(ang), sin(ang)) * 40.0, Color(col.r, col.g, col.b, 0.35), 1.5)
	# Core.
	var core := 10.0 + sin(_time * 3.0) * 2.0 + _pulse * 12.0
	draw_circle(Vector2.ZERO, core, Color(col.r, col.g, col.b, 0.3))
	draw_circle(Vector2.ZERO, core * 0.55, Color(1, 1, 1, 0.55 if is_open else 0.25))
	if not is_open:
		draw_arc(Vector2.ZERO, 54.0, 0, TAU, 64, Color(1.0, 0.35, 0.3, 0.18), 6.0, true)
		# Lock glyph.
		draw_rect(Rect2(-7, -9, 14, 12), Color(0.05, 0.1, 0.12))
		draw_arc(Vector2(0, -9), 6.0, PI, TAU, 12, Color(0.8, 0.9, 0.9, 0.7), 2.0, true)
