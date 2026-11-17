class_name DepthGauge
extends Control

var depth := 120.0
var max_depth := 1200.0
var accent := UI.CYAN


func _ready() -> void:
	custom_minimum_size = Vector2(34, 170)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_depth(d: float, m: float) -> void:
	depth = d
	max_depth = maxf(1.0, m)


func _draw() -> void:
	var x := size.x * 0.5
	var top := 12.0
	var bottom := size.y - 12.0
	draw_line(Vector2(x, top), Vector2(x, bottom), Color(0.35, 0.65, 0.68, 0.35), 1.0)
	for i in 9:
		var y := lerpf(top, bottom, i / 8.0)
		var long := i == 0 or i == 8 or i == 4
		draw_line(Vector2(x - (8.0 if long else 4.0), y), Vector2(x, y), Color(0.4, 0.75, 0.78, 0.5), 1.0)
	var f := clampf((depth - 0.0) / max_depth, 0.0, 1.0)
	var my := lerpf(top, bottom, f)
	draw_circle(Vector2(x, my), 5.0, Color(accent.r, accent.g, accent.b, 0.25))
	draw_circle(Vector2(x, my), 2.5, accent)
	draw_line(Vector2(x - 16, my), Vector2(x - 6, my), accent, 1.5)
	# Ticks labels.
	draw_string(UI.BODY_FONT, Vector2(x + 6, top + 4), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.45, 0.62, 0.65))
	draw_string(UI.BODY_FONT, Vector2(x + 6, bottom + 4), str(int(max_depth)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.45, 0.62, 0.65))
