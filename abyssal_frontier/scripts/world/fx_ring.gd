class_name FxRing
extends Node2D

var color := Color.WHITE
var start_radius := 10.0
var end_radius := 200.0
var duration := 0.6
var width := 3.0
var elapsed := 0.0


func setup(pos: Vector2, col: Color, from_r: float, to_r: float, dur: float, line_width := 3.0) -> void:
	position = pos
	color = col
	start_radius = from_r
	end_radius = to_r
	duration = maxf(0.05, dur)
	width = line_width
	z_index = 24
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var f := clampf(elapsed / duration, 0.0, 1.0)
	var r := lerpf(start_radius, end_radius, f)
	var a := (1.0 - f) * 0.55
	draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, a * 0.06))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(color.r, color.g, color.b, a), width * (1.0 - f * 0.5), true)
	draw_arc(Vector2.ZERO, r * 0.94, 0.0, TAU, 64, Color(color.r, color.g, color.b, a * 0.2), 1.0, true)
