class_name DiveBriefing
extends PanelContainer
## Pre-dive briefing: story context, contract selection and iron-dive opt-in.

signal begin_requested(contract_id: String, iron: bool)
signal cancelled()

var _cards_box: HBoxContainer
var _cards: Dictionary = {}
var _selected := "standard"
var _iron := false
var _iron_button: Button
var _begin_button: Button
var _choices: Array = []


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(1120, 0)
	add_theme_stylebox_override("panel", UI.stylebox(Color(UI.PANEL_BG.r, UI.PANEL_BG.g, UI.PANEL_BG.b, 0.97), Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.55), 1, 6))
	_build()


func _build() -> void:
	var v := UI.vbox(8)
	add_child(v)

	var head := UI.hbox(14)
	head.add_child(UI.title("DESCENT BRIEFING", 32, UI.CYAN))
	var hf := Control.new()
	hf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hf)
	head.add_child(UI.label("MERIDIAN INSTITUTE // NEREID", 13, UI.AMBER, UI.BODY_BOLD))
	v.add_child(head)
	v.add_child(UI.hsep(UI.LINE))

	var story := UI.body("Thirty-one years ago the research vessel HALCYON vanished in the Meridian Trench. Its black box is still transmitting. You pilot NEREID, carrying the uploaded mind of Dr. Imara Vale — the Halcyon's chief scientist. Recover the resonance shards, descend through nine biomes to the Abyssal Core, and decide what the trench is allowed to become.", 16, Color(0.66, 0.82, 0.84))
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(story)

	var rule := UI.hbox(10)
	rule.add_child(UI.label("RESONANCE", 13, UI.VIOLET, UI.BODY_BOLD))
	var rule_text := UI.body("Every kill, shard and ore node feeds resonance. Each surge drafts one permanent evolution. Stack them into a build.", 14, Color(0.56, 0.68, 0.76))
	rule_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.add_child(rule_text)
	v.add_child(rule)
	v.add_child(UI.hsep(Color(UI.LINE.r, UI.LINE.g, UI.LINE.b, 0.25)))

	v.add_child(UI.label("SELECT A DESCENT CONTRACT", 13, UI.AMBER, UI.BODY_BOLD))
	_cards_box = UI.hbox(12)
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_cards_box)

	var foot := UI.hbox(12)
	var back := UI.small_button("CANCEL", UI.MUTED, 150)
	back.pressed.connect(func(): cancelled.emit())
	foot.add_child(back)
	_iron_button = UI.small_button("IRON DIVE: OFF", UI.RED, 210)
	_iron_button.pressed.connect(_toggle_iron)
	foot.add_child(_iron_button)
	var ff := Control.new()
	ff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(ff)
	_begin_button = UI.button("BEGIN DESCENT", UI.CYAN, 300, 46, 19)
	_begin_button.pressed.connect(_begin)
	foot.add_child(_begin_button)
	v.add_child(foot)

	var note := UI.label("IRON DIVE: one hull, no sector retries. +25% resonance and a permanent record.", 11, Color(0.48, 0.58, 0.64), UI.BODY_BOLD)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)


func open() -> void:
	visible = true
	_iron = false
	_refresh_iron()
	_roll_contracts()
	_rebuild_cards()
	_begin_button.grab_focus.call_deferred()


func _roll_contracts() -> void:
	var others: Array = []
	for c in GameState.CONTRACTS:
		if c["id"] != "standard":
			others.append(c)
	others.shuffle()
	_choices = [GameState.contract_def("standard")]
	for i in mini(2, others.size()):
		_choices.append(others[i])
	_selected = "standard"


func _rebuild_cards() -> void:
	for c in _cards_box.get_children():
		_cards_box.remove_child(c)
		c.queue_free()
	_cards.clear()
	for c in _choices:
		var card := _make_card(c)
		_cards[String(c["id"])] = card
		_cards_box.add_child(card)
	_refresh_cards()


func _make_card(c: Dictionary) -> Control:
	var id := String(c["id"])
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(334, 200)
	var v := UI.vbox(5)
	card.add_child(v)
	var top := UI.hbox(6)
	top.add_child(UI.label(String(c.get("tag", "")), 10, UI.AMBER, UI.BODY_BOLD))
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(flex)
	top.add_child(UI.label("SELECT", 10, Color(0.5, 0.62, 0.68), UI.BODY_BOLD))
	v.add_child(top)
	var name_label := UI.label(String(c["name"]), 19, UI.WHITE, UI.BODY_BOLD)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_label)
	var desc := UI.body(String(c.get("desc", "")), 14, Color(0.65, 0.76, 0.80))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var pick := UI.small_button("CHOOSE", UI.CYAN, 290)
	pick.pressed.connect(func():
		_selected = id
		_refresh_cards()
		AudioManager.play_sfx("click", -6.0)
	)
	v.add_child(pick)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_selected = id
			_refresh_cards()
	)
	return card


func _refresh_cards() -> void:
	for id in _cards:
		var card: PanelContainer = _cards[id]
		if card == null or not is_instance_valid(card):
			continue
		var accent := UI.CYAN if id == _selected else Color(0.35, 0.44, 0.48)
		var bg := Color(0.03, 0.10, 0.12, 0.95) if id == _selected else Color(0.012, 0.04, 0.05, 0.72)
		card.add_theme_stylebox_override("panel", UI.stylebox(bg, Color(accent.r, accent.g, accent.b, 0.75 if id == _selected else 0.25), 2 if id == _selected else 1, 4))


func _toggle_iron() -> void:
	_iron = not _iron
	_refresh_iron()


func _refresh_iron() -> void:
	_iron_button.text = "IRON DIVE: " + ("ON" if _iron else "OFF")
	var accent := UI.RED if _iron else UI.MUTED
	_iron_button.add_theme_color_override("font_color", accent)


func _begin() -> void:
	visible = false
	begin_requested.emit(_selected, _iron)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		visible = false
		cancelled.emit()
