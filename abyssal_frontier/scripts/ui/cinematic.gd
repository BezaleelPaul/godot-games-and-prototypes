class_name Cinematic
extends CanvasLayer
## Story interlude player: letterboxed animated stages with typewriter narration.
## Space / click advances, Esc skips the whole sequence.

signal finished()

const TYPE_SPEED := 52.0
const AUTO_HOLD := 2.8

var root: Control
var stage: Stage
var bar_top: ColorRect
var bar_bottom: ColorRect
var panel: PanelContainer
var speaker_label: Label
var portrait: TextureRect
var text_label: Label
var hint_label: Label

var _slides: Array = []
var _index := 0
var _typed := 0.0
var _hold := 0.0
var _active := false
var _unpause_on_finish := false
var _music_back := "dive"
var _cutscene := ""
var _done: Callable = Callable()


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	root = Control.new()
	root.size = get_viewport().get_visible_rect().size
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	get_viewport().size_changed.connect(_layout)

	stage = Stage.new()
	root.add_child(stage)

	bar_top = ColorRect.new()
	bar_top.color = Color(0.0, 0.004, 0.008)
	bar_top.anchor_left = 0.0
	bar_top.anchor_right = 1.0
	bar_top.anchor_top = 0.0
	bar_top.anchor_bottom = 0.0
	bar_top.offset_top = 0.0
	bar_top.offset_bottom = 0.0
	root.add_child(bar_top)

	bar_bottom = ColorRect.new()
	bar_bottom.color = Color(0.0, 0.004, 0.008)
	bar_bottom.anchor_left = 0.0
	bar_bottom.anchor_right = 1.0
	bar_bottom.anchor_top = 1.0
	bar_bottom.anchor_bottom = 1.0
	bar_bottom.offset_top = 0.0
	bar_bottom.offset_bottom = 0.0
	root.add_child(bar_bottom)

	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.004, 0.014, 0.020, 0.90)
	sb.border_color = Color(UI.VIOLET.r, UI.VIOLET.g, UI.VIOLET.b, 0.55)
	sb.border_width_top = 1
	sb.border_width_left = 2
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 20
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(1080, 172)
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	panel.add_child(row)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(120, 120)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.visible = false
	row.add_child(portrait)
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	speaker_label = UI.label("", 12, UI.VIOLET, UI.BODY_BOLD)
	v.add_child(speaker_label)
	text_label = UI.body("", 21, Color(0.86, 0.92, 0.96))
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(0, 0)
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.add_theme_constant_override("line_spacing", 8)
	v.add_child(text_label)
	hint_label = UI.micro("SPACE // CONTINUE      ESC // SKIP", Color(0.42, 0.52, 0.62), 9)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint_label)

	_layout()


func _layout() -> void:
	root.size = get_viewport().get_visible_rect().size
	var w := root.size.x
	var h := root.size.y
	var pw := minf(1080.0, w - 80.0)
	panel.custom_minimum_size.x = pw
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -pw * 0.5
	panel.offset_right = pw * 0.5
	panel.offset_bottom = -96.0
	panel.offset_top = -96.0 - 172.0


func play(id: String, done := Callable(), music_back := "dive") -> void:
	_cutscene = id
	_slides = GameState.cutscene(id)
	if _slides.is_empty():
		if done.is_valid():
			done.call()
		return
	_done = done
	_music_back = music_back
	_active = true
	_index = 0
	_unpause_on_finish = not get_tree().paused
	get_tree().paused = true
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	AudioManager.play_music("story", 1.4)
	var tw := create_tween()
	tw.tween_property(bar_top, "offset_bottom", 74.0, 0.7).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(bar_bottom, "offset_top", -74.0, 0.7).set_trans(Tween.TRANS_CUBIC)
	_show_slide(0)


func _show_slide(i: int) -> void:
	_index = i
	var slide: Dictionary = _slides[i]
	stage.motif = String(slide.get("motif", "trench"))
	stage.reset()
	speaker_label.text = String(slide.get("speaker", "")).to_upper()
	_update_portrait(String(slide.get("speaker", "")))
	text_label.text = String(slide.get("text", ""))
	text_label.visible_characters = 0
	_typed = 0.0
	_hold = 0.0


## Speaking character gets a portrait; the state tracks how far the story has run.
func _update_portrait(speaker: String) -> void:
	var who := ""
	if speaker.findn("VALE") >= 0:
		who = "vale"
	elif speaker.findn("KESTREL") >= 0:
		who = "kestrel"
	if who == "":
		portrait.visible = false
		return
	var late := _cutscene in ["to_7", "to_8", "sever", "dawn"]
	var fraught := _cutscene in ["to_5", "to_6", "warden"]
	var state := 0
	if fraught:
		state = 1
	elif late:
		state = 2
	var path := "res://assets/portraits/%s_%d.png" % [who, state]
	portrait.texture = load(path) if ResourceLoader.exists(path) else null
	portrait.visible = portrait.texture != null


func _process(delta: float) -> void:
	if not _active:
		return
	var total := text_label.text.length()
	if _typed < float(total):
		_typed = minf(_typed + TYPE_SPEED * delta, float(total))
		text_label.visible_characters = int(_typed)
	else:
		_hold += delta
		if _hold >= AUTO_HOLD:
			_advance()


func _advance() -> void:
	if _index + 1 >= _slides.size():
		_finish()
	else:
		_show_slide(_index + 1)


func _finish() -> void:
	if not _active:
		return
	_active = false
	visible = false
	if _unpause_on_finish:
		get_tree().paused = false
	var done := _done
	_done = Callable()
	AudioManager.play_music(_music_back, 1.6)
	finished.emit()
	if done.is_valid():
		done.call()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode
		if code == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_finish()
			return
	var advance := false
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("fire"):
		advance = true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	if advance:
		get_viewport().set_input_as_handled()
		var total := text_label.text.length()
		if text_label.visible_characters < total:
			_typed = float(total)
			text_label.visible_characters = total
		else:
			_advance()


## Inner stage: draws each motif procedurally, consistent with the hand-built style.
class Stage extends Node2D:

	var motif := "trench":
		set(value):
			motif = value
			var path := "res://assets/textures/cine_%s.png" % value
			art = load(path) if ResourceLoader.exists(path) else null
	var art: Texture2D = null
	var _t := 0.0
	var _acc := 0.0
	var _seed := 0.0

	const DEEP := Color(0.004, 0.016, 0.03)
	const DEEP_2 := Color(0.008, 0.035, 0.055)
	const GLOW := Color(0.45, 0.9, 0.95)
	const GOLD := Color(1.0, 0.76, 0.35)
	const VIOLET := Color(0.7, 0.58, 1.0)
	const RED := Color(1.0, 0.35, 0.38)

	func reset() -> void:
		_t = 0.0
		_seed = float(randi() % 1000) * 0.37
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		_acc += delta
		if _acc >= 0.05:
			_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		var size := get_viewport_rect().size
		var w := size.x
		var h := size.y
		if art != null:
			_art(w, h)
		else:
			# Vertical water gradient.
			var steps := 24
			for i in steps:
				var f := float(i) / float(steps - 1)
				var col: Color = DEEP_2.lerp(DEEP, f)
				var light := _top_light()
				col = col.lerp(light, 0.55 * pow(1.0 - f, 2.2))
				draw_rect(Rect2(0, h * f - 1.0, w, h / float(steps) + 2.0), col)
			match motif:
				"trench": _trench(w, h)
				"ship": _ship(w, h)
				"shard": _shard(w, h)
				"eye": _eye(w, h)
				"vote": _vote(w, h)
				"warden": _warden(w, h)
				"beacon": _beacon(w, h)
				"dawn": _dawn(w, h)
				"sever": _sever(w, h)
		_dust(w, h)
		_bubbles(w, h)

	## Rendered key art: a slow drift and a pulse of light from the surface, so
	## the still frame still breathes. Falls back to the vector scenes above.
	func _art(w: float, h: float) -> void:
		var drift := Vector2(sin(_t * 0.09) * 7.0, cos(_t * 0.06) * 5.0)
		var rw := w * 1.05
		var rh := h * 1.05
		draw_texture_rect(art, Rect2((w - rw) * 0.5 + drift.x,
				(h - rh) * 0.5 + drift.y, rw, rh), false)
		var tint := _top_light()
		# Feather the surface light in bands; a single rect leaves a hard edge.
		var bands := 10
		var band_h := h * 0.34 / float(bands)
		var pulse := 0.75 + 0.25 * sin(_t * 0.7)
		for i in bands:
			var a := 0.11 * (1.0 - float(i) / float(bands)) * pulse
			draw_rect(Rect2(0, band_h * i, w, band_h + 1.0),
					Color(tint.r, tint.g, tint.b, a))

	func _top_light() -> Color:
		match motif:
			"dawn": return Color(0.35, 0.65, 0.75)
			"beacon": return Color(0.25, 0.55, 0.6)
			"sever": return Color(0.02, 0.04, 0.06)
			_: return Color(0.10, 0.28, 0.34)

	func _dust(w: float, h: float) -> void:
		for i in 40:
			var fx := fmod(float(i) * 137.7 + _seed, w)
			var fy := fmod(float(i) * 311.3 + _seed * 2.0 + _t * 9.0, h)
			var a := 0.05 + 0.06 * absf(sin(float(i) * 1.7 + _t))
			draw_circle(Vector2(fx, fy), 1.0 + float(i % 3), Color(0.6, 0.8, 0.85, a))

	func _bubbles(w: float, h: float) -> void:
		for i in 26:
			var bx := w * 0.5 + sin(float(i) * 2.1 + _t * 0.5) * (0.28 * w) + float(i % 7) * 23.0
			var speed := 26.0 + float(i % 5) * 9.0
			var by := fmod(h - float(i) * 71.0 + _t * speed, h + 40.0)
			var a := 0.10 + 0.08 * absf(sin(float(i) + _t))
			draw_circle(Vector2(bx, h - by), 1.5 + float(i % 3), Color(0.7, 0.95, 1.0, a))

	func _trench(w: float, h: float) -> void:
		var col := Color(0.006, 0.028, 0.04)
		var pts_l := PackedVector2Array([Vector2(-20, -20)])
		var pts_r := PackedVector2Array([Vector2(w + 20, -20)])
		var n := 9
		for i in n + 1:
			var f := float(i) / float(n)
			var y := h * 0.25 + f * h * 0.85
			var wob := 40.0 + 26.0 * sin(float(i) * 2.3 + _seed) + 14.0 * sin(_t * 0.4 + float(i))
			var inset := 90.0 + f * (w * 0.16)
			pts_l.append(Vector2(inset + wob, y))
			pts_r.append(Vector2(w - inset - wob, y))
		pts_l.append(Vector2(-20, h + 40))
		pts_r.append(Vector2(w + 20, h + 40))
		draw_colored_polygon(pts_l, col)
		draw_colored_polygon(pts_r, col)
		# Distant lights of the wreck far below.
		for i in 5:
			var lx := w * 0.5 + (float(i) - 2.0) * 46.0
			var ly := h * 0.86 + 10.0 * sin(float(i) * 1.9 + _t)
			draw_circle(Vector2(lx, ly), 2.5, Color(GOLD.r, GOLD.g, GOLD.b, 0.35 + 0.2 * absf(sin(_t * 2.0 + float(i)))))

	func _ship(w: float, h: float) -> void:
		var c := Vector2(w * 0.5, h * 0.46)
		var tilt := -0.16 + 0.012 * sin(_t * 0.35)
		draw_set_transform(c, tilt, Vector2(1, 1))
		var hull := PackedVector2Array([
			Vector2(-240, -34), Vector2(150, -44), Vector2(238, -6),
			Vector2(200, 40), Vector2(-90, 52), Vector2(-232, 26),
		])
		draw_colored_polygon(hull, Color(0.012, 0.045, 0.062))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-232, 26), Vector2(-90, 52), Vector2(-150, 96), Vector2(-238, 60),
		]), Color(0.008, 0.03, 0.045))
		# Broken sail / fin.
		draw_colored_polygon(PackedVector2Array([
			Vector2(-30, -44), Vector2(30, -108), Vector2(64, -100), Vector2(28, -40),
		]), Color(0.012, 0.04, 0.055))
		# Glowing windows.
		for i in 7:
			var wx := -190.0 + float(i) * 52.0
			var on := 0.25 + 0.35 * absf(sin(_t * 1.4 + float(i) * 1.3))
			if i == 4:
				on = 0.05
			draw_circle(Vector2(wx, -6.0 + 4.0 * sin(float(i))), 4.5, Color(GLOW.r, GLOW.g, GLOW.b, on))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _shard(w: float, h: float) -> void:
		var c := Vector2(w * 0.5, h * 0.44)
		var pulse := 0.5 + 0.5 * sin(_t * 2.2)
		var s := 1.0 + 0.03 * sin(_t * 1.3)
		for layer in 3:
			var r: float = (120.0 + float(layer) * 46.0) * s
			var a := (0.05 + 0.05 * pulse) / float(layer + 1)
			draw_circle(c, r, Color(VIOLET.r, VIOLET.g, VIOLET.b, a))
		var pts := PackedVector2Array([
			c + Vector2(0, -150 * s), c + Vector2(58 * s, 0),
			c + Vector2(0, 150 * s), c + Vector2(-58 * s, 0),
		])
		draw_colored_polygon(pts, Color(0.10, 0.07, 0.2))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.9), 2.5)
		var inner := PackedVector2Array([
			c + Vector2(0, -92 * s), c + Vector2(30 * s, 0), c + Vector2(0, 92 * s), c + Vector2(-30 * s, 0),
		])
		draw_colored_polygon(inner, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.35 + 0.25 * pulse))
		# Rays.
		for i in 8:
			var ang := float(i) * TAU / 8.0 + _t * 0.15
			var p1 := c + Vector2(cos(ang), sin(ang)) * 74.0
			var p2 := c + Vector2(cos(ang), sin(ang)) * (168.0 + 26.0 * sin(_t * 3.0 + float(i)))
			draw_line(p1, p2, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.16 + 0.08 * pulse), 2.0)

	func _eye(w: float, h: float) -> void:
		var c := Vector2(w * 0.5, h * 0.42)
		var open := 0.8 + 0.2 * sin(_t * 0.5)
		draw_circle(c, 205.0, Color(0.008, 0.02, 0.035))
		draw_arc(c, 172.0, 0, TAU, 60, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.28), 3.0, true)
		draw_circle(c, 150.0 * open, Color(0.05, 0.10, 0.14))
		draw_circle(c, 132.0 * open, Color(0.10, 0.30, 0.34, 0.85))
		# Slit pupil that tracks slowly.
		var gaze := Vector2(sin(_t * 0.3) * 26.0, cos(_t * 0.23) * 14.0)
		draw_circle(c + gaze, 40.0 * open, Color(0.004, 0.01, 0.02, 0.95))
		draw_line(c + gaze - Vector2(0, 52 * open), c + gaze + Vector2(0, 52 * open), Color(0.9, 1.0, 1.0, 0.5), 3.0)
		draw_circle(c + gaze + Vector2(-14, -20), 7.0, Color(0.85, 1.0, 1.0, 0.65))

	func _vote(w: float, h: float) -> void:
		var y := h * 0.44
		var left := 7
		var right := 5
		for i in left + right:
			var col_i := i < left
			var side := -1.0 if col_i else 1.0
			var idx := float(i if col_i else i - left)
			var c := Vector2(w * 0.5 + side * (110.0 + 52.0 * floorf(idx / 4.0)), y + (fmod(idx, 4.0) - 1.5) * 74.0)
			var lit := 0.55 + 0.35 * absf(sin(_t * 1.1 + idx * 2.0))
			var accent: Color = GLOW if col_i else VIOLET
			draw_circle(c, 17.0, Color(0.02, 0.05, 0.07))
			draw_circle(c, 13.0, Color(accent.r, accent.g, accent.b, 0.16 + 0.2 * lit))
			draw_circle(c, 6.0, Color(accent.r, accent.g, accent.b, 0.5 + 0.4 * lit))
			# Shoulders.
			draw_rect(Rect2(c.x - 13.0, c.y + 12.0, 26.0, 16.0), Color(0.02, 0.05, 0.07))
		draw_line(Vector2(w * 0.5, y - 150.0), Vector2(w * 0.5, y + 150.0), Color(0.5, 0.65, 0.7, 0.12), 1.0)

	func _warden(w: float, h: float) -> void:
		var c := Vector2(w * 0.52, h * 0.48)
		var sway := 0.04 * sin(_t * 0.45)
		draw_set_transform(c, sway, Vector2(1, 1))
		var body := PackedVector2Array([
			Vector2(-330, 10), Vector2(-230, -78), Vector2(-40, -120),
			Vector2(190, -84), Vector2(330, 6), Vector2(220, 92),
			Vector2(-20, 130), Vector2(-260, 96),
		])
		draw_colored_polygon(body, Color(0.006, 0.016, 0.026))
		# Tail ridge.
		for i in 6:
			var bx := -320.0 + float(i) * 24.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(bx, 30.0 + float(i) * 6.0), Vector2(bx + 12, 70.0 + float(i) * 8.0), Vector2(bx + 26, 26.0 + float(i) * 6.0),
			]), Color(0.006, 0.016, 0.026))
		# Fins.
		draw_colored_polygon(PackedVector2Array([Vector2(60, -110), Vector2(120, -190), Vector2(150, -96)]), Color(0.006, 0.016, 0.026))
		draw_colored_polygon(PackedVector2Array([Vector2(30, 122), Vector2(80, 200), Vector2(120, 108)]), Color(0.006, 0.016, 0.026))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# The eye.
		var ec := c + Vector2(170, -40)
		var pulse := 0.5 + 0.5 * sin(_t * 1.6)
		draw_circle(ec, 26.0 + 6.0 * pulse, Color(RED.r, RED.g, RED.b, 0.35 + 0.25 * pulse))
		draw_circle(ec, 12.0, Color(1.0, 0.45, 0.4, 0.9))
		draw_circle(ec + Vector2(-3, -3), 4.0, Color(1.0, 0.9, 0.85, 0.9))
		# Pressure seam glow beneath it.
		draw_line(Vector2(c.x - 240.0, h * 0.78), Vector2(c.x + 260.0, h * 0.74), Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.10 + 0.06 * pulse), 5.0)

	func _beacon(w: float, h: float) -> void:
		var c := Vector2(w * 0.5, h * 0.58)
		var pulse := 0.5 + 0.5 * sin(_t * 2.6)
		# Beam column.
		var bw := 34.0 + 16.0 * sin(_t * 3.0)
		draw_rect(Rect2(c.x - bw * 0.5, 0.0, bw, c.y), Color(GLOW.r, GLOW.g, GLOW.b, 0.10 + 0.06 * pulse))
		draw_rect(Rect2(c.x - bw * 0.16, 0.0, bw * 0.32, c.y), Color(0.85, 1.0, 1.0, 0.16 + 0.10 * pulse))
		# Tower.
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-64, 0), c + Vector2(-34, -96), c + Vector2(34, -96), c + Vector2(64, 0),
		]), Color(0.015, 0.05, 0.06))
		# Crown light.
		var crown := c + Vector2(0, -104)
		draw_circle(crown, 46.0 + 10.0 * pulse, Color(GLOW.r, GLOW.g, GLOW.b, 0.22))
		draw_circle(crown, 20.0, Color(0.85, 1.0, 1.0, 0.85))
		draw_circle(crown, 10.0, Color(1, 1, 1))
		for i in 10:
			var ang := float(i) * TAU / 10.0 + _t * 0.8
			var p1 := crown + Vector2(cos(ang), sin(ang)) * 28.0
			var p2 := crown + Vector2(cos(ang), sin(ang)) * (78.0 + 16.0 * sin(_t * 4.0 + float(i)))
			draw_line(p1, p2, Color(GLOW.r, GLOW.g, GLOW.b, 0.35 * pulse), 2.0)

	func _dawn(w: float, h: float) -> void:
		# Light rays from the surface.
		for i in 12:
			var x := w * (0.06 + 0.088 * float(i)) + 22.0 * sin(_t * 0.4 + float(i))
			var sway := 30.0 * sin(_t * 0.25 + float(i) * 1.4)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x - 12, -10), Vector2(x + 12, -10),
				Vector2(x + sway + 60, h * 0.85), Vector2(x + sway - 60, h * 0.85),
			]), Color(0.45, 0.85, 0.9, 0.045))
		# Surface ships silhouettes.
		for i in 3:
			var sx := w * (0.3 + 0.2 * float(i)) + 16.0 * sin(_t * 0.3 + float(i) * 2.0)
			var sy := 54.0 + 6.0 * sin(_t * 1.1 + float(i))
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx - 60, sy), Vector2(sx + 60, sy), Vector2(sx + 44, sy + 14), Vector2(sx - 44, sy + 14),
			]), Color(0.02, 0.06, 0.08))
			draw_rect(Rect2(sx - 8, sy - 16, 16, 16), Color(0.02, 0.06, 0.08))
		# NEREID rising, small.
		var nx := w * 0.5 + 30.0 * sin(_t * 0.5)
		var ny := h * 0.66 - fmod(_t * 14.0, 60.0)
		draw_set_transform(Vector2(nx, ny), -0.5, Vector2(1, 1))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-26, -8), Vector2(24, -10), Vector2(34, 0), Vector2(22, 10), Vector2(-24, 8),
		]), Color(0.05, 0.16, 0.2))
		draw_circle(Vector2(38, 0), 4.0, Color(GLOW.r, GLOW.g, GLOW.b, 0.9))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _sever(w: float, h: float) -> void:
		var c := Vector2(w * 0.5, h * 0.44)
		var pulse := 0.5 + 0.5 * sin(_t * 0.9)
		# Fading lattice line, cut in the middle.
		var gap := 46.0 + 30.0 * pulse
		draw_line(Vector2(0, c.y), Vector2(c.x - gap, c.y), Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.30 * (1.0 - pulse * 0.4)), 2.5)
		draw_line(Vector2(c.x + gap, c.y), Vector2(w, c.y), Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.30 * (1.0 - pulse * 0.4)), 2.5)
		# Cut spark.
		draw_circle(Vector2(c.x, c.y), 6.0 + 26.0 * (1.0 - minf(_t * 0.4, 1.0)), Color(RED.r, RED.g, RED.b, 0.5))
		# Dark settling warden silhouette.
		draw_circle(Vector2(c.x, h * 0.74), 130.0, Color(0.004, 0.01, 0.018))
		draw_circle(Vector2(c.x - 60.0, h * 0.70), 10.0, Color(RED.r, RED.g, RED.b, 0.25 * (1.0 - pulse * 0.5)))
		# Falling dust like a settling grave.
		for i in 20:
			var fx := fmod(float(i) * 173.1 + _seed, w)
			var fy := fmod(_t * (34.0 + float(i % 4) * 12.0) + float(i) * 97.0, h)
			draw_circle(Vector2(fx, fy), 1.5, Color(0.4, 0.5, 0.6, 0.12))
