class_name FrameDecor
extends Control
## Corner brackets and thin technical framing drawn over menus and HUD.

@export var accent: Color = UI.CYAN
@export var margin_px := 26.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var m := margin_px
	var s := size
	var a := Color(accent.r, accent.g, accent.b, 0.35)
	var b := Color(accent.r, accent.g, accent.b, 0.12)
	var arm := 26.0
	# Corner brackets.
	var corners := [
		[Vector2(m, m), Vector2(1, 1)],
		[Vector2(s.x - m, m), Vector2(-1, 1)],
		[Vector2(m, s.y - m), Vector2(1, -1)],
		[Vector2(s.x - m, s.y - m), Vector2(-1, -1)],
	]
	for c in corners:
		var p: Vector2 = c[0]
		var d: Vector2 = c[1]
		draw_line(p, p + Vector2(arm * d.x, 0), a, 1.5)
		draw_line(p, p + Vector2(0, arm * d.y), a, 1.5)
		draw_circle(p, 1.8, a)
	# Edge ticks.
	for i in range(1, 12):
		var x := m + (s.x - m * 2.0) * i / 12.0
		draw_line(Vector2(x, m - 5), Vector2(x, m), b, 1.0)
		draw_line(Vector2(x, s.y - m), Vector2(x, s.y - m + 5), b, 1.0)
	for i in range(1, 7):
		var y := m + (s.y - m * 2.0) * i / 7.0
		draw_line(Vector2(m - 5, y), Vector2(m, y), b, 1.0)
		draw_line(Vector2(s.x - m, y), Vector2(s.x - m + 5, y), b, 1.0)
