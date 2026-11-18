class_name EndingChoice
extends CanvasLayer
## Final choice at the Abyssal Beacon. Two endings, no cancel.

signal chosen(ending: String)

var root: Control
var _locked := false


func _ready() -> void:
	layer = 44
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
	shade.color = Color(0.004, 0.006, 0.014, 0.90)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor_full(shade)
	root.add_child(shade)
	var center := CenterContainer.new()
	UI.anchor_full(center)
	root.add_child(center)
	var panel := UI.panel(UI.AMBER, 0.97)
	panel.custom_minimum_size = Vector2(880, 0)
	center.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)

	var kicker := UI.label("MERIDIAN TRENCH  //  8,000 M  //  THE WARDEN'S DOOR", 12, UI.AMBER, UI.BODY_BOLD)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kicker)
	var title := UI.glow_title("THE LAST TRANSMISSION", 40, UI.AMBER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var story := UI.body("The Leviathan is silent. The resonance lattice is open, and Vale's voice is waiting in the static. Whatever you do now, the trench will remember it.", 17, Color(0.74, 0.82, 0.86))
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.custom_minimum_size = Vector2(800, 0)
	v.add_child(story)
	v.add_child(UI.hsep(Color(UI.AMBER.r, UI.AMBER.g, UI.AMBER.b, 0.3)))

	var row := UI.hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_choice_card("IGNITE THE BEACON", "DAWN",
		"Call the surface. Expose what happened to the Halcyon and let the world decide what to do with the Bloom. The trench will not stay quiet for long.",
		Color(0.55, 1.0, 0.9), "ignite"))
	row.add_child(_choice_card("SEVER THE SIGNAL", "SILENCE",
		"Cut the resonance lattice and let the trench keep its secret. The warden sleeps. The Halcyon crew finally rest. No one will ever know.",
		UI.VIOLET, "sever"))
	v.add_child(row)


func _choice_card(title: String, tag: String, text: String, accent: Color, ending: String) -> Control:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 190)
	card.add_theme_stylebox_override("panel", UI.stylebox(Color(0.018, 0.03, 0.04, 0.9), Color(accent.r, accent.g, accent.b, 0.45), 1, 4))
	var v := UI.vbox(6)
	card.add_child(v)
	v.add_child(UI.label(tag, 11, accent, UI.BODY_BOLD))
	v.add_child(UI.label(title, 20, UI.WHITE, UI.BODY_BOLD))
	var body := UI.body(text, 14, Color(0.66, 0.76, 0.80))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var b := UI.button("CHOOSE " + tag, accent, 360, 42, 17)
	b.pressed.connect(func(): _pick(ending))
	v.add_child(b)
	return card


func open() -> void:
	_locked = false
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _pick(ending: String) -> void:
	if _locked:
		return
	_locked = true
	visible = false
	chosen.emit(ending)
