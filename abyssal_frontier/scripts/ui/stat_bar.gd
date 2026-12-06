class_name StatBar
extends Control
## A single instrument line: micro label, right-aligned value, hairline bar.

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
	custom_minimum_size = Vector2(238, 27)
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

	# Label (micro caps) and value, on one quiet line.
	var label_x := 0.0
	if icon:
		draw_texture_rect(icon, Rect2(0, 1, 11, 11), false)
		label_x = 17.0
	draw_string(f, Vector2(label_x, 11), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
		Color(0.56, 0.74, 0.77, 0.95))
	var txt := _text_override
	if txt == "":
		txt = "%d" % int(round(_display))
	var tcol := Color(1.0, 0.58, 0.54, 1.0) if warn else Color(0.84, 0.95, 0.95, 0.95)
	draw_string(f, Vector2(0, 11), txt, HORIZONTAL_ALIGNMENT_RIGHT, size.x, 11, tcol)

	# Bar: a dark channel and a hairline of light.
	var top := 18.0
	var h := 3.0
	draw_rect(Rect2(0, top, size.x, h), Color(0.02, 0.06, 0.07, 0.85))
	var alpha := 0.85
	if warn:
		alpha = 0.55 + 0.45 * absf(sin(_pulse * 6.0))
	draw_rect(Rect2(0, top, size.x * ratio, h), Color(col.r, col.g, col.b, alpha))
	# Leading tick.
	if ratio > 0.01:
		draw_rect(Rect2(size.x * ratio - 1.5, top - 1.0, 2.0, h + 2.0),
			Color(col.r, col.g, col.b, 1.0))
	# Quarter ticks, barely there.
	for i in range(1, 4):
		var x := size.x * i / 4.0
		draw_line(Vector2(x, top), Vector2(x, top + h), Color(0.0, 0.03, 0.04, 0.55), 1.0)
