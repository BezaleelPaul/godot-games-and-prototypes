class_name UI
extends RefCounted
## Shared UI factory helpers: fonts, colours, styled labels, buttons and panels.

const TITLE_FONT: FontFile = preload("res://assets/fonts/Orbitron.ttf")
const BODY_FONT: FontFile = preload("res://assets/fonts/Rajdhani-Regular.ttf")
const BODY_MEDIUM: FontFile = preload("res://assets/fonts/Rajdhani-Medium.ttf")
const BODY_BOLD: FontFile = preload("res://assets/fonts/Rajdhani-Bold.ttf")

const CYAN := Color(0.38, 0.93, 0.92)
const CYAN_DIM := Color(0.20, 0.55, 0.58)
const AMBER := Color(1.0, 0.72, 0.32)
const RED := Color(1.0, 0.32, 0.34)
const GREEN := Color(0.48, 1.0, 0.62)
const VIOLET := Color(0.70, 0.58, 1.0)
const WHITE := Color(0.92, 0.98, 0.98)
const MUTED := Color(0.55, 0.68, 0.72)
const INK := Color(0.012, 0.035, 0.05)
const PANEL_BG := Color(0.012, 0.045, 0.06, 0.92)
const LINE := Color(0.20, 0.55, 0.58, 0.45)

# --- interface language -------------------------------------------------
# Hairlines and negative space instead of boxes. Exactly one accent per
# cluster: cyan for the boat, amber for the objective, violet for history,
# red for danger.
const HAIR := Color(0.30, 0.74, 0.76, 0.28)
const HAIR_DIM := Color(0.30, 0.74, 0.76, 0.12)
const GLASS := Color(0.004, 0.014, 0.020, 0.66)
const GLASS_DEEP := Color(0.004, 0.012, 0.018, 0.88)
const TRACK_GAP := 1.0


static func label(text: String, font_size := 20, color := WHITE, font: Font = null, uppercase := false) -> Label:
	var l := Label.new()
	l.text = text.to_upper() if uppercase else text
	l.add_theme_font_override("font", font if font != null else BODY_MEDIUM)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


static func title(text: String, font_size := 44, color := WHITE) -> Label:
	var l := label(text.to_upper(), font_size, color, TITLE_FONT)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("outline_size", 0)
	return l


static func glow_title(text: String, font_size := 44, color := CYAN) -> Label:
	var l := title(text, font_size, color)
	l.add_theme_color_override("font_outline_color", Color(color.r, color.g, color.b, 0.30))
	l.add_theme_constant_override("outline_size", 12)
	return l


static func body(text: String, font_size := 19, color := MUTED) -> Label:
	return label(text, font_size, color, BODY_FONT)


static func button(text: String, accent := CYAN, width := 300.0, height := 46.0, font_size := 19) -> Button:
	## Flat console key: no border at rest, an accent bar when armed.
	var b := Button.new()
	b.text = text.to_upper()
	b.custom_minimum_size = Vector2(width, height)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", BODY_BOLD)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.72, 0.86, 0.87))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.30, 0.40, 0.43))
	b.add_theme_constant_override("outline_size", 0)
	b.add_theme_constant_override("h_separation", 0)
	b.add_theme_stylebox_override("normal", nav_box(accent, 0.0, 0))
	b.add_theme_stylebox_override("hover", nav_box(accent, 0.10, 2))
	b.add_theme_stylebox_override("focus", nav_box(accent, 0.06, 3))
	b.add_theme_stylebox_override("pressed", solid_box(accent, 0.92, 0))
	b.add_theme_stylebox_override("disabled", nav_box(accent, 0.0, 0))
	b.pressed.connect(func(): AudioManager.play_sfx("click", -4.0))
	b.mouse_entered.connect(func(): AudioManager.play_sfx("hover", -16.0, 1.1, 0.02))
	return b


## A left-aligned console row: accent bar, text, generous indent.
static func nav_box(accent: Color, fill: float, bar: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r, accent.g, accent.b, fill * 0.55) if fill > 0.0 else Color(0, 0, 0, 0)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.85 if bar > 0 else 0.0)
	sb.border_width_left = bar
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 20
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func solid_box(color: Color, alpha := 0.9, bar := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color.r, color.g, color.b, alpha)
	sb.border_color = Color(color.r, color.g, color.b, 1.0)
	sb.border_width_left = bar
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 20
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


## One line of micro-copy: 10px, spaced caps, dim. Used above every value.
static func micro(text: String, color := Color(0.52, 0.72, 0.75, 0.9), size := 10) -> Label:
	var l := label(text.to_upper(), size, color, BODY_BOLD)
	return l


## A heading with a hairline running to the right edge of its container.
static func section(text: String, accent := CYAN, rule := true) -> Control:
	var box := vbox(6)
	box.add_child(label(text.to_upper(), 12, accent, BODY_BOLD))
	if rule:
		box.add_child(hsep(Color(accent.r, accent.g, accent.b, 0.22)))
	return box


## A framed readout block: glass, a single top rule, and corner ticks drawn as
## thin lines rather than a full border.
static func readout(accent := CYAN, alpha := 0.66, pad := 16) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(GLASS.r, GLASS.g, GLASS.b, alpha)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.35)
	sb.border_width_top = 1
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad - 4
	sb.content_margin_bottom = pad - 4
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A button that keeps its accent tint at rest — for destructive or primary acts.
static func button_filled(text: String, accent := RED, width := 220.0, height := 42.0, font_size := 17) -> Button:
	var b := button(text, accent, width, height, font_size)
	b.add_theme_stylebox_override("normal", nav_box(accent, 0.16, 2))
	b.add_theme_stylebox_override("hover", nav_box(accent, 0.28, 2))
	b.add_theme_stylebox_override("focus", nav_box(accent, 0.22, 3))
	return b


static func small_button(text: String, accent := CYAN, width := 150.0) -> Button:
	return button(text, accent, width, 36.0, 16)


static func stylebox(bg: Color, border: Color, border_width := 1, radius := 3) -> StyleBoxFlat:
	# Console language: square corners everywhere. `radius` is kept for call
	# compatibility but deliberately ignored.
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func panel(accent := CYAN, alpha := 0.94, radius := 6) -> PanelContainer:
	## Borderless glass with a single top hairline; radius kept for API
	## compatibility but the console look is square.
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(GLASS_DEEP.r, GLASS_DEEP.g, GLASS_DEEP.b, maxf(alpha, 0.965))
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.34)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	p.add_theme_stylebox_override("panel", sb)
	return p


static func margin(child: Control, left := 0, top := 0, right := 0, bottom := 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(child)
	return m


static func vbox(separation := 8, alignment := BoxContainer.ALIGNMENT_BEGIN) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	v.alignment = alignment
	return v


static func hbox(separation := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func hsep(color := LINE, width := 1) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, width)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func vsep(color := LINE, width := 1) -> ColorRect:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(width, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func spacer(height := 10.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func spacer_x(width := 10.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func keycap(text: String, accent := CYAN) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := stylebox(Color(0.02, 0.08, 0.10, 0.9), Color(accent.r, accent.g, accent.b, 0.6), 1, 4)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var l := label(text, 15, accent, BODY_BOLD)
	p.add_child(l)
	return p


static func control_row(key: String, description: String, accent := CYAN) -> HBoxContainer:
	var h := hbox(12)
	h.custom_minimum_size = Vector2(0, 30)
	var cap := keycap(key, accent)
	cap.custom_minimum_size = Vector2(105, 26)
	cap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	h.add_child(cap)
	var l := body(description, 18, Color(0.72, 0.85, 0.87))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


static func anchor_full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func format_resources(res: Dictionary) -> String:
	return "%d F  %d C  %d B" % [int(res.get("ferrite", 0)), int(res.get("crystal", 0)), int(res.get("bio", 0))]


static func cost_text(cost: Dictionary) -> String:
	if cost.is_empty():
		return "MAX"
	var parts: Array[String] = []
	for kind in ["ferrite", "crystal", "bio"]:
		if cost.has(kind):
			parts.append("%d %s" % [int(cost[kind]), String(kind).substr(0, 1).to_upper()])
	return "  ".join(parts)


static func vgradient_texture(top: Color, bottom: Color, width := 8, height := 256) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, top)
	grad.set_color(1, bottom)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = width
	tex.height = height
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	return tex


# ---------------------------------------------------------------- controls

static func square_tex(size: int, fill: Color, border := Color(0, 0, 0, 0),
		border_width := 0) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	if border_width > 0:
		for x in size:
			for b in border_width:
				img.set_pixel(x, b, border)
				img.set_pixel(x, size - 1 - b, border)
		for y in size:
			for b in border_width:
				img.set_pixel(b, y, border)
				img.set_pixel(size - 1 - b, y, border)
	return ImageTexture.create_from_image(img)


## A thin console slider: 2px track, accent fill, a tall bar as the grabber.
static func style_slider(s: HSlider, accent := CYAN) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.05, 0.13, 0.15, 0.95)
	track.set_corner_radius_all(0)
	track.content_margin_top = 1
	track.content_margin_bottom = 1
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(accent.r, accent.g, accent.b, 0.70)
	fill.set_corner_radius_all(0)
	fill.content_margin_top = 1
	fill.content_margin_bottom = 1
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var grab := square_tex(8, Color(accent.r, accent.g, accent.b, 0.95))
	s.add_theme_icon_override("grabber", grab)
	s.add_theme_icon_override("grabber_highlight", grab)
	s.add_theme_constant_override("grabber_offset", 0)
	s.custom_minimum_size.y = 22


## A square switch: outlined cell when off, lit cell when on.
static func style_check(cb: CheckButton, accent := CYAN) -> void:
	cb.add_theme_icon_override("checked",
		square_tex(14, Color(accent.r, accent.g, accent.b, 0.92)))
	cb.add_theme_icon_override("checked_disabled",
		square_tex(14, Color(accent.r, accent.g, accent.b, 0.30)))
	cb.add_theme_icon_override("unchecked",
		square_tex(14, Color(0, 0, 0, 0), Color(accent.r, accent.g, accent.b, 0.55), 1))
	cb.add_theme_icon_override("unchecked_disabled",
		square_tex(14, Color(0, 0, 0, 0), Color(0.4, 0.5, 0.52, 0.35), 1))
	cb.add_theme_constant_override("h_separation", 10)


## Hairline scrollbar for archive and settings lists.
static func style_scrollbar(scroll: ScrollContainer, accent := CYAN) -> void:
	var bar := scroll.get_v_scroll_bar()
	if bar == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.02, 0.05, 0.06, 0.55)
	track.set_corner_radius_all(0)
	track.content_margin_left = 2
	track.content_margin_right = 2
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(accent.r, accent.g, accent.b, 0.40)
	grab.set_corner_radius_all(0)
	grab.content_margin_left = 2
	grab.content_margin_right = 2
	var grab_hi := grab.duplicate()
	grab_hi.bg_color = Color(accent.r, accent.g, accent.b, 0.65)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	bar.add_theme_stylebox_override("grabber_pressed", grab_hi)
	bar.custom_minimum_size.x = 6
