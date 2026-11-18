class_name VictoryScreen
extends CanvasLayer

signal new_dive_requested()
signal menu_requested()

var root: Control
var stats_label: Label
var time_label: Label
var embers: CPUParticles2D
var _title: Label
var _story: Label
var _kicker: Label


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
	var bg := AbyssBackground.new()
	UI.anchor_full(bg)
	root.add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0.005, 0.03, 0.045, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	root.add_child(shade)

	var center := CenterContainer.new()
	UI.anchor_full(center)
	root.add_child(center)
	var panel := UI.panel(UI.CYAN, 0.94)
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	var kicker := UI.label("MERIDIAN TRENCH  //  8,000 M", 13, UI.AMBER, UI.BODY_BOLD)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kicker)
	_kicker = kicker
	var title := UI.glow_title("BEACON IGNITED", 52, Color(0.6, 1.0, 0.94))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_title = title
	var line := ColorRect.new()
	line.color = Color(0.5, 1.0, 0.9, 0.6)
	line.custom_minimum_size = Vector2(460, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(line)
	var story := UI.body("The Leviathan is silent. The Abyssal Beacon burns again, and for the first time in a century the Meridian Trench answers with light. NEREID rises with the salvage of a lost world.", 18, Color(0.72, 0.9, 0.88))
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.custom_minimum_size = Vector2(620, 0)
	v.add_child(story)
	_story = story
	stats_label = UI.label("", 17, Color(0.7, 0.88, 0.88), UI.BODY_MEDIUM)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stats_label)
	time_label = UI.label("", 13, Color(0.52, 0.72, 0.74), UI.BODY_BOLD)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(time_label)
	v.add_child(UI.spacer(8))
	var row := UI.hbox(12)
	var again := UI.button("NEW DIVE", UI.CYAN, 260, 48)
	again.pressed.connect(func(): new_dive_requested.emit())
	var menu := UI.button("RETURN TO SURFACE", UI.MUTED, 260, 48)
	menu.pressed.connect(func(): menu_requested.emit())
	row.add_child(again)
	row.add_child(menu)
	var rc := CenterContainer.new()
	rc.add_child(row)
	v.add_child(rc)
	again.grab_focus.call_deferred()


func show_result(stats: Dictionary, ending := "ignite") -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioManager.play_music("victory", 1.2)
	AudioManager.play_sfx("victory", -2.0)
	if ending == "sever":
		_kicker.text = "MERIDIAN TRENCH  //  THE SIGNAL ENDS"
		_title.text = "SIGNAL SEVERED"
		_title.add_theme_color_override("font_color", UI.VIOLET)
		_story.text = "The lattice goes dark. The warden settles into the rock, and the Halcyon's dead finally stop broadcasting. NEREID rises alone through a trench that will never be mapped. Some doors are best left closed."
	else:
		_kicker.text = "MERIDIAN TRENCH  //  8,000 M"
		_title.text = "BEACON IGNITED"
		_title.add_theme_color_override("font_color", Color(0.6, 1.0, 0.94))
		_story.text = "The Leviathan is silent. The Abyssal Beacon burns again, and for the first time in a century the Meridian Trench answers with light. NEREID rises with proof of what happened to the Halcyon — and a warning about what still sleeps below."
	stats_label.text = "DIVE TIME  %s     KILLS  %d     SALVAGE  %d     SECTORS  %d\nRESONANCE SURGES  %d     EVOLUTIONS  %d     CONTRACT  %s" % [
		GameState.format_time(float(stats.get("time", 0.0))),
		int(stats.get("kills", 0)),
		int(stats.get("cargo", GameState.total_cargo())),
		int(stats.get("sector_reached", int(stats.get("sectors", 0)) + 1)),
		int(stats.get("tier", 0)),
		int(stats.get("boons", 0)),
		String(stats.get("contract", "STANDARD DESCENT")),
	]
	var iron_note := "   //   IRON DIVE" if bool(stats.get("iron", false)) else ""
	time_label.text = "BEST TIME  %s     VICTORIES  %d     ENDINGS  DAWN %d / SILENCE %d%s" % [
		GameState.format_time(float(GameState.meta.get("best_time", 0.0))),
		int(GameState.meta.get("victories", 0)),
		GameState.ending_count("ignite"),
		GameState.ending_count("sever"),
		iron_note,
	]
	AudioManager.play_sfx("shard", -2.0, 0.8)
