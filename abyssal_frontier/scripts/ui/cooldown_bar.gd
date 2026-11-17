class_name CooldownBar
extends Control

var title := "TORPEDO"
var ratio := 1.0
var bar_color := UI.CYAN
var subtitle := "READY"
var _last_ratio := -1.0
var _last_sub := ""


func _ready() -> void:
	custom_minimum_size = Vector2(150, 26)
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
	draw_string(UI.BODY_BOLD, Vector2(0, 10), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 0.7, 0.72))
	draw_string(UI.BODY_BOLD, Vector2(0, 10), subtitle, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 11, bar_color)
	draw_rect(Rect2(0, 15, size.x, 6), Color(0.01, 0.04, 0.05, 0.8))
	draw_rect(Rect2(0, 15, size.x * ratio, 6), Color(bar_color.r, bar_color.g, bar_color.b, 0.8))
	draw_rect(Rect2(0, 15, size.x, 6), Color(bar_color.r, bar_color.g, bar_color.b, 0.28), false, 1.0)
