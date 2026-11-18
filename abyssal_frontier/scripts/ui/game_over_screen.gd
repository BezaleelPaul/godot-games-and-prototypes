class_name GameOverScreen
extends CanvasLayer

signal retry_requested()
signal menu_requested()

var root: Control
var stats_label: Label
var reason_label: Label
var _retry_button: Button
var _head: Label


func _ready() -> void:
	layer = 45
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
	shade.color = Color(0.015, 0.005, 0.008, 0.90)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	root.add_child(shade)

	var center := CenterContainer.new()
	UI.anchor_full(center)
	root.add_child(center)
	var panel := UI.panel(UI.RED)
	panel.custom_minimum_size = Vector2(660, 0)
	center.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	var head := UI.label("HULL BREACH", 54, UI.RED, UI.TITLE_FONT)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	_head = head
	var sub := UI.label("NEREID SIGNAL LOST", 15, Color(0.75, 0.55, 0.55), UI.BODY_BOLD)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(UI.hsep(Color(0.6, 0.2, 0.2, 0.4)))
	reason_label = UI.body("The trench claims another hull. The salvage you recovered is still logged.", 18, Color(0.78, 0.72, 0.72))
	reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(reason_label)
	stats_label = UI.label("", 16, Color(0.68, 0.82, 0.84), UI.BODY_MEDIUM)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stats_label)
	v.add_child(UI.spacer(8))
	var row := UI.hbox(12)
	var retry := UI.button("RE-DIVE SECTOR", UI.CYAN, 260, 48)
	retry.pressed.connect(func(): retry_requested.emit())
	var menu := UI.button("RETURN TO SURFACE", UI.MUTED, 260, 48)
	menu.pressed.connect(func(): menu_requested.emit())
	row.add_child(retry)
	row.add_child(menu)
	_retry_button = retry
	var rc := CenterContainer.new()
	rc.add_child(row)
	v.add_child(rc)
	retry.grab_focus.call_deferred()


func show_result(depth: float, sector: String, kills: int, cargo: int, time_taken: float, cause := "", iron := false, tier := 0) -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	stats_label.text = "SECTOR  %s\nDEPTH  %d M\nKILLS  %d     SALVAGE  %d     RESONANCE  %d     TIME  %s" % [
		sector, int(depth), kills, cargo, tier, GameState.format_time(time_taken)
	]
	if cause != "":
		reason_label.text = cause
	if iron:
		_head.text = "IRON DIVE LOST"
		_retry_button.disabled = true
		_retry_button.text = "NO RETRY // IRON DIVE"
		var menu_button := _find_button("RETURN TO SURFACE")
		if menu_button:
			menu_button.grab_focus.call_deferred()
	else:
		_head.text = "HULL BREACH"
		_retry_button.disabled = false
		_retry_button.text = "RE-DIVE SECTOR"
		_retry_button.grab_focus.call_deferred()


func _find_button(text: String) -> Button:
	for c in root.find_children("*", "Button", true, false):
		var b := c as Button
		if b != null and b.text == text:
			return b
	return null
