class_name AbyssalBeacon
extends Node2D
## The signal source at the bottom of the trench. Activate it to win.

var world = null
var active := false
var _time := 0.0
var _light: PointLight2D


func _ready() -> void:
	z_index = 3
	scale = Vector2.ZERO
	_light = PointLight2D.new()
	_light.texture = Fx.soft_texture()
	_light.color = Color(0.55, 0.85, 1.0)
	_light.energy = 0.0
	_light.texture_scale = 2.4
	add_child(_light)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func activate() -> void:
	if active:
		return
	active = true
	AudioManager.play_sfx("upgrade", 0.0, 0.8)
	var tw := create_tween()
	tw.tween_property(_light, "energy", 2.2, 1.0)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var col := Color(0.55, 0.9, 1.0) if not active else Color(0.7, 1.0, 0.9)
	var pulsate := 0.5 + 0.5 * sin(_time * 2.0)
	# Base.
	draw_circle(Vector2.ZERO, 90.0, Color(col.r, col.g, col.b, 0.025))
	draw_circle(Vector2.ZERO, 50.0, Color(col.r, col.g, col.b, 0.05))
	for i in 4:
		var ang := i * TAU / 4.0 + _time * 0.2
		draw_arc(Vector2.ZERO, 42.0, ang, ang + 1.1, 16, Color(col.r, col.g, col.b, 0.4), 3.0, true)
	# Obelisk.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18, 20), Vector2(18, 20), Vector2(10, -30), Vector2(0, -46), Vector2(-10, -30)
	]), Color(0.07, 0.16, 0.19))
	draw_polyline(PackedVector2Array([
		Vector2(-18, 20), Vector2(-10, -30), Vector2(0, -46), Vector2(10, -30), Vector2(18, 20)
	]), Color(col.r, col.g, col.b, 0.5), 2.0, true)
	# Core.
	var core := 6.0 + pulsate * 3.0 + (6.0 if active else 0.0)
	draw_circle(Vector2(0, -8), core + 8.0, Color(col.r, col.g, col.b, 0.12))
	draw_circle(Vector2(0, -8), core, Color(1, 1, 1, 0.8))
	# Energy column.
	if active:
		draw_line(Vector2(0, -46), Vector2(0, -420), Color(col.r, col.g, col.b, 0.20), 14.0)
		draw_line(Vector2(0, -46), Vector2(0, -420), Color(1, 1, 1, 0.35), 3.0)
		for i in 5:
			var y := -60.0 - i * 70.0
			draw_circle(Vector2(sin(_time * 2.0 + i) * 8.0, y), 3.0, Color(1, 1, 1, 0.5))
