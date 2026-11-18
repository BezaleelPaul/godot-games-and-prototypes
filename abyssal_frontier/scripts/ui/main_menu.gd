extends Control
## Main menu: title, run management, settings, field manual.

var _settings: SettingsPanel
var _help: HowToPlayPanel
var _briefing: DiveBriefing
var _archive: ArchivePanel
var _settings_host: Control
var _help_host: Control
var _briefing_host: Control
var _archive_host: Control
var _confirm_layer: Control
var _confirm_cancel: Button
var _continue_button: Button
var _new_button: Button
var _save_note: Label
var _glow: Label
var _signal_label: Label
var _confirm_action := "dive"


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioManager.play_music("menu", 1.2)
	AudioManager.stop_ambience(0.8)
	_build()
	_animate()
	if OS.is_debug_build() and "--autostart" in OS.get_cmdline_user_args():
		_launch_new.call_deferred()


func _build() -> void:
	var bg := AbyssBackground.new()
	UI.anchor_full(bg)
	add_child(bg)

	var decor := FrameDecor.new()
	UI.anchor_full(decor)
	add_child(decor)

	var outer := MarginContainer.new()
	UI.anchor_full(outer)
	outer.add_theme_constant_override("margin_left", 92)
	outer.add_theme_constant_override("margin_top", 64)
	outer.add_theme_constant_override("margin_right", 92)
	outer.add_theme_constant_override("margin_bottom", 52)
	add_child(outer)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	outer.add_child(row)

	var left := UI.vbox(0, BoxContainer.ALIGNMENT_CENTER)
	left.custom_minimum_size = Vector2(470, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(left)

	var kicker := UI.label("MERIDIAN TRENCH  //  DIVE LOG 07", 15, UI.AMBER, UI.BODY_BOLD)
	kicker.add_theme_constant_override("outline_size", 4)
	kicker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	left.add_child(kicker)
	left.add_child(UI.spacer(10))

	var title_a := UI.glow_title("ABYSSAL", 76, Color(0.55, 1.0, 0.98))
	left.add_child(title_a)
	var title_b := UI.title("FRONTIER", 76, UI.WHITE)
	left.add_child(title_b)
	_glow = title_a

	left.add_child(UI.spacer(12))
	var line := ColorRect.new()
	line.color = UI.AMBER
	line.custom_minimum_size = Vector2(300, 2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(line)
	left.add_child(UI.spacer(14))
	var tag := UI.body("Descend 8,000 metres. Survive nine biomes.\nDecide what the trench becomes.", 20, Color(0.58, 0.78, 0.80))
	tag.add_theme_constant_override("line_spacing", 4)
	left.add_child(tag)
	left.add_child(UI.spacer(30))

	var new_btn := UI.button("NEW DIVE", UI.CYAN, 320, 50)
	new_btn.pressed.connect(_on_new_dive)
	left.add_child(new_btn)
	_new_button = new_btn
	var open_btn := UI.button("OPEN MAP  //  FREE DIVE", UI.AMBER, 320, 44, 19)
	open_btn.pressed.connect(_on_open_map)
	left.add_child(open_btn)

	_continue_button = UI.button("CONTINUE DIVE", UI.AMBER, 320, 44, 19)
	_continue_button.pressed.connect(_on_continue)
	left.add_child(_continue_button)
	_save_note = UI.label("", 14, Color(0.45, 0.60, 0.63), UI.BODY_FONT)
	left.add_child(_save_note)
	left.add_child(UI.spacer(10))

	var help_btn := UI.button("FIELD MANUAL", UI.CYAN_DIM, 320, 38, 17)
	help_btn.pressed.connect(_on_help)
	left.add_child(help_btn)
	var archive_btn := UI.button("HALCYON ARCHIVE", UI.VIOLET, 320, 38, 17)
	archive_btn.pressed.connect(_on_archive)
	left.add_child(archive_btn)
	var set_btn := UI.button("SYSTEM CONFIG", UI.CYAN_DIM, 320, 38, 17)
	set_btn.pressed.connect(_on_settings)
	left.add_child(set_btn)
	var quit_btn := UI.button("QUIT TO DESKTOP", UI.MUTED, 320, 38, 17)
	quit_btn.pressed.connect(_quit_game)
	left.add_child(quit_btn)
	left.add_child(UI.spacer(12))

	var stats := UI.label(_meta_line(), 15, Color(0.44, 0.63, 0.66), UI.BODY_MEDIUM)
	left.add_child(stats)
	new_btn.grab_focus()

	var filler := Control.new()
	filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(filler)

	# Lower-right status block.
	var stack := UI.vbox(6)
	stack.size_flags_vertical = Control.SIZE_SHRINK_END
	stack.custom_minimum_size = Vector2(290, 0)
	row.add_child(stack)
	_signal_label = UI.label("● SIGNAL SOURCE // 8,000 M", 14, UI.RED, UI.BODY_BOLD)
	_signal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stack.add_child(_signal_label)
	var version := UI.label("NEREID CLASS SUBMERSIBLE\nBUILD 1.2.0 // GODOT 4.7", 13, Color(0.35, 0.50, 0.53), UI.BODY_FONT)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.add_theme_constant_override("line_spacing", 2)
	stack.add_child(version)

	_settings = SettingsPanel.new()
	_settings.closed.connect(_on_overlay_closed)
	_settings_host = _make_overlay_host(_settings)

	_help = HowToPlayPanel.new()
	_help.closed.connect(_on_overlay_closed)
	_help_host = _make_overlay_host(_help)

	_briefing = DiveBriefing.new()
	_briefing.begin_requested.connect(_on_briefing_begin)
	_briefing.cancelled.connect(_on_overlay_closed)
	_briefing_host = _make_overlay_host(_briefing)

	_archive = ArchivePanel.new()
	_archive.closed.connect(_on_overlay_closed)
	_archive_host = _make_overlay_host(_archive)

	_build_confirm()
	_refresh_save_state()


func _make_overlay_host(panel: Control) -> Control:
	var host := Control.new()
	UI.anchor_full(host)
	host.visible = false
	add_child(host)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.012, 0.02, 0.80)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	host.add_child(shade)
	var center := CenterContainer.new()
	UI.anchor_full(center)
	host.add_child(center)
	center.add_child(panel)
	return host



func _meta_line() -> String:
	var r := "BEST DEPTH %s M   //   DIVES %d   //   KILLS %d   //   SURGE %02d   //   VICTORIES %d" % [
		_thousands(float(GameState.meta.get("best_depth", 0))),
		int(GameState.meta.get("runs", 0)),
		int(GameState.meta.get("kills", 0)),
		int(GameState.meta.get("best_tier", 0)),
		int(GameState.meta.get("victories", 0)),
	]
	return r


func _thousands(v: float) -> String:
	var s := str(int(v))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out


func _refresh_save_state() -> void:
	var has := GameState.has_save()
	_continue_button.disabled = not has
	if has:
		var data: Variant = GameState._read_json(GameState.save_path)
		if data is Dictionary:
			if String(data.get("mode", "dive")) == "open":
				_continue_button.text = "CONTINUE  //  FREE DIVE"
				_save_note.text = "THE OPEN TRENCH  —  %s M  //  FREE EXPLORATION" % _thousands(float(data.get("stats", {}).get("depth", 0.0)))
			else:
				var idx := clampi(int(data.get("sector", 0)), 0, GameState.SECTORS.size() - 1)
				var sector: Dictionary = GameState.SECTORS[idx]
				_continue_button.text = "CONTINUE  //  %s" % sector["code"]
				var contract := GameState.contract_def(String(data.get("contract", "standard")))
				var iron_note := "  //  IRON" if bool(data.get("iron", false)) else ""
				_save_note.text = "%s  —  %s M  //  %s%s" % [sector["name"], _thousands(float(data.get("stats", {}).get("depth", sector["depth_start"]))), String(contract.get("name", "STANDARD DESCENT")), iron_note]
		else:
			_continue_button.text = "CONTINUE DIVE"
			_save_note.text = "A dive is in progress."
	else:
		_continue_button.text = "NO DIVE ON RECORD"
		_save_note.text = "Start a new dive to begin."


func _animate() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(_glow, "modulate", Color(1, 1, 1, 0.82), 2.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_glow, "modulate", Color(1, 1, 1, 1.0), 2.2).set_trans(Tween.TRANS_SINE)
	var tw2 := create_tween().set_loops()
	tw2.tween_property(_signal_label, "modulate:a", 0.35, 0.9)
	tw2.tween_property(_signal_label, "modulate:a", 1.0, 0.9)


func _on_new_dive() -> void:
	_confirm_action = "dive"
	if GameState.has_save():
		_confirm_layer.visible = true
		AudioManager.play_sfx("click", -2.0)
		if _confirm_cancel:
			_confirm_cancel.grab_focus.call_deferred()
	else:
		_open_briefing()


func _on_open_map() -> void:
	_confirm_action = "open"
	if GameState.has_save():
		_confirm_layer.visible = true
		AudioManager.play_sfx("click", -2.0)
		if _confirm_cancel:
			_confirm_cancel.grab_focus.call_deferred()
	else:
		_launch_open()


func _launch_open() -> void:
	AudioManager.play_sfx("dive", -2.0)
	GameState.start_open_map()
	Fader.go_to("res://scenes/World.tscn")


func _open_briefing() -> void:
	_briefing_host.visible = true
	_briefing.open()


func _quit_game() -> void:
	AudioManager.stop_music(0.15)
	AudioManager.stop_ambience(0.15)
	GameState.save_meta()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()


func _launch_new() -> void:
	AudioManager.play_sfx("dive", -2.0)
	_begin_dive("standard", false)


func _on_briefing_begin(contract_id: String, iron: bool) -> void:
	AudioManager.play_sfx("dive", -2.0)
	_begin_dive(contract_id, iron)


func _begin_dive(contract_id: String, iron: bool) -> void:
	GameState.start_new_run(contract_id, iron)
	Fader.go_to("res://scenes/World.tscn")


func _on_archive() -> void:
	_archive_host.visible = true
	_archive.open()


func _on_continue() -> void:
	if not GameState.has_save():
		AudioManager.play_sfx("deny", -4.0)
		return
	if GameState.load_run():
		AudioManager.play_sfx("dive", -2.0)
		Fader.go_to("res://scenes/World.tscn")
	else:
		AudioManager.play_sfx("deny", -4.0)


func _on_settings() -> void:
	_settings_host.visible = true
	_settings.open()


func _on_help() -> void:
	_help_host.visible = true
	_help.open()


func _on_overlay_closed() -> void:
	_settings_host.visible = false
	_help_host.visible = false
	_briefing_host.visible = false
	_archive_host.visible = false
	if _new_button:
		_new_button.grab_focus.call_deferred()


func _build_confirm() -> void:
	_confirm_layer = Control.new()
	UI.anchor_full(_confirm_layer)
	_confirm_layer.visible = false
	add_child(_confirm_layer)

	var shade := ColorRect.new()
	shade.color = Color(0, 0.01, 0.02, 0.82)
	UI.anchor_full(shade)
	_confirm_layer.add_child(shade)

	var center := CenterContainer.new()
	UI.anchor_full(center)
	_confirm_layer.add_child(center)
	var panel := UI.panel(UI.RED)
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var v := UI.vbox(12)
	panel.add_child(v)
	v.add_child(UI.title("ABANDON CURRENT DIVE?", 24, UI.RED))
	var warn := UI.body("A dive is already in progress. Starting a new one will erase that run's salvage, upgrades and progress. This cannot be undone.", 18, Color(0.75, 0.83, 0.84))
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.custom_minimum_size = Vector2(500, 0)
	v.add_child(warn)
	v.add_child(UI.spacer(6))
	var row := UI.hbox(12)
	var cancel := UI.button("CANCEL", UI.MUTED, 190, 44, 18)
	cancel.pressed.connect(func():
		_confirm_layer.visible = false
		AudioManager.play_sfx("click", -8.0)
	)
	var go := UI.button("ABANDON & DIVE", UI.RED, 260, 44, 18)
	go.pressed.connect(func():
		_confirm_layer.visible = false
		if _confirm_action == "open":
			_launch_open()
		else:
			_open_briefing()
	)
	row.add_child(cancel)
	row.add_child(go)
	v.add_child(row)
	_confirm_cancel = cancel
	cancel.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _confirm_layer and _confirm_layer.visible:
			_confirm_layer.visible = false
			get_viewport().set_input_as_handled()
		elif _briefing_host and _briefing_host.visible:
			_briefing_host.visible = false
			get_viewport().set_input_as_handled()
		elif _archive_host and _archive_host.visible:
			_archive._close()
			get_viewport().set_input_as_handled()
		elif _settings.visible:
			_settings._close()
			get_viewport().set_input_as_handled()
		elif _help.visible:
			_help._close()
			get_viewport().set_input_as_handled()
