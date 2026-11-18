class_name StationMenu
extends CanvasLayer

const ICONS := preload("res://assets/textures/icons.png")

signal dive_requested()
signal menu_requested()
signal closed()

var world = null
var root: Control
var cards_box: GridContainer
var resource_row: HBoxContainer
var stats_label: Label
var resonance_label: Label
var boon_label: Label
var dive_button: Button
var sector_label: Label


func _ready() -> void:
	layer = 30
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
	shade.color = Color(0.0, 0.01, 0.016, 0.88)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	root.add_child(shade)

	var center := CenterContainer.new()
	UI.anchor_full(center)
	root.add_child(center)

	var panel := UI.panel(UI.CYAN, 0.97)
	panel.custom_minimum_size = Vector2(1100, 0)
	center.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)

	var head := UI.hbox(14)
	head.add_child(UI.title("DIVE STATION", 32, UI.CYAN))
	var hf := Control.new()
	hf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hf)
	var status := UI.label("REFIT COMPLETE // SYSTEMS RESTORED", 13, UI.GREEN, UI.BODY_BOLD)
	head.add_child(status)
	v.add_child(head)
	var sub := UI.label("SALVAGE SPEND // NEREID UPGRADE BAY", 12, Color(0.55, 0.72, 0.74), UI.BODY_BOLD)
	v.add_child(sub)
	v.add_child(UI.hsep(UI.LINE))

	var cols := UI.hbox(28)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	# Left: manifest + sector briefing.
	var left := UI.vbox(10)
	left.custom_minimum_size = Vector2(304, 0)
	cols.add_child(left)
	left.add_child(UI.label("SALVAGE MANIFEST", 14, UI.AMBER, UI.BODY_BOLD))
	resource_row = UI.hbox(14)
	left.add_child(resource_row)
	left.add_child(UI.hsep(Color(0.2, 0.5, 0.52, 0.22)))
	left.add_child(UI.label("DIVE RECORD", 14, UI.AMBER, UI.BODY_BOLD))
	stats_label = UI.label("", 15, Color(0.68, 0.84, 0.85), UI.BODY_MEDIUM)
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_label.custom_minimum_size = Vector2(290, 0)
	left.add_child(stats_label)
	left.add_child(UI.hsep(Color(0.2, 0.5, 0.52, 0.22)))
	left.add_child(UI.label("RESONANCE PROFILE", 14, UI.VIOLET, UI.BODY_BOLD))
	resonance_label = UI.label("", 13, Color(0.68, 0.74, 0.92), UI.BODY_MEDIUM)
	resonance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resonance_label.custom_minimum_size = Vector2(290, 0)
	left.add_child(resonance_label)
	boon_label = UI.label("", 12, UI.VIOLET, UI.BODY_BOLD)
	boon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boon_label.custom_minimum_size = Vector2(290, 0)
	left.add_child(boon_label)
	left.add_child(UI.spacer(4))
	var note := UI.body("Dive stations fully repair the hull, recharge the reactor and refill oxygen. Salvage upgrades are permanent for this dive. Resonance evolutions persist until the run ends.", 14, Color(0.52, 0.68, 0.70))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(290, 0)
	left.add_child(note)
	left.add_child(UI.spacer(8))
	sector_label = UI.label("", 13, UI.CYAN, UI.BODY_BOLD)
	left.add_child(sector_label)

	var vsep := UI.vsep(Color(0.2, 0.5, 0.52, 0.25))
	cols.add_child(vsep)

	# Right: upgrades.
	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var rh := UI.hbox(8)
	rh.add_child(UI.label("UPGRADE BAY", 14, UI.AMBER, UI.BODY_BOLD))
	var rf := Control.new()
	rf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(rf)
	rh.add_child(UI.label("PERMANENT  //  THIS DIVE", 11, Color(0.45, 0.62, 0.65), UI.BODY_BOLD))
	right.add_child(rh)
	cards_box = GridContainer.new()
	cards_box.columns = 2
	cards_box.add_theme_constant_override("h_separation", 10)
	cards_box.add_theme_constant_override("v_separation", 8)
	right.add_child(cards_box)

	v.add_child(UI.hsep(UI.LINE))
	var footer := UI.hbox(12)
	var back := UI.small_button("RETURN TO TRENCH", UI.MUTED, 200)
	back.pressed.connect(_close)
	footer.add_child(back)
	var surface := UI.small_button("SAVE & SURFACE", UI.MUTED, 170)
	surface.pressed.connect(func(): menu_requested.emit())
	footer.add_child(surface)
	var ff := Control.new()
	ff.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(ff)
	dive_button = UI.button("DIVE TO SECTOR 02", UI.CYAN, 340, 48, 20)
	dive_button.pressed.connect(func(): dive_requested.emit())
	footer.add_child(dive_button)
	v.add_child(footer)


func open() -> void:
	if world == null:
		return
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if world.player:
		world.player.refill()
	_sync_player()
	GameState.save_run()
	_refresh()
	dive_button.grab_focus()


func _sync_player() -> void:
	if world == null or world.player == null:
		return
	world.player.max_hull = GameState.max_hull()
	world.player.max_o2 = GameState.max_o2()
	world.player.max_battery = GameState.max_battery()
	world.player.speed_mult = GameState.speed_mult()
	world.player.light_mult = GameState.light_mult()
	world.player.refill()


func _refresh() -> void:
	for c in resource_row.get_children():
		resource_row.remove_child(c)
		c.queue_free()
	for kind in ["ferrite", "crystal", "bio"]:
		var h := UI.hbox(4)
		var sw := TextureRect.new()
		var icon := AtlasTexture.new()
		icon.atlas = ICONS
		icon.region = Rect2({"ferrite": 3, "crystal": 4, "bio": 5}[kind] * 12, 0, 12, 12)
		sw.texture = icon
		sw.custom_minimum_size = Vector2(13, 13)
		sw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sw.stretch_mode = TextureRect.STRETCH_SCALE
		sw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sw)
		h.add_child(UI.label(str(GameState.resource_count(kind)), 19, GameState.RESOURCE_COLORS[kind], UI.BODY_BOLD))
		h.add_child(UI.label(GameState.RESOURCE_NAMES[kind], 10, Color(0.5, 0.66, 0.68), UI.BODY_BOLD))
		resource_row.add_child(h)

	var stats: Dictionary = GameState.run.get("stats", {})
	stats_label.text = "DEPTH  %s M\nKILLS  %d\nDIVES  %d\nTIME  %s\nSHARDS  %d" % [
		_thousands(int(stats.get("depth", 0))),
		int(stats.get("kills", 0)),
		int(stats.get("sectors", 0)) + 1,
		GameState.format_time(float(stats.get("time", 0.0))),
		int(stats.get("cores", 0)),
	]
	resonance_label.text = "SURGE  %02d   //   %d / %d RES\nTOTAL EARNED  %d\nCONTRACT  %s%s" % [
		GameState.tier(),
		int(GameState.xp()),
		int(GameState.xp_next()),
		int(GameState.xp_total()),
		GameState.contract_name(),
		"   //   IRON DIVE" if GameState.is_iron_dive() else "",
	]
	boon_label.text = "EVOLUTIONS  //  " + GameState.boon_summary(5)
	var next_index := mini(GameState.sector_index() + 1, GameState.SECTORS.size() - 1)
	var next_info: Dictionary = GameState.SECTORS[next_index]
	sector_label.text = "NEXT: %s // %s M" % [next_info["code"], _thousands(int(next_info["depth_start"]))]
	dive_button.text = "DIVE TO %s" % String(next_info["code"])
	_rebuild_cards()
	if world and world.player:
		var maxed := true
		for u in GameState.UPGRADES:
			if GameState.upgrade_level(u["id"]) < int(u["max"]):
				maxed = false
				break
		if maxed:
			dive_button.text = "ALL SYSTEMS MAXED  //  DIVE"


func _rebuild_cards() -> void:
	for c in cards_box.get_children():
		cards_box.remove_child(c)
		c.queue_free()
	for u in GameState.UPGRADES:
		cards_box.add_child(_make_card(u))


func _make_card(u: Dictionary) -> Control:
	var id: String = u["id"]
	var level := GameState.upgrade_level(id)
	var max_level := int(u["max"])
	var card := PanelContainer.new()
	var accent := UI.CYAN if level < max_level else UI.GREEN
	card.add_theme_stylebox_override("panel", UI.stylebox(Color(0.012, 0.05, 0.06, 0.8), Color(accent.r, accent.g, accent.b, 0.30), 1, 4))
	card.custom_minimum_size = Vector2(356, 128)
	var v := UI.vbox(3)
	card.add_child(v)
	var h := UI.hbox(6)
	h.add_child(UI.label(String(u["name"]), 15, UI.WHITE, UI.BODY_BOLD))
	var f := Control.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(f)
	h.add_child(UI.label("LV %d/%d" % [level, max_level], 12, accent, UI.BODY_BOLD))
	v.add_child(h)
	var desc := UI.label(String(u["desc"]), 13, Color(0.60, 0.74, 0.76), UI.BODY_FONT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	# Level pips.
	var pips := UI.hbox(4)
	for i in max_level:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(26, 5)
		pip.color = accent if i < level else Color(0.1, 0.2, 0.22)
		pips.add_child(pip)
	v.add_child(pips)
	var bottom := UI.hbox(6)
	var cost := GameState.next_upgrade_cost(id)
	var can := GameState.can_buy_upgrade(id)
	var cost_label := UI.label(UI.cost_text(cost) if level < max_level else "FULLY UPGRADED", 13, Color(0.72, 0.86, 0.87) if can else Color(0.55, 0.45, 0.45), UI.BODY_BOLD)
	cost_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(cost_label)
	var buy := UI.small_button("INSTALL", accent, 96)
	buy.disabled = not can
	buy.pressed.connect(func():
		if GameState.buy_upgrade(id):
			AudioManager.play_sfx("upgrade", -2.0)
			_sync_player()
			_refresh()
			dive_button.grab_focus.call_deferred()
		else:
			AudioManager.play_sfx("deny", -6.0)
	)
	bottom.add_child(buy)
	v.add_child(bottom)
	return card


func _close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _thousands(v: int) -> String:
	var s := str(v)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
