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
var _continue_button: MenuRow
var _new_button: MenuRow
var _save_note: Label
var _glow: Label
var _signal_label: Label
var _confirm_action := "dive"
## 3D is the game; the 2D prototype only appears with `-- --2d`.
var _legacy_2d := false


func _ready() -> void:
	_legacy_2d = "--2d" in OS.get_cmdline_user_args()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioManager.play_music("menu", 1.2)
	AudioManager.stop_ambience(0.8)
	_build()
	_animate()
	if OS.is_debug_build() and "--autostart" in OS.get_cmdline_user_args():
		_launch_new.call_deferred()
	elif "--3d" in OS.get_cmdline_user_args():
		_on_3d_dive.call_deferred()


func _build() -> void:
	var bg := AbyssBackground.new()
	UI.anchor_full(bg)
	add_child(bg)

	var decor := FrameDecor.new()
	UI.anchor_full(decor)
	add_child(decor)

	var outer := MarginContainer.new()
	UI.anchor_full(outer)
	outer.add_theme_constant_override("margin_left", 96)
	outer.add_theme_constant_override("margin_top", 54)
	outer.add_theme_constant_override("margin_right", 72)
	outer.add_theme_constant_override("margin_bottom", 40)
	add_child(outer)

	var col := UI.vbox(0)
	outer.add_child(col)

	# Top instrument strip.
	var top := UI.hbox(16)
	top.add_child(UI.micro("MERIDIAN TRENCH  //  DIVE LOG 07", UI.AMBER, 11))
	var top_flex := Control.new()
	top_flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_flex)
	_signal_label = UI.micro("● SIGNAL SOURCE  //  8,000 M", UI.RED, 11)
	top.add_child(_signal_label)
	col.add_child(top)

	col.add_child(UI.spacer(28))

	# Title block.
	var title_a := UI.glow_title("ABYSSAL", 72, Color(0.55, 1.0, 0.98))
	col.add_child(title_a)
	col.add_child(UI.title("FRONTIER", 72, UI.WHITE))
	_glow = title_a
	col.add_child(UI.spacer(12))
	var rule := ColorRect.new()
	rule.color = UI.AMBER
	rule.custom_minimum_size = Vector2(360, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)
	col.add_child(UI.spacer(16))
	var tag := UI.body("Descend 8,000 metres. Survive nine biomes.\nDecide what the trench becomes.", 19, Color(0.60, 0.79, 0.81))
	tag.add_theme_constant_override("line_spacing", 6)
	col.add_child(tag)

	col.add_child(UI.spacer(26))

	# Primary actions: one row each, index and status on the same line.
	var menu := UI.vbox(0)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_new_button = MenuRow.new().setup("01", "NEW DIVE",
		"STANDARD DESCENT" if _legacy_2d else "9 SECTORS  //  8,000 M", UI.CYAN)
	_new_button.pressed.connect(_on_new_dive)
	menu.add_child(_new_button)

	# F2 always jumps straight into the trench.
	var sc := Shortcut.new()
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F2
	sc.events = [ev]
	_new_button.shortcut = sc

	if _legacy_2d:
		_continue_button = MenuRow.new().setup("02", "CONTINUE DIVE", "", UI.AMBER)
		_continue_button.pressed.connect(_on_continue)
		menu.add_child(_continue_button)

		var open_row: MenuRow = MenuRow.new().setup("03", "OPEN MAP", "FREE DIVE", UI.CYAN)
		open_row.pressed.connect(_on_open_map)
		menu.add_child(open_row)

		var archive_row: MenuRow = MenuRow.new().setup("04", "HALCYON ARCHIVE", "19 ENTRIES", UI.VIOLET)
		archive_row.pressed.connect(_on_archive)
		menu.add_child(archive_row)

		menu.add_child(UI.spacer(8))
		var band := HBoxContainer.new()
		band.add_theme_constant_override("separation", 10)
		var band_rule := ColorRect.new()
		band_rule.color = UI.AMBER
		band_rule.custom_minimum_size = Vector2(2, 14)
		band_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		band.add_child(band_rule)
		band.add_child(UI.micro("3D PROTOTYPE  ·  EXPERIMENTAL", UI.AMBER, 10))
		menu.add_child(band)

		var dive3d_row: MenuRow = MenuRow.new().setup("05", "3D DIVE", "TRENCH PROTOTYPE", UI.AMBER)
		dive3d_row.pressed.connect(_on_3d_dive)
		menu.add_child(dive3d_row)

	col.add_child(menu)

	_save_note = UI.micro("", Color(0.44, 0.62, 0.65), 10)
	col.add_child(UI.spacer(8))
	col.add_child(_save_note)

	col.add_child(UI.spacer(18))

	# Secondary actions, deliberately quieter.
	var secondary := UI.hbox(2)
	secondary.add_child(UI.spacer_x(44))
	for entry in [["FIELD MANUAL", _on_help, UI.CYAN_DIM],
			["SYSTEM CONFIG", _on_settings, UI.CYAN_DIM],
			["QUIT", _quit_game, UI.MUTED]]:
		var b := UI.button(entry[0], entry[2], 178, 34, 15)
		b.pressed.connect(entry[1])
		secondary.add_child(b)
	col.add_child(secondary)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grow)

	# Bottom strip: lifetime telemetry and build.
	var bottom := UI.hbox(16)
	bottom.add_child(UI.micro(_meta_line(), Color(0.42, 0.60, 0.63), 10))
	var bflex := Control.new()
	bflex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(bflex)
	var build_label := UI.micro("NEREID CLASS  //  BUILD 1.2.0", Color(0.34, 0.50, 0.53), 10)
	build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(build_label)
	col.add_child(bottom)

	_new_button.grab_focus()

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
	shade.color = Color(0.0, 0.010, 0.016, 0.90)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	host.add_child(shade)
	var center := CenterContainer.new()
	UI.anchor_full(center)
	host.add_child(center)
	center.add_child(panel)
	return host



func _meta_line() -> String:
	if not _legacy_2d:
		return "BEST DEPTH %s M   //   DIVES %d   //   KILLS %d   //   SECTORS %d" % [
			_thousands(float(GameState.meta.get("3d_best_depth", 0))),
			int(GameState.meta.get("3d_runs", 0)),
			int(GameState.meta.get("3d_kills", 0)),
			int(GameState.meta.get("3d_sectors", 0)),
		]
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
	if _continue_button == null:
		# The 3D run persists telemetry, not a checkpoint; the bottom strip
		# already carries it, so this line just explains the entry point.
		_save_note.text = "PRESS ENTER OR F2  ·  DIVE START IMMEDIATELY"
		return
	var has := GameState.has_save()
	_continue_button.disabled = not has
	if has:
		var data: Variant = GameState._read_json(GameState.save_path)
		if data is Dictionary:
			if String(data.get("mode", "dive")) == "open":
				_continue_button.sub_text = "FREE DIVE"
				_save_note.text = ("THE OPEN TRENCH  ·  %s M  ·  FREE EXPLORATION" % _thousands(float(data.get("stats", {}).get("depth", 0.0)))).to_upper()
			else:
				var idx := clampi(int(data.get("sector", 0)), 0, GameState.SECTORS.size() - 1)
				var sector: Dictionary = GameState.SECTORS[idx]
				_continue_button.sub_text = String(sector["code"])
				var contract := GameState.contract_def(String(data.get("contract", "standard")))
				var iron_note := "  ·  IRON" if bool(data.get("iron", false)) else ""
				_save_note.text = ("%s  ·  %s M  ·  %s%s" % [sector["name"], _thousands(float(data.get("stats", {}).get("depth", sector["depth_start"]))), String(contract.get("name", "STANDARD DESCENT")), iron_note]).to_upper()
		else:
			_continue_button.sub_text = ""
			_save_note.text = "A DIVE IS IN PROGRESS."
	else:
		_continue_button.sub_text = "NO RECORD"
		_save_note.text = "START A NEW DIVE TO BEGIN."
	_continue_button.queue_redraw()


func _animate() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(_glow, "modulate", Color(1, 1, 1, 0.82), 2.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_glow, "modulate", Color(1, 1, 1, 1.0), 2.2).set_trans(Tween.TRANS_SINE)
	var tw2 := create_tween().set_loops()
	tw2.tween_property(_signal_label, "modulate:a", 0.35, 0.9)
	tw2.tween_property(_signal_label, "modulate:a", 1.0, 0.9)


func _on_3d_dive() -> void:
	AudioManager.play_sfx("dive", -2.0)
	Fader.go_to("res://scenes3d/Dive3D.tscn")


func _on_new_dive() -> void:
	if not _legacy_2d:
		_on_3d_dive()
		return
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
	shade.color = Color(0, 0.008, 0.014, 0.90)
	UI.anchor_full(shade)
	_confirm_layer.add_child(shade)

	var center := CenterContainer.new()
	UI.anchor_full(center)
	_confirm_layer.add_child(center)
	var panel := UI.panel(UI.RED)
	panel.custom_minimum_size = Vector2(600, 0)
	center.add_child(panel)

	var v := UI.vbox(14)
	panel.add_child(v)
	v.add_child(UI.micro("CONFIRM ACTION", UI.RED, 10))
	v.add_child(UI.title("ABANDON CURRENT DIVE?", 20, UI.RED))
	var warn := UI.body("A dive is already in progress. Starting a new one will erase that run's salvage, upgrades and progress. This cannot be undone.", 17, Color(0.75, 0.83, 0.84))
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn.custom_minimum_size = Vector2(540, 0)
	v.add_child(warn)
	v.add_child(UI.spacer(4))
	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	var cancel := UI.button("CANCEL", UI.MUTED, 160, 42, 17)
	cancel.pressed.connect(func():
		_confirm_layer.visible = false
		AudioManager.play_sfx("click", -8.0)
	)
	var go := UI.button_filled("ABANDON & DIVE", UI.RED, 220, 42, 17)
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
