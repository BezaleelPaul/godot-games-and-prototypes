class_name ArchivePanel
extends PanelContainer
## Story archive: recovered Halcyon black-box logs and ending record.

signal closed()


func _ready() -> void:
	custom_minimum_size = Vector2(980, 620)
	visible = false
	add_theme_stylebox_override("panel", UI.stylebox(UI.PANEL_BG, Color(UI.VIOLET.r, UI.VIOLET.g, UI.VIOLET.b, 0.5), 1, 6))
	_build()


func _build() -> void:
	var v := UI.vbox(10)
	add_child(v)
	var head := UI.hbox(12)
	head.add_child(UI.title("HALCYON ARCHIVE", 32, UI.VIOLET))
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(flex)
	var back := UI.small_button("BACK", UI.CYAN, 120)
	back.pressed.connect(_close)
	head.add_child(back)
	v.add_child(head)
	var sub := UI.label("RECOVERED BLACK BOX FRAGMENTS  //  NEREID CODEX  //  DIVE RECORD", 11, Color(0.52, 0.62, 0.72), UI.BODY_BOLD)
	v.add_child(sub)
	v.add_child(UI.hsep(UI.LINE))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.style_scrollbar(scroll, UI.VIOLET)
	v.add_child(scroll)
	var list := UI.vbox(10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	for i in GameState.STORY_LOGS.size():
		list.add_child(_log_entry(i))

	list.add_child(UI.hsep(UI.LINE))
	list.add_child(UI.label("NEREID CODEX  //  %d / %d ENTRIES" % [GameState.codex_count(), GameState.CODEX.size()], 16, UI.CYAN, UI.BODY_BOLD))
	list.add_child(UI.label("SCAN SPECIMENS, WRECKS AND FORMATIONS WITH R / D-PAD UP.", 11, Color(0.48, 0.60, 0.66), UI.BODY_BOLD))
	for id in GameState.CODEX.keys():
		list.add_child(_codex_entry(String(id)))

	list.add_child(UI.hsep(UI.LINE))
	list.add_child(UI.label("NAMED PLACES  //  %d DISCOVERED" % GameState.places_count(), 16, UI.AMBER, UI.BODY_BOLD))
	var places := GameState.places_list()
	if places.is_empty():
		list.add_child(UI.body("No named places charted yet. Approach a landmark to discover and name it.", 13, Color(0.45, 0.55, 0.60)))
	else:
		for p in places:
			list.add_child(_place_entry(p))

	var endings := UI.label("ENDINGS RECORDED  //  DAWN %d   SILENCE %d" % [
		GameState.ending_count("ignite"), GameState.ending_count("sever")
	], 12, UI.AMBER, UI.BODY_BOLD)
	v.add_child(endings)


func _log_entry(index: int) -> Control:
	var def: Dictionary = GameState.STORY_LOGS[index]
	var unlocked := GameState.log_unlocked(index)
	var card := PanelContainer.new()
	var accent := UI.VIOLET if unlocked else Color(0.28, 0.32, 0.38)
	card.add_theme_stylebox_override("panel", UI.stylebox(Color(0.015, 0.025, 0.045, 0.85), Color(accent.r, accent.g, accent.b, 0.32), 1, 4))
	var c := UI.vbox(4)
	card.add_child(c)
	var top := UI.hbox(8)
	top.add_child(UI.label(String(def["title"]), 15, accent, UI.BODY_BOLD))
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(flex)
	top.add_child(UI.label(String(def["speaker"]), 11, Color(0.52, 0.64, 0.72), UI.BODY_BOLD))
	c.add_child(top)
	var text := "ENCRYPTED FRAGMENT. ENTER SECTOR %02d TO RECOVER." % (index + 1)
	if unlocked:
		text = String(def["text"])
	var body := UI.body(text, 15, Color(0.66, 0.78, 0.82) if unlocked else Color(0.40, 0.46, 0.52))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(860, 0)
	c.add_child(body)
	return card


func _codex_entry(id: String) -> Control:
	var def: Dictionary = GameState.CODEX[id]
	var known := GameState.codex_known(id)
	var accent := UI.CYAN if known else Color(0.28, 0.32, 0.38)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.stylebox(Color(0.012, 0.022, 0.035, 0.85), Color(accent.r, accent.g, accent.b, 0.28), 1, 4))
	var c := UI.vbox(3)
	card.add_child(c)
	var top := UI.hbox(8)
	top.add_child(UI.label(String(def["title"]), 13, accent, UI.BODY_BOLD))
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(flex)
	top.add_child(UI.label("SCAN +%d RES" % int(def.get("res", 12.0)), 11, accent, UI.BODY_BOLD))
	c.add_child(top)
	var text: String = String(def["text"]) if known else "NOT YET SCANNED. APPROACH THE SPECIMEN AND PRESS R / D-PAD UP."
	var body := UI.body(text, 13, Color(0.66, 0.78, 0.82) if known else Color(0.40, 0.46, 0.52))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(860, 0)
	c.add_child(body)
	return card


func _place_entry(p: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.stylebox(Color(0.015, 0.022, 0.03, 0.85), Color(UI.AMBER.r, UI.AMBER.g, UI.AMBER.b, 0.28), 1, 4))
	var row := UI.hbox(10)
	card.add_child(row)
	row.add_child(UI.label(String(p.get("name", "UNNAMED")), 14, UI.AMBER, UI.BODY_BOLD))
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flex)
	row.add_child(UI.label("SECTOR %02d  //  %s" % [int(p.get("sector", 0)) + 1, String(p.get("style", "")).to_upper()], 11, Color(0.50, 0.62, 0.66), UI.BODY_BOLD))
	return card


func open() -> void:
	visible = true
	move_to_front()


func _close() -> void:
	visible = false
	AudioManager.play_sfx("click", -8.0)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
