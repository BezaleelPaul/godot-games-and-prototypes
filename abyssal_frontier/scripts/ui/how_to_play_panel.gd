class_name HowToPlayPanel
extends PanelContainer

signal closed()


func _ready() -> void:
	custom_minimum_size = Vector2(980, 640)
	visible = false
	add_theme_stylebox_override("panel", UI.stylebox(UI.PANEL_BG, Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.55), 1, 6))

	var root := UI.vbox(10)
	add_child(root)

	var head := UI.hbox(12)
	head.add_child(UI.title("FIELD MANUAL", 32, UI.CYAN))
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(flex)
	var back := UI.small_button("BACK", UI.CYAN, 120)
	back.pressed.connect(_close)
	head.add_child(back)
	root.add_child(head)
	root.add_child(UI.hsep(UI.LINE))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var columns := UI.hbox(36)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(columns)

	var left := UI.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	left.add_child(UI.label("MISSION", 18, UI.AMBER, UI.BODY_BOLD))
	left.add_child(_para("The research vessel Halcyon has detected a signal beneath the Meridian Trench. Pilot the submersible NEREID to the bottom, recover the resonance shards sealing each sector, and ignite the Abyssal Beacon at 5,000 metres."))
	left.add_child(UI.spacer(4))
	left.add_child(UI.label("CONTROLS", 18, UI.AMBER, UI.BODY_BOLD))
	for row in [
		["WASD / L-STICK", "Pilot the submersible"],
		["MOUSE / R-STICK", "Aim torpedoes"],
		["SPACE / LMB / RB", "Fire torpedo"],
		["SHIFT / A", "Emergency boost"],
		["Q / X", "Sonar ping"],
		["F / B", "Toggle floodlights"],
		["E / Y", "Interact / dock"],
		["ESC / START", "Pause"],
	]:
		left.add_child(UI.control_row(row[0], row[1]))

	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	right.add_child(UI.label("SURVIVAL SYSTEMS", 18, UI.AMBER, UI.BODY_BOLD))
	right.add_child(_system("HULL", "Your only life. Impacts from predators, vents and the Leviathan tear it open. Repair kits restore 30 hull.", UI.CYAN))
	right.add_child(_system("OXYGEN", "Bleeds constantly. When it reaches zero, your hull begins to fail. O2 canisters and dive stations refill it.", UI.GREEN))
	right.add_child(_system("POWER", "Floodlights, boost, sonar and torpedoes draw from the reactor. It trickles back when idle; cells refill it.", UI.AMBER))
	right.add_child(_system("SONAR", "Reveals the layout around you and marks living things on the minimap for eight seconds. Predators are drawn to light, so dark running is safer.", UI.VIOLET))
	right.add_child(_system("SALVAGE", "Destroy ore nodes and predators for ferrite, crystal and bio-gel. Spend it at dive stations to upgrade NEREID between sectors.", UI.WHITE))
	right.add_child(_system("THE LEVIATHAN", "Something enormous guards the Core. Watch for the red telegraph, boost clear of its charge, and strike the exposed flank.", UI.RED))


func _system(heading: String, text: String, accent: Color) -> VBoxContainer:
	var v := UI.vbox(2)
	var l := UI.label(heading, 16, accent, UI.BODY_BOLD)
	v.add_child(l)
	var p := _para(text, 15)
	v.add_child(p)
	v.add_child(UI.spacer(2))
	return v


func _para(text: String, font_size := 16) -> Label:
	var l := UI.body(text, font_size, Color(0.64, 0.78, 0.80))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(340, 0)
	return l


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
