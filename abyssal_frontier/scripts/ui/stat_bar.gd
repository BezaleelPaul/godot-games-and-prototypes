class_name StatBar
extends Control

var title := "HULL"
var value := 100.0
var max_value := 100.0
var bar_color := UI.CYAN
var low_color := UI.RED
var low_threshold := 25.0
var _display := 100.0
var _text_override := ""
var _pulse := 0.0
var _acc := 0.0
var icon: Texture2D


func _ready() -> void:
	custom_minimum_size = Vector2(238, 32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(v: float, m: float, text_override := "") -> void:
	value = v
	max_value = maxf(1.0, m)
	_text_override = text_override


func _process(delta: float) -> void:
	_display = lerpf(_display, value, clampf(delta * 10.0, 0.0, 1.0))
	_pulse += delta
	_acc += delta
	if _acc < 0.05:
		return
	_acc = 0.0
	queue_redraw()


func _draw() -> void:
	var f := UI.BODY_BOLD
	var ratio := clampf(_display / max_value, 0.0, 1.0)
	var warn := ratio * 100.0 < low_threshold
	var col := low_color if warn else bar_color
	if icon:
		draw_texture_rect(icon, Rect2(0, 1, 11, 11), false)
	draw_string(f, Vector2(15 if icon else 0, 12), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.62, 0.76, 0.78, 0.9))
	var txt := _text_override
	if txt == "":
		txt = "%d / %d" % [int(round(_display)), int(max_value)]
	var tcol := Color(1.0, 0.55, 0.5, 0.9) if warn else Color(0.82, 0.94, 0.94, 0.9)
	draw_string(f, Vector2(0, 12), txt, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 12, tcol)
	var top := 18.0
	var h := 9.0
	draw_rect(Rect2(0, top, size.x, h), Color(0.01, 0.04, 0.05, 0.8))
	draw_rect(Rect2(0, top, size.x * ratio, h), Color(col.r, col.g, col.b, 0.82 if not warn else 0.65 + 0.25 * sin(_pulse * 8.0)))
	# Segments.
	for i in range(1, 10):
		var x := size.x * i / 10.0
		draw_line(Vector2(x, top), Vector2(x, top + h), Color(0.01, 0.05, 0.06, 0.45), 1.0)
	draw_rect(Rect2(0, top, size.x, h), Color(col.r, col.g, col.b, 0.35), false, 1.0)
