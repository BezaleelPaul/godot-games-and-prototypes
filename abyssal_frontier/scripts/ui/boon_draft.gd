class_name BoonDraft
extends CanvasLayer
## Resonance surge draft: three evolutions, pick one. Pauses the dive.

signal chosen(id: String)

var root: Control
var cards_box: HBoxContainer
var _choices: Array = []
var _picking := false
var _first_button: Button


func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	root = Control.new()
	root.size = get_viewport().get_visible_rect().size
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	get_viewport().size_changed.connect(func(): root.size = get_viewport().get_visible_rect().size)
	_build()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.008, 0.004, 0.022, 0.86)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	root.add_child(shade)

	var center := CenterContainer.new()
	UI.anchor_full(center)
	root.add_child(center)

	var panel := UI.panel(UI.VIOLET, 0.97)
	panel.custom_minimum_size = Vector2(1080, 0)
	center.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)

	var kicker := UI.label("RESONANCE SURGE  //  THE TRENCH RESHAPES YOU", 12, UI.VIOLET, UI.BODY_BOLD)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kicker)
	var title := UI.glow_title("EVOLUTION", 42, UI.VIOLET)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UI.body("Choose one system mutation. It is permanent for this dive and stacks with itself.", 17, Color(0.70, 0.78, 0.90))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub)
	v.add_child(UI.hsep(Color(UI.VIOLET.r, UI.VIOLET.g, UI.VIOLET.b, 0.35)))

	cards_box = UI.hbox(14)
	cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(cards_box)

	var foot := UI.label("1 / 2 / 3  SELECT   //   THE CHOICE CANNOT BE UNDONE", 12, Color(0.48, 0.56, 0.70), UI.BODY_BOLD)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)


func open(choices: Array) -> void:
	_choices = choices.duplicate()
	_picking = false
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_rebuild()
	if _first_button:
		_first_button.grab_focus.call_deferred()


func _rebuild() -> void:
	for c in cards_box.get_children():
		cards_box.remove_child(c)
		c.queue_free()
	_first_button = null
	for i in _choices.size():
		var card := _make_card(String(_choices[i]), i)
		cards_box.add_child(card)


func _make_card(id: String, index: int) -> Control:
	var def := GameState.boon_def(id)
	var accent := GameState.rarity_color(int(def.get("rarity", 1)))
	var level := GameState.boon_level(id)
	var max_level := int(def.get("max", 1))

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(330, 286)
	var sb := UI.stylebox(Color(0.018, 0.014, 0.045, 0.92), Color(accent.r, accent.g, accent.b, 0.55), 1, 5)
	sb.border_width_top = 3
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", sb)

	var v := UI.vbox(6)
	card.add_child(v)
	var rarity_name: String = ["COMMON", "COMMON", "UNCOMMON", "RARE"][clampi(int(def.get("rarity", 1)), 0, 3)]
	var top := UI.hbox(6)
	top.add_child(UI.label(rarity_name, 11, accent, UI.BODY_BOLD))
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(flex)
	top.add_child(UI.label("LV %d/%d" % [level, max_level], 11, Color(0.55, 0.62, 0.70), UI.BODY_BOLD))
	v.add_child(top)

	var name_label := UI.label(String(def.get("name", id)), 21, UI.WHITE, UI.BODY_BOLD)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_label)

	var desc := UI.body(String(def.get("desc", "")), 15, Color(0.68, 0.78, 0.84))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.custom_minimum_size = Vector2(290, 84)
	v.add_child(desc)

	var pips := UI.hbox(4)
	for i in max_level:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(24, 5)
		pip.color = accent if i < level else Color(0.12, 0.13, 0.20)
		pips.add_child(pip)
	v.add_child(pips)

	var take := UI.button("INSTALL  [%d]" % (index + 1), accent, 290, 42, 17)
	take.pressed.connect(func(): _choose(id))
	v.add_child(take)
	if _first_button == null:
		_first_button = take
	return card


func _choose(id: String) -> void:
	if _picking or not visible:
		return
	_picking = true
	AudioManager.play_sfx("upgrade", -2.0)
	visible = false
	chosen.emit(id)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _picking:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode
		var idx := -1
		match code:
			KEY_1, KEY_KP_1: idx = 0
			KEY_2, KEY_KP_2: idx = 1
			KEY_3, KEY_KP_3: idx = 2
		if idx >= 0 and idx < _choices.size():
			get_viewport().set_input_as_handled()
			_choose(String(_choices[idx]))
