class_name BeamFx
extends Node2D
## One-shot energy beam visual for the Arc Lance. Fades and frees itself.

var start := Vector2.ZERO
var end_offset := Vector2.RIGHT * 300.0
var color := Color(0.55, 0.95, 1.0)
var width := 8.0
var life := 0.34
var _t := 0.0


func _ready() -> void:
	z_index = 22
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a: float = clampf(1.0 - _t / life, 0.0, 1.0)
	var w: float = width * (0.4 + 0.6 * a)
	draw_line(start, end_offset, Color(color.r, color.g, color.b, a * 0.30), w * 2.6, true)
	draw_line(start, end_offset, Color(color.r, color.g, color.b, a * 0.85), w, true)
	draw_line(start, end_offset * (0.55 + 0.45 * a), Color(0.95, 1.0, 1.0, a), w * 0.4, true)
	draw_circle(end_offset, w * 1.6 * a, Color(color.r, color.g, color.b, a * 0.7))
	draw_circle(end_offset, w * 0.8 * a, Color(0.9, 1.0, 1.0, a * 0.9))
