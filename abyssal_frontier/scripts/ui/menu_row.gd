class_name MenuRow
extends Button
## A console menu row: index, label, optional right-aligned status, accent bar.
## Drawn by hand so the whole menu shares one hairline language.

var index := "01"
var label_text := "NEW DIVE"
var sub_text := ""
var accent := UI.CYAN
var _active := 0.0
var _target := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(760, 46)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	text = ""
	for st in ["normal", "hover", "focus", "pressed", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	mouse_entered.connect(_on_enter)
	mouse_exited.connect(_on_exit)
	focus_entered.connect(_on_enter)
	focus_exited.connect(_on_exit)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_process(true)


func setup(idx: String, text_value: String, sub: String, col: Color) -> MenuRow:
	index = idx
	label_text = text_value.to_upper()
	sub_text = sub
	accent = col
	queue_redraw()
	return self


func _on_enter() -> void:
	_target = 1.0


func _on_exit() -> void:
	_target = 0.0


func _process(delta: float) -> void:
	_active = move_toward(_active, _target, delta * 6.0)
	queue_redraw()


func _draw() -> void:
	var dim := disabled
	var f := UI.BODY_BOLD
	var a := _active
	var w := size.x
	var h := size.y

	# Armed row: a faint wash and a solid accent bar.
	if a > 0.01 and not dim:
		draw_rect(Rect2(2, 3, w - 2, h - 7), Color(accent.r, accent.g, accent.b, 0.055 * a))
		draw_rect(Rect2(0, 6, 2.0 + 1.0 * a, h - 12), Color(accent.r, accent.g, accent.b, 0.35 + 0.65 * a))
	else:
		draw_rect(Rect2(0, 6, 1, h - 12), Color(accent.r, accent.g, accent.b, 0.20))

	# Index.
	var idx_col := Color(accent.r, accent.g, accent.b, 0.85 if a > 0.4 else 0.45)
	if dim:
		idx_col = Color(0.35, 0.45, 0.48, 0.35)
	draw_string(f, Vector2(18, h * 0.5 + 4), index, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, idx_col)

	# Label.
	var lab_col := Color(0.70, 0.84, 0.85, 1.0).lerp(Color(1, 1, 1, 1.0), a)
	if dim:
		lab_col = Color(0.34, 0.43, 0.46, 0.5)
	draw_string(f, Vector2(64, h * 0.5 + 7), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, lab_col)

	# Right-aligned status.
	if sub_text != "":
		var sc := Color(accent.r, accent.g, accent.b, 0.75 if not dim else 0.25)
		draw_string(f, Vector2(0, h * 0.5 + 4), sub_text, HORIZONTAL_ALIGNMENT_RIGHT, w - 8, 11, sc)

	# Baseline hairline.
	draw_line(Vector2(64, h - 1), Vector2(w - 8, h - 1),
		Color(0.30, 0.74, 0.76, 0.10 + 0.10 * a), 1.0)
