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


static func button(text: String, accent := CYAN, width := 300.0, height := 48.0, font_size := 21) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", BODY_BOLD)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color(0.80, 0.95, 0.95))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.35, 0.44, 0.47))
	b.add_theme_stylebox_override("normal", stylebox(Color(0.015, 0.07, 0.09, 0.82), Color(accent.r, accent.g, accent.b, 0.45), 1, 4))
	b.add_theme_stylebox_override("hover", stylebox(Color(0.03, 0.13, 0.16, 0.95), accent, 2, 4))
	b.add_theme_stylebox_override("pressed", stylebox(accent, accent, 2, 4))
	b.add_theme_stylebox_override("focus", stylebox(Color(0, 0, 0, 0), Color(accent.r, accent.g, accent.b, 0.75), 1, 4))
	b.add_theme_stylebox_override("disabled", stylebox(Color(0.02, 0.04, 0.05, 0.55), Color(0.2, 0.28, 0.3, 0.35), 1, 4))
	b.add_theme_constant_override("outline_size", 0)
	b.pressed.connect(func(): AudioManager.play_sfx("click", -4.0))
	b.mouse_entered.connect(func(): AudioManager.play_sfx("hover", -16.0, 1.1, 0.02))
	return b


static func small_button(text: String, accent := CYAN, width := 150.0) -> Button:
	return button(text, accent, width, 38.0, 17)


static func stylebox(bg: Color, border: Color, border_width := 1, radius := 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func panel(accent := CYAN, alpha := 0.94, radius := 6) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := stylebox(Color(PANEL_BG.r, PANEL_BG.g, PANEL_BG.b, alpha), Color(accent.r, accent.g, accent.b, 0.55), 1, radius)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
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
