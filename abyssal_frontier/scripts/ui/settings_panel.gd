class_name SettingsPanel
extends PanelContainer

signal closed()

var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _checks: Dictionary = {}
var _quality_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(560, 0)
	visible = false
	add_theme_stylebox_override("panel", UI.stylebox(UI.PANEL_BG, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.55), 1, 6))

	var v := UI.vbox(10)
	add_child(v)

	var head := UI.hbox(12)
	head.add_child(UI.title("SYSTEM CONFIG", 30, UI.CYAN))
	head.add_child(UI.spacer_x())
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(flex)
	var close_x := UI.small_button("X", UI.MUTED, 42)
	close_x.pressed.connect(_close)
	head.add_child(close_x)
	v.add_child(head)
	v.add_child(UI.hsep(UI.LINE))
	v.add_child(UI.spacer(6))

	_add_slider(v, "master", "MASTER VOLUME")
	_add_slider(v, "music", "MUSIC")
	_add_slider(v, "sfx", "EFFECTS")
	v.add_child(UI.spacer(6))
	v.add_child(UI.hsep(Color(0.15, 0.4, 0.42, 0.3)))
	v.add_child(UI.spacer(6))

	_add_check(v, "fullscreen", "FULLSCREEN")
	_add_check(v, "shake", "SCREEN SHAKE")
	_add_check(v, "damage_numbers", "DAMAGE NUMBERS")
	_add_check(v, "show_fps", "SHOW FPS")
	_add_quality(v)
	v.add_child(UI.spacer(10))

	var footer := UI.hbox(10)
	var tip := UI.body("Changes are saved automatically.", 15, Color(0.42, 0.6, 0.63))
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(tip)
	var back := UI.small_button("BACK", UI.CYAN, 130)
	back.pressed.connect(_close)
	footer.add_child(back)
	v.add_child(footer)


func open() -> void:
	visible = true
	_refresh()
	move_to_front()
	var first: Control = null
	if _sliders.has("master"):
		first = _sliders["master"]
	if first:
		first.grab_focus()


func _close() -> void:
	visible = false
	AudioManager.play_sfx("click", -8.0)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _add_slider(parent: VBoxContainer, key: String, text: String) -> void:
	var h := UI.hbox(14)
	var l := UI.label(text, 17, Color(0.72, 0.87, 0.88), UI.BODY_BOLD)
	l.custom_minimum_size = Vector2(190, 24)
	h.add_child(l)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = float(GameState.settings.get(key, 0.8))
	slider.custom_minimum_size = Vector2(240, 22)
	UI.style_slider(slider, UI.CYAN)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float):
		GameState.settings[key] = value
		_update_slider_label(key)
		GameState.save_settings()
	)
	h.add_child(slider)
	var val := UI.label("%d%%" % int(slider.value * 100.0), 16, UI.CYAN, UI.BODY_BOLD)
	val.custom_minimum_size = Vector2(52, 24)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	_sliders[key] = slider
	_value_labels[key] = val
	parent.add_child(h)


func _update_slider_label(key: String) -> void:
	if not _sliders.has(key):
		return
	var slider: HSlider = _sliders[key]
	_value_labels[key].text = "%d%%" % int(slider.value * 100.0)


func _add_quality(parent: VBoxContainer) -> void:
	var h := UI.hbox(14)
	var l := UI.label("GRAPHICS QUALITY", 17, Color(0.72, 0.87, 0.88), UI.BODY_BOLD)
	l.custom_minimum_size = Vector2(190, 24)
	h.add_child(l)
	_quality_button = UI.small_button("HIGH", UI.CYAN, 150)
	_quality_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quality_button.pressed.connect(func():
		var q := (int(GameState.settings.get("quality", 2)) + 1) % 3
		GameState.settings["quality"] = q
		_update_quality_text()
		GameState.save_settings()
		AudioManager.play_sfx("click", -6.0)
	)
	h.add_child(_quality_button)
	var note := UI.label("", 13, Color(0.48, 0.64, 0.66), UI.BODY_FONT)
	note.text = "Higher = more ambience"
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(note)
	parent.add_child(h)
	_update_quality_text()


func _update_quality_text() -> void:
	if _quality_button == null:
		return
	var labels := ["LOW", "MEDIUM", "HIGH"]
	_quality_button.text = labels[clampi(int(GameState.settings.get("quality", 2)), 0, 2)]


func _add_check(parent: VBoxContainer, key: String, text: String) -> void:
	var cb := CheckButton.new()
	cb.text = text
	cb.button_pressed = bool(GameState.settings.get(key, false))
	cb.add_theme_font_override("font", UI.BODY_MEDIUM)
	cb.add_theme_font_size_override("font_size", 18)
	cb.add_theme_color_override("font_color", Color(0.72, 0.87, 0.88))
	cb.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	UI.style_check(cb, UI.CYAN)
	cb.toggled.connect(func(on: bool):
		GameState.settings[key] = on
		GameState.save_settings()
		AudioManager.play_sfx("click", -6.0)
	)
	_checks[key] = cb
	parent.add_child(cb)


func _refresh() -> void:
	for key in _sliders:
		_sliders[key].set_value_no_signal(float(GameState.settings.get(key, 0.8)))
		_update_slider_label(key)
	for key in _checks:
		_checks[key].set_pressed_no_signal(bool(GameState.settings.get(key, false)))
	_update_quality_text()
