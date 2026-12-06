class_name CooldownBar
extends Control
## Weapon line: name, state, and a hairline charge bar that fills as it arms.

var title := "TORPEDO"
var ratio := 1.0
var bar_color := UI.CYAN
var subtitle := "READY"
var _last_ratio := -1.0
var _last_sub := ""


func _ready() -> void:
	custom_minimum_size = Vector2(180, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_state(r: float, sub: String, col: Color) -> void:
	var nr := clampf(r, 0.0, 1.0)
	if absf(nr - _last_ratio) < 0.04 and sub == _last_sub:
		bar_color = col
		return
	_last_ratio = nr
	_last_sub = sub
	ratio = nr
	subtitle = sub
	bar_color = col
	queue_redraw()


func _draw() -> void:
	draw_string(UI.BODY_BOLD, Vector2(0, 10), title, HORIZONTAL_ALIGNMENT_LEFT, -1,
		10, Color(0.56, 0.74, 0.77, 0.95))
	var ready := ratio >= 0.999
	draw_string(UI.BODY_BOLD, Vector2(0, 10), subtitle, HORIZONTAL_ALIGNMENT_RIGHT,
		size.x, 10, bar_color if ready else Color(bar_color.r, bar_color.g, bar_color.b, 0.55))
	draw_rect(Rect2(0, 16, size.x, 2), Color(0.02, 0.06, 0.07, 0.85))
	draw_rect(Rect2(0, 16, size.x * ratio, 2), Color(bar_color.r, bar_color.g, bar_color.b,
		0.95 if ready else 0.65))
	if ratio > 0.01:
		draw_rect(Rect2(size.x * ratio - 1.5, 15, 2.0, 4), bar_color)
