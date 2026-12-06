class_name HUD
extends CanvasLayer

const ICONS := preload("res://assets/textures/icons.png")
## In-dive interface: survival bars, objective, depth, cargo, sonar map and prompts.

var world = null
var player: Player = null
var root: Control
var bar_hull: StatBar
var bar_o2: StatBar
var bar_power: StatBar
var bar_xp: StatBar
var boon_label: Label
var cd_torpedo: CooldownBar
var cd_sonar: CooldownBar
var depth_gauge: DepthGauge
var depth_big: Label
var sector_code: Label
var sector_name: Label
var sector_trait: Label
var objective_panel: PanelContainer
var objective_label: Label
var progress_label: Label
var cargo_panel: PanelContainer
var cargo_labels: Dictionary = {}
var time_label: Label
var kill_label: Label
var minimap: Minimap
var reticle: Reticle
var vignette: HudVignette
var prompt_panel: PanelContainer
var prompt_label: Label
var location_panel: PanelContainer
var location_name: Label
var location_sub: Label
var _loc_tween: Tween
var hint_panel: PanelContainer
var hint_label: Label
var comms_panel: PanelContainer
var comms_speaker: Label
var comms_text: Label
var comms_portrait: TextureRect
var toast_box: VBoxContainer
var boss_root: VBoxContainer
var boss_bar: ProgressBar
var boss_name: Label
var boss_weak: Label
var intro: Control
var intro_code: Label
var intro_name: Label
var intro_brief: Label
var _intro_tween: Tween
var _hint_tween: Tween
var _comms_tween: Tween
var _last_depth := -1
var _toast_count := 0
var _fps_label: Label
var _fps_acc := 0.0
var _boss_ratio := 1.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_PAUSABLE
	root = Control.new()
	root.size = get_viewport().get_visible_rect().size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	get_viewport().size_changed.connect(_on_viewport_resize)
	_build()
	_on_viewport_resize.call_deferred()


func bind(world_ref) -> void:
	world = world_ref
	player = world.player
	minimap.world = world
	reticle.world = world
	vignette.player = player
	sector_code.text = String(world.info.get("code", "SECTOR 01"))
	sector_name.text = String(world.info.get("name", ""))
	sector_trait.text = String(world.info.get("trait", ""))
	depth_gauge.max_depth = float(world.info.get("depth_end", 1200.0)) - float(world.info.get("depth_start", 0.0))
	objective_label.text = world.get_objective()
	progress_label.text = world.get_progress()
	set_objective(objective_label.text, progress_label.text)
	_on_viewport_resize.call_deferred()


func _build() -> void:
	vignette = HudVignette.new()
	root.add_child(vignette)
	reticle = Reticle.new()
	root.add_child(reticle)

	# Top-left: survival systems.
	var stats_panel := _hud_panel(UI.CYAN)
	stats_panel.custom_minimum_size = Vector2(300, 0)
	stats_panel.position = Vector2(24, 22)
	root.add_child(stats_panel)
	var sv := UI.vbox(6)
	stats_panel.add_child(sv)
	var sh := UI.hbox(8)
	sh.add_child(UI.micro("NEREID  //  SYSTEMS", Color(0.55, 0.82, 0.84), 10))
	var sf := Control.new()
	sf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(sf)
	_fps_label = UI.micro("60 FPS", Color(0.45, 0.72, 0.74), 10)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.visible = bool(GameState.settings.get("show_fps", false))
	sh.add_child(_fps_label)
	sv.add_child(sh)
	bar_hull = StatBar.new()
	bar_hull.title = "HULL INTEGRITY"
	bar_hull.bar_color = UI.CYAN
	bar_hull.icon = _icon(0)
	sv.add_child(bar_hull)
	bar_o2 = StatBar.new()
	bar_o2.title = "OXYGEN"
	bar_o2.bar_color = UI.GREEN
	bar_o2.icon = _icon(1)
	bar_o2.low_threshold = 22.0
	sv.add_child(bar_o2)
	bar_power = StatBar.new()
	bar_power.title = "REACTOR POWER"
	bar_power.bar_color = UI.AMBER
	bar_power.icon = _icon(2)
	bar_power.low_threshold = 15.0
	sv.add_child(bar_power)
	bar_xp = StatBar.new()
	bar_xp.title = "RESONANCE"
	bar_xp.bar_color = UI.VIOLET
	bar_xp.low_threshold = -1.0
	sv.add_child(bar_xp)
	boon_label = UI.micro("EVOLUTIONS  //  NONE YET", Color(0.52, 0.56, 0.70), 9)
	boon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boon_label.custom_minimum_size = Vector2(272, 0)
	sv.add_child(boon_label)

	# Top-center objective: two lines, no third row.
	var obj_panel := _hud_panel(UI.AMBER)
	obj_panel.custom_minimum_size = Vector2(430, 0)
	root.add_child(obj_panel)
	obj_panel.name = "ObjectivePanel"
	objective_panel = obj_panel
	var ov := UI.vbox(3)
	obj_panel.add_child(ov)
	ov.add_child(UI.micro("PRIMARY OBJECTIVE", UI.AMBER, 10))
	var orow := UI.hbox(14)
	objective_label = UI.label("RECOVER RESONANCE SHARDS", 16, UI.WHITE, UI.BODY_BOLD)
	objective_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orow.add_child(objective_label)
	progress_label = UI.label("0 / 3", 12, UI.CYAN, UI.BODY_BOLD)
	progress_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	orow.add_child(progress_label)
	ov.add_child(orow)

	# Top-right depth.
	var depth_panel := _hud_panel(UI.CYAN)
	depth_panel.custom_minimum_size = Vector2(292, 0)
	root.add_child(depth_panel)
	depth_panel.name = "DepthPanel"
	var dh := UI.hbox(12)
	depth_panel.add_child(dh)
	depth_gauge = DepthGauge.new()
	dh.add_child(depth_gauge)
	var dv := UI.vbox(1)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(dv)
	dv.add_child(UI.micro("DEPTH", Color(0.55, 0.8, 0.82), 10))
	depth_big = UI.title("0 M", 30, UI.WHITE)
	dv.add_child(depth_big)
	sector_code = UI.micro("SECTOR 01", UI.AMBER, 10)
	dv.add_child(sector_code)
	sector_name = UI.label("THE SUNLIT SHELF", 14, Color(0.72, 0.87, 0.88), UI.BODY_MEDIUM)
	sector_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sector_name.custom_minimum_size = Vector2(196, 0)
	dv.add_child(sector_name)
	sector_trait = UI.micro("", Color(0.45, 0.64, 0.68), 9)
	sector_trait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(sector_trait)

	# Boss health.
	boss_root = UI.vbox(3)
	boss_root.custom_minimum_size = Vector2(520, 0)
	boss_root.visible = false
	root.add_child(boss_root)
	var boss_panel := _hud_panel(UI.RED)
	boss_panel.custom_minimum_size = Vector2(520, 0)
	boss_root.add_child(boss_panel)
	var bv := UI.vbox(4)
	boss_panel.add_child(bv)
	var bh := UI.hbox(8)
	boss_name = UI.label("THE LEVIATHAN", 14, UI.RED, UI.BODY_BOLD)
	bh.add_child(boss_name)
	var flex := Control.new()
	flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(flex)
	boss_weak = UI.micro("", UI.AMBER, 10)
	bh.add_child(boss_weak)
	bv.add_child(bh)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(0, 3)
	boss_bar.max_value = 1.0
	boss_bar.value = 1.0
	boss_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	boss_bar.add_theme_stylebox_override("fill", UI.solid_box(UI.RED, 0.9, 0))
	bv.add_child(boss_bar)

	# Bottom-left: cargo, one line of chips.
	cargo_panel = _hud_panel(UI.CYAN)
	cargo_panel.custom_minimum_size = Vector2(300, 0)
	root.add_child(cargo_panel)
	var cv := UI.vbox(6)
	cargo_panel.add_child(cv)
	var chd := UI.hbox(8)
	chd.add_child(UI.micro("CARGO SALVAGE", Color(0.55, 0.8, 0.82), 10))
	var cf := Control.new()
	cf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chd.add_child(cf)
	time_label = UI.micro("00:00", Color(0.55, 0.72, 0.74), 10)
	chd.add_child(time_label)
	chd.add_child(UI.micro("·", Color(0.35, 0.5, 0.53), 10))
	kill_label = UI.micro("KILLS 0", Color(0.55, 0.72, 0.74), 10)
	chd.add_child(kill_label)
	cv.add_child(chd)
	var chips := UI.hbox(20)
	for kind in ["ferrite", "crystal", "bio"]:
		var chip := UI.hbox(6)
		var sw := TextureRect.new()
		sw.texture = _icon({"ferrite": 3, "crystal": 4, "bio": 5}[kind])
		sw.custom_minimum_size = Vector2(12, 12)
		sw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sw.stretch_mode = TextureRect.STRETCH_SCALE
		sw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_child(sw)
		var count := UI.label("0", 15, GameState.RESOURCE_COLORS[kind], UI.BODY_BOLD)
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.add_child(count)
		cargo_labels[kind] = count
		chips.add_child(chip)
	cv.add_child(chips)

	# Bottom-right minimap.
	var map_panel := _hud_panel(UI.CYAN)
	map_panel.custom_minimum_size = Vector2(224, 196)
	root.add_child(map_panel)
	var mv := UI.vbox(5)
	map_panel.add_child(mv)
	var mh := UI.hbox(6)
	mh.add_child(UI.micro("SONAR MAP", Color(0.55, 0.8, 0.82), 10))
	var mf := Control.new()
	mf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(mf)
	mh.add_child(UI.micro("Q // PING", Color(0.45, 0.65, 0.67), 9))
	mv.add_child(mh)
	minimap = Minimap.new()
	mv.add_child(minimap)

	# Bottom-center weapon status.
	var cd_wrap := UI.vbox(5)
	cd_wrap.custom_minimum_size = Vector2(420, 0)
	root.add_child(cd_wrap)
	cd_wrap.name = "CooldownBox"
	var cd_head := UI.hbox(8)
	cd_head.add_child(UI.micro("ARMAMENT", Color(0.55, 0.8, 0.82), 10))
	var cd_flex := Control.new()
	cd_flex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cd_head.add_child(cd_flex)
	cd_head.add_child(UI.micro("TAB // CYCLE", Color(0.45, 0.65, 0.67), 9))
	cd_wrap.add_child(cd_head)
	var cd_box := UI.hbox(24)
	cd_wrap.add_child(cd_box)
	cd_torpedo = CooldownBar.new()
	cd_torpedo.title = "TORPEDO"
	cd_torpedo.custom_minimum_size = Vector2(198, 24)
	cd_box.add_child(cd_torpedo)
	cd_sonar = CooldownBar.new()
	cd_sonar.title = "SONAR"
	cd_sonar.custom_minimum_size = Vector2(198, 24)
	cd_box.add_child(cd_sonar)

	# Prompt + hint.
	prompt_panel = PanelContainer.new()
	var prompt_sb := StyleBoxFlat.new()
	prompt_sb.bg_color = Color(0.004, 0.02, 0.026, 0.82)
	prompt_sb.border_color = Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.6)
	prompt_sb.border_width_top = 1
	prompt_sb.border_width_left = 2
	prompt_sb.set_corner_radius_all(0)
	prompt_sb.content_margin_left = 14
	prompt_sb.content_margin_right = 16
	prompt_sb.content_margin_top = 7
	prompt_sb.content_margin_bottom = 7
	prompt_panel.add_theme_stylebox_override("panel", prompt_sb)
	prompt_panel.visible = false
	root.add_child(prompt_panel)
	var ph := UI.hbox(10)
	prompt_panel.add_child(ph)
	ph.add_child(UI.keycap("E / Y", UI.CYAN))
	prompt_label = UI.label("DOCK", 15, UI.WHITE, UI.BODY_BOLD)
	ph.add_child(prompt_label)

	# GTA-style "now entering" location banner.
	location_panel = PanelContainer.new()
	var loc_sb := StyleBoxFlat.new()
	loc_sb.bg_color = Color(0.004, 0.016, 0.022, 0.90)
	loc_sb.border_color = Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.45)
	loc_sb.border_width_top = 1
	loc_sb.set_corner_radius_all(0)
	loc_sb.content_margin_left = 24
	loc_sb.content_margin_right = 24
	loc_sb.content_margin_top = 10
	loc_sb.content_margin_bottom = 10
	location_panel.add_theme_stylebox_override("panel", loc_sb)
	location_panel.custom_minimum_size = Vector2(430, 0)
	location_panel.visible = false
	root.add_child(location_panel)
	var lv := UI.vbox(0)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	location_panel.add_child(lv)
	location_name = UI.title("", 28, UI.WHITE)
	location_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(location_name)
	location_sub = UI.label("", 11, UI.CYAN, UI.BODY_BOLD)
	location_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(location_sub)

	hint_panel = PanelContainer.new()
	var hint_sb := StyleBoxFlat.new()
	hint_sb.bg_color = Color(0.004, 0.012, 0.018, 0.42)
	hint_sb.set_corner_radius_all(0)
	hint_sb.content_margin_left = 16
	hint_sb.content_margin_right = 16
	hint_sb.content_margin_top = 6
	hint_sb.content_margin_bottom = 6
	hint_panel.add_theme_stylebox_override("panel", hint_sb)
	hint_panel.visible = false
	root.add_child(hint_panel)
	hint_label = UI.label("", 15, Color(0.75, 0.9, 0.9), UI.BODY_MEDIUM)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(480, 0)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_panel.add_child(hint_label)

	# Story radio traffic.
	comms_panel = PanelContainer.new()
	var comms_sb := StyleBoxFlat.new()
	comms_sb.bg_color = Color(0.004, 0.012, 0.022, 0.88)
	comms_sb.border_color = Color(UI.VIOLET.r, UI.VIOLET.g, UI.VIOLET.b, 0.55)
	comms_sb.border_width_top = 1
	comms_sb.border_width_left = 2
	comms_sb.set_corner_radius_all(0)
	comms_sb.content_margin_left = 18
	comms_sb.content_margin_right = 18
	comms_sb.content_margin_top = 12
	comms_sb.content_margin_bottom = 12
	comms_panel.add_theme_stylebox_override("panel", comms_sb)
	comms_panel.custom_minimum_size = Vector2(760, 0)
	comms_panel.visible = false
	comms_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(comms_panel)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	comms_panel.add_child(crow)
	comms_portrait = TextureRect.new()
	comms_portrait.custom_minimum_size = Vector2(60, 60)
	comms_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	comms_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	comms_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	comms_portrait.visible = false
	crow.add_child(comms_portrait)
	var cvbox := UI.vbox(2)
	cvbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(cvbox)
	comms_speaker = UI.label("HALCYON // DR. IMARA VALE", 11, UI.VIOLET, UI.BODY_BOLD)
	cvbox.add_child(comms_speaker)
	comms_text = UI.body("", 16, Color(0.78, 0.86, 0.94))
	comms_text.add_theme_constant_override("line_spacing", 4)
	comms_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	comms_text.custom_minimum_size = Vector2(0, 0)
	comms_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvbox.add_child(comms_text)

	# Notifications.
	toast_box = UI.vbox(6)
	toast_box.custom_minimum_size = Vector2(360, 0)
	root.add_child(toast_box)

	# Sector intro overlay.
	_build_intro()


func _build_intro() -> void:
	intro = Control.new()
	UI.anchor_full(intro)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro.visible = false
	root.add_child(intro)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.008, 0.014, 0.52)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor_full(shade)
	intro.add_child(shade)
	var center := CenterContainer.new()
	UI.anchor_full(center)
	intro.add_child(center)
	var v := UI.vbox(6, BoxContainer.ALIGNMENT_CENTER)
	v.custom_minimum_size = Vector2(700, 0)
	center.add_child(v)
	intro_code = UI.label("SECTOR 01 // 120 M", 15, UI.AMBER, UI.BODY_BOLD)
	intro_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(intro_code)
	intro_name = UI.glow_title("THE SUNLIT SHELF", 54, UI.CYAN)
	intro_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(intro_name)
	var line := ColorRect.new()
	line.color = Color(UI.CYAN.r, UI.CYAN.g, UI.CYAN.b, 0.55)
	line.custom_minimum_size = Vector2(420, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(line)
	intro_brief = UI.body("", 19, Color(0.72, 0.88, 0.9))
	intro_brief.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(intro_brief)


func _icon(index: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = ICONS
	t.region = Rect2(index * 12, 0, 12, 12)
	return t


func _hud_panel(accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.004, 0.016, 0.022, 0.58)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.32)
	sb.border_width_top = 1
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _on_viewport_resize() -> void:
	root.size = get_viewport().get_visible_rect().size
	var w := root.size.x
	var h := root.size.y
	# Fill layouts created before the root had its final size.
	var op: Control = root.get_node_or_null("ObjectivePanel")
	if op:
		op.size = Vector2(op.custom_minimum_size.x, op.get_combined_minimum_size().y)
		op.position = Vector2((w - op.custom_minimum_size.x) * 0.5, 22)
	var dp: Control = root.get_node_or_null("DepthPanel")
	if dp:
		dp.size = Vector2(dp.custom_minimum_size.x, dp.get_combined_minimum_size().y)
		dp.position = Vector2(w - dp.custom_minimum_size.x - 24, 22)
	var cb: Control = root.get_node_or_null("CooldownBox")
	if cb:
		cb.position = Vector2((w - cb.custom_minimum_size.x) * 0.5, h - 50)
		cargo_panel.size = Vector2(cargo_panel.custom_minimum_size.x, cargo_panel.get_combined_minimum_size().y)
		cargo_panel.position = Vector2(24, h - cargo_panel.size.y - 24)
		map_panel_position(w, h)
		prompt_panel.position = Vector2((w - 340) * 0.5, h - 92)
		hint_panel.position = Vector2((w - 500) * 0.5, 108)
		comms_panel.position = Vector2((w - 760) * 0.5, h - 212)
		toast_box.position = Vector2(24, 210)
		boss_root.position = Vector2((w - 520) * 0.5, h - 142)


func map_panel_position(w: float, h: float) -> void:
	var map_panel: Control = minimap.get_parent().get_parent()
	if map_panel:
		map_panel.size = Vector2(224, 196)
		map_panel.position = Vector2(w - 224 - 24, h - 196 - 24)


func _process(delta: float) -> void:
	if world == null or player == null:
		return
	bar_hull.set_values(player.hull, player.max_hull)
	bar_o2.set_values(player.o2, player.max_o2)
	bar_power.set_values(player.battery, player.max_battery)
	if not GameState.run.is_empty():
		bar_xp.set_values(GameState.xp(), GameState.xp_next(),
			"SURGE %02d  //  %d%%" % [GameState.tier(), int(GameState.xp_ratio() * 100.0)])
		boon_label.text = "EVOLUTIONS  //  " + GameState.boon_summary(3)
	var weapon_cd_max: float = maxf(0.05, player.fire_cooldown_max)
	var weapon_ready := player.fire_cooldown <= 0.0 and player.battery >= player.weapon_cost()
	var weapon_color: Color = {
		"torpedo": UI.CYAN, "scatter": UI.AMBER, "lance": UI.VIOLET, "mine": UI.RED,
	}.get(player.weapon_id(), UI.CYAN)
	cd_torpedo.title = player.weapon_name()
	cd_torpedo.set_state(1.0 - clampf(player.fire_cooldown / weapon_cd_max, 0.0, 1.0),
		"READY" if weapon_ready else ("NO POWER" if player.battery < player.weapon_cost() else "%.1fs" % player.fire_cooldown),
		weapon_color if weapon_ready else UI.AMBER)
	cd_sonar.set_state(1.0 - clampf(player.sonar_cooldown / 8.0, 0.0, 1.0),
		"READY" if player.sonar_cooldown <= 0.0 else "%.1fs" % player.sonar_cooldown,
		UI.VIOLET if player.sonar_cooldown <= 0.0 else UI.MUTED)

	var d := int(world.current_depth)
	if d != _last_depth:
		_last_depth = d
		depth_big.text = _thousands(d) + " M"
		depth_gauge.set_depth(world.current_depth - float(world.info.get("depth_start", 0.0)), float(world.info.get("depth_end", 1000.0)) - float(world.info.get("depth_start", 0.0)))

	for kind in cargo_labels:
		var txt := str(GameState.resource_count(kind))
		if cargo_labels[kind].text != txt:
			cargo_labels[kind].text = txt
	_fps_acc += delta
	if _fps_acc >= 0.4:
		_fps_acc = 0.0
		_fps_label.visible = bool(GameState.settings.get("show_fps", true))
		if _fps_label.visible:
			_fps_label.text = "%d FPS" % int(Engine.get_frames_per_second())
	time_label.text = GameState.format_time(float(GameState.run.get("stats", {}).get("time", 0.0)))
	var kills := int(GameState.run.get("stats", {}).get("kills", 0))
	kill_label.text = "KILLS %d" % kills
	if world.boss and not world.boss.dead:
		boss_weak.text = "WEAK POINT EXPOSED" if world.boss.weak else ""
		reticle.visible = Input.get_mouse_mode() == Input.MOUSE_MODE_HIDDEN and not get_tree().paused
	else:
		reticle.visible = Input.get_mouse_mode() == Input.MOUSE_MODE_HIDDEN and not get_tree().paused
	if get_tree().paused:
		reticle.visible = false


func set_objective(text: String, progress: String) -> void:
	objective_label.text = text
	progress_label.text = progress


func set_prompt(text: String) -> void:
	if text == "":
		prompt_panel.visible = false
		return
	prompt_panel.visible = true
	prompt_label.text = text


func show_location(place: String, sub: String) -> void:
	if location_panel == null:
		return
	location_name.text = place
	location_sub.text = sub
	location_panel.visible = true
	location_panel.modulate.a = 0.0
	location_panel.scale = Vector2(0.96, 0.96)
	var w := get_viewport().get_visible_rect().size.x
	location_panel.position = Vector2((w - 430) * 0.5, 112)
	location_panel.pivot_offset = Vector2(215, 0)
	if _loc_tween and _loc_tween.is_valid():
		_loc_tween.kill()
	_loc_tween = create_tween()
	_loc_tween.tween_property(location_panel, "modulate:a", 1.0, 0.3)
	_loc_tween.parallel().tween_property(location_panel, "scale", Vector2.ONE, 0.3)
	_loc_tween.tween_interval(2.4)
	_loc_tween.tween_property(location_panel, "modulate:a", 0.0, 0.6)
	_loc_tween.tween_callback(func(): location_panel.visible = false)


func show_hint(text: String, duration := 4.0) -> void:
	hint_label.text = text
	hint_panel.visible = true
	hint_panel.modulate.a = 0.0
	if _hint_tween and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(hint_panel, "modulate:a", 1.0, 0.25)
	_hint_tween.tween_interval(maxf(0.5, duration))
	_hint_tween.tween_property(hint_panel, "modulate:a", 0.0, 0.5)
	_hint_tween.tween_callback(func(): hint_panel.visible = false)


func show_comms(speaker: String, text: String, duration := 7.0) -> void:
	comms_speaker.text = speaker.to_upper()
	var who := ""
	if speaker.findn("VALE") >= 0:
		who = "vale"
	elif speaker.findn("KESTREL") >= 0:
		who = "kestrel"
	var path := "res://assets/portraits/%s_0.png" % who
	comms_portrait.texture = load(path) if who != "" and ResourceLoader.exists(path) else null
	comms_portrait.visible = comms_portrait.texture != null
	comms_text.text = text
	comms_panel.visible = true
	comms_panel.modulate.a = 0.0
	if _comms_tween and _comms_tween.is_valid():
		_comms_tween.kill()
	_comms_tween = create_tween()
	_comms_tween.tween_property(comms_panel, "modulate:a", 1.0, 0.35)
	_comms_tween.tween_interval(maxf(1.0, duration))
	_comms_tween.tween_property(comms_panel, "modulate:a", 0.0, 0.6)
	_comms_tween.tween_callback(func(): comms_panel.visible = false)


func notify(text: String, color := UI.CYAN, duration := 2.8) -> void:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.004, 0.016, 0.022, 0.82)
	sb.border_color = Color(color.r, color.g, color.b, 0.65)
	sb.border_width_left = 2
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(350, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, 14, color, UI.BODY_BOLD)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(l)
	toast_box.add_child(panel)
	_toast_count += 1
	while toast_box.get_child_count() > 4:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	tw.tween_interval(duration)
	tw.tween_property(panel, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func():
		if is_instance_valid(panel):
			panel.queue_free()
	)


func flash_damage(amount := 1.0) -> void:
	vignette.flash(amount)


func pulse_cargo() -> void:
	if not is_instance_valid(cargo_panel):
		return
	var tw := create_tween()
	cargo_panel.scale = Vector2(1.02, 1.02)
	tw.tween_property(cargo_panel, "scale", Vector2.ONE, 0.18)


func set_boss_mode(on: bool) -> void:
	objective_panel.visible = not on


func show_boss() -> void:
	boss_root.visible = true
	boss_bar.value = 1.0
	boss_name.text = "THE LEVIATHAN"


func set_boss_health(ratio: float) -> void:
	boss_root.visible = true
	boss_bar.value = clampf(ratio, 0.0, 1.0)


func hide_boss() -> void:
	boss_root.visible = false


func show_intro(code: String, name_text: String, brief: String, color := UI.CYAN) -> void:
	intro_code.text = code
	intro_name.text = name_text
	intro_name.add_theme_color_override("font_color", color)
	intro_brief.text = brief
	intro.visible = true
	intro.modulate.a = 0.0
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
	_intro_tween = create_tween()
	_intro_tween.tween_property(intro, "modulate:a", 1.0, 0.45)
	_intro_tween.tween_interval(1.9)
	_intro_tween.tween_property(intro, "modulate:a", 0.0, 0.75)
	_intro_tween.tween_callback(func(): intro.visible = false)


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
