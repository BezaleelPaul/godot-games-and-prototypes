class_name PauseMenu
extends CanvasLayer

signal resume_requested()
signal restart_requested()
signal menu_requested()

var world = null
var root: Control
var _settings: SettingsPanel
var _help: HowToPlayPanel
var _settings_host: Control
var _help_host: Control
var _summary: Label
var _restart_button: Button


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	root = Control.new()
	root.size = get_viewport().get_visible_rect().size
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	get_viewport().size_changed.connect(func(): root.size = get_viewport().get_visible_rect().size)
	_build()


func bind(world_ref) -> void:
	world = world_ref


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.008, 0.014, 0.82)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	root.add_child(shade)

	var center := CenterContainer.new()
	UI.anchor_full(center)
	root.add_child(center)
	var panel := UI.panel(UI.CYAN)
	panel.custom_minimum_size = Vector2(480, 0)
	center.add_child(panel)
	var v := UI.vbox(8)
	panel.add_child(v)
	v.add_child(UI.title("DIVE PAUSED", 30, UI.CYAN))
	v.add_child(UI.label("NEREID SYSTEMS STANDBY", 12, Color(0.55, 0.75, 0.77), UI.BODY_BOLD))
	v.add_child(UI.hsep(UI.LINE))
	_summary = UI.label("", 14, Color(0.62, 0.78, 0.80), UI.BODY_MEDIUM)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_summary)
	v.add_child(UI.spacer(4))

	var resume := UI.button("RESUME DIVE", UI.CYAN, 400, 46)
	resume.pressed.connect(func(): resume_requested.emit())
	v.add_child(resume)
	var settings := UI.button("SYSTEM CONFIG", UI.CYAN_DIM, 400, 40, 18)
	settings.pressed.connect(_open_settings)
	v.add_child(settings)
	var controls := UI.button("FIELD MANUAL", UI.CYAN_DIM, 400, 40, 18)
	controls.pressed.connect(_open_help)
	v.add_child(controls)
	var restart := UI.button("RESTART SECTOR", UI.AMBER, 400, 40, 18)
	restart.pressed.connect(func(): restart_requested.emit())
	v.add_child(restart)
	_restart_button = restart
	var menu := UI.button("SAVE & RETURN TO SURFACE", UI.MUTED, 400, 40, 18)
	menu.pressed.connect(func(): menu_requested.emit())
	v.add_child(menu)
	v.add_child(UI.spacer(2))
	var note := UI.label("ESC  //  RESUME", 11, Color(0.4, 0.58, 0.60), UI.BODY_BOLD)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(note)

	_settings = SettingsPanel.new()
	_settings.closed.connect(func():
		_settings_host.visible = false
		_focus_resume.call_deferred()
	)
	_settings_host = _make_host(_settings)
	_help = HowToPlayPanel.new()
	_help.closed.connect(func():
		_help_host.visible = false
		_focus_resume.call_deferred()
	)
	_help_host = _make_host(_help)


func _make_host(panel: Control) -> Control:
	var host := Control.new()
	UI.anchor_full(host)
	host.visible = false
	root.add_child(host)
	var shade := ColorRect.new()
	shade.color = Color(0, 0.008, 0.012, 0.88)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	host.add_child(shade)
	var center := CenterContainer.new()
	UI.anchor_full(center)
	host.add_child(center)
	center.add_child(panel)
	return host


func open() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var depth := "---"
	var sector := "---"
	if world:
		depth = "%d M" % int(world.current_depth)
		sector = String(world.info.get("name", ""))
	_summary.text = "SECTOR  %s\nDEPTH  %s\nCARGO  %d\nSURGE  %02d     EVOLUTIONS  %d\nTIME  %s" % [
		sector, depth, GameState.total_cargo(), GameState.tier(), GameState.boon_total(),
		GameState.format_time(float(GameState.run.get("stats", {}).get("time", 0.0)))
	]
	if GameState.is_iron_dive():
		_restart_button.disabled = true
		_restart_button.text = "RESTART LOCKED // IRON DIVE"
	else:
		_restart_button.disabled = false
		_restart_button.text = "RESTART SECTOR"
	_settings_host.visible = false
	_help_host.visible = false
	var first := _find_button()
	if first:
		first.grab_focus()


func _find_button() -> Button:
	for c in root.get_children():
		if c is CenterContainer:
			var found := _find_button_recursive(c)
			if found:
				return found
	return null


func _find_button_recursive(n: Node) -> Button:
	for c in n.get_children():
		if c is Button and c.text == "RESUME DIVE":
			return c
		var f := _find_button_recursive(c)
		if f:
			return f
	return null


func _focus_resume() -> void:
	var b := _find_button()
	if b:
		b.grab_focus()


func _open_settings() -> void:
	_settings_host.visible = true
	_settings.open()


func _open_help() -> void:
	_help_host.visible = true
	_help.open()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _settings_host.visible:
			_settings._close()
		elif _help_host.visible:
			_help._close()
		else:
			resume_requested.emit()
