class_name AbyssBackground
extends Control
## Baked pixel-art abyss backdrop with a touch of animated life.

const TEX := preload("res://assets/textures/menu_bg.png")

var time := 0.0
var _bubbles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 90210
	for i in 26:
		_bubbles.append({
			"p": Vector2(_rng.randf(), _rng.randf()),
			"r": _rng.randf_range(0.8, 3.6),
			"spd": _rng.randf_range(0.012, 0.045),
			"ph": _rng.randf_range(0.0, TAU),
			"amp": _rng.randf_range(2.0, 12.0),
			"a": _rng.randf_range(0.05, 0.22),
		})
	set_process(true)


func _process(delta: float) -> void:
	time += delta
	for b in _bubbles:
		var bp: Vector2 = b["p"]
		bp.y -= float(b["spd"]) * delta
		if bp.y < -0.05:
			bp.y = 1.05
			bp.x = _rng.randf()
		b["p"] = bp
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x < 4.0 or s.y < 4.0:
		return
	draw_texture_rect(TEX, Rect2(Vector2.ZERO, s), false)
	# Moving light shafts.
	for i in 4:
		var x := s.x * (0.08 + 0.18 * i) + sin(time * 0.07 + i) * 24.0
		var w := s.x * (0.04 + 0.02 * (i % 3))
		var pts := PackedVector2Array([
			Vector2(x, 0), Vector2(x + w, 0),
			Vector2(x + w * 2.8 + 90, s.y * 0.9), Vector2(x + w * 1.3 - 36, s.y * 0.9),
		])
		draw_colored_polygon(pts, Color(0.5, 1.0, 1.0, 0.010))
	# Rising bubbles.
	for b in _bubbles:
		var p: Vector2 = b["p"]
		var bpos := Vector2(p.x * s.x + sin(time * 0.7 + float(b["ph"])) * float(b["amp"]), p.y * s.y)
		var r: float = b["r"]
		draw_circle(bpos + Vector2(-r * 0.25, -r * 0.25), r * 0.25, Color(0.8, 1.0, 1.0, float(b["a"]) * 0.7))
		draw_arc(bpos, r, 0.0, TAU, 10, Color(0.6, 0.95, 1.0, float(b["a"])), 1.0, true)
	# Sonar sweep on the right.
	var c := Vector2(s.x * 0.73, s.y * 0.44)
	var dial_r := minf(s.x, s.y) * 0.29
	var sweep := fmod(time * 0.5, TAU)
	for i in 12:
		var a0 := sweep - i * 0.05
		var alpha := (1.0 - i / 12.0) * 0.045
		draw_arc(c, dial_r, a0 - 0.04, a0, 4, Color(0.5, 1.0, 1.0, alpha), 2.0, true)
