class_name AbyssBackground
extends Control
## Animated abyssal backdrop used by menus and overlays.

var time := 0.0
var _bubbles: Array[Dictionary] = []
var _motes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 90210
	for i in 46:
		_bubbles.append({
			"p": Vector2(_rng.randf(), _rng.randf()),
			"r": _rng.randf_range(0.7, 4.2),
			"spd": _rng.randf_range(0.012, 0.05),
			"ph": _rng.randf_range(0.0, TAU),
			"amp": _rng.randf_range(2.0, 14.0),
			"a": _rng.randf_range(0.06, 0.3),
		})
	for i in 90:
		_motes.append({
			"p": Vector2(_rng.randf(), _rng.randf()),
			"r": _rng.randf_range(0.5, 1.6),
			"spd": _rng.randf_range(0.002, 0.014),
			"a": _rng.randf_range(0.05, 0.35),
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
	for m in _motes:
		var mp: Vector2 = m["p"]
		mp.y -= float(m["spd"]) * delta
		if mp.y < -0.02:
			mp.y = 1.02
			mp.x = _rng.randf()
		m["p"] = mp
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x < 4.0 or s.y < 4.0:
		return
	var top := Color(0.020, 0.075, 0.105)
	var bottom := Color(0.004, 0.012, 0.02)
	for i in 36:
		var f := float(i) / 35.0
		var c := top.lerp(bottom, pow(f, 0.75))
		draw_rect(Rect2(0, s.y * f, s.x, s.y / 35.0 + 1.0), c)

	# Distant light shafts.
	for i in 6:
		var x := s.x * (0.08 + 0.16 * i) + sin(time * 0.08 + i) * 26.0
		var w := s.x * (0.035 + 0.025 * (i % 3))
		var a := 0.010 + 0.005 * sin(time * 0.2 + i * 1.7)
		var pts := PackedVector2Array([
			Vector2(x, 0), Vector2(x + w, 0),
			Vector2(x + w * 3.2 + 90, s.y * 0.92), Vector2(x + w * 1.4 - 40, s.y * 0.92),
		])
		draw_colored_polygon(pts, Color(0.45, 0.95, 1.0, maxf(0.0, a)))

	# Sonar dial on the right.
	var c := Vector2(s.x * 0.79, s.y * 0.46)
	var dial_r := minf(s.x, s.y) * 0.30
	for i in range(1, 5):
		var rr := dial_r * i / 4.0
		draw_arc(c, rr, 0.0, TAU, 96, Color(0.35, 0.9, 0.9, 0.045), 1.0, true)
	draw_arc(c, dial_r, 0.0, TAU, 128, Color(0.4, 1.0, 1.0, 0.10), 1.5, true)
	for i in 16:
		var ang := TAU * i / 16.0
		var l := 6.0 if i % 4 == 0 else 3.0
		draw_line(c + Vector2(cos(ang), sin(ang)) * (dial_r - l), c + Vector2(cos(ang), sin(ang)) * dial_r, Color(0.4, 1.0, 1.0, 0.16), 1.0)
	# Radar sweep.
	var sweep := fmod(time * 0.55, TAU)
	for i in 18:
		var a0 := sweep - i * 0.035
		var alpha := (1.0 - i / 18.0) * 0.06
		draw_arc(c, dial_r, a0 - 0.03, a0, 4, Color(0.5, 1.0, 1.0, alpha), 2.0, true)
	# Blips.
	for i in 5:
		var ang := time * 0.1 + i * 1.9
		var rr := dial_r * (0.25 + 0.6 * fmod(float(i) * 0.37 + 0.2, 1.0))
		var bp := c + Vector2(cos(ang), sin(ang)) * rr
		var pulse := 0.5 + 0.5 * sin(time * 1.5 + i)
		draw_circle(bp, 2.0 + pulse * 2.0, Color(0.5, 1.0, 0.92, 0.08 + pulse * 0.16))
		draw_circle(bp, 1.4, Color(0.6, 1.0, 0.95, 0.25 + pulse * 0.4))

	# Trench ridge silhouette.
	var ridge := PackedVector2Array()
	ridge.append(Vector2(0, s.y))
	for i in 33:
		var x := s.x * i / 32.0
		var y := s.y * 0.86 + sin(i * 0.7) * 18.0 + sin(i * 0.23 + 1.0) * 42.0
		ridge.append(Vector2(x, y))
	ridge.append(Vector2(s.x, s.y))
	draw_colored_polygon(ridge, Color(0.003, 0.010, 0.017, 0.92))
	var ridge2 := PackedVector2Array()
	ridge2.append(Vector2(0, s.y))
	for i in 41:
		var x2 := s.x * i / 40.0
		var y2 := s.y * 0.93 + sin(i * 0.5 + 2.4) * 12.0 + sin(i * 0.19) * 24.0
		ridge2.append(Vector2(x2, y2))
	ridge2.append(Vector2(s.x, s.y))
	draw_colored_polygon(ridge2, Color(0.001, 0.004, 0.008, 0.95))

	# Bubbles.
	for b in _bubbles:
		var p: Vector2 = b["p"]
		var bp := Vector2(p.x * s.x + sin(time * 0.7 + b["ph"]) * b["amp"], p.y * s.y)
		var r: float = b["r"]
		draw_circle(bp, r, Color(0.6, 0.95, 1.0, b["a"] * 0.35))
		draw_arc(bp, r, 0.0, TAU, 12, Color(0.7, 1.0, 1.0, b["a"]), 1.0, true)
	# Marine snow.
	for m in _motes:
		var mp: Vector2 = m["p"]
		draw_circle(Vector2(mp.x * s.x, mp.y * s.y), m["r"], Color(0.7, 0.95, 1.0, m["a"]))

	# Scanlines.
	for y in range(0, int(s.y), 4):
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(0, 0, 0, 0.055), 1.0)
	# Vignette approximations.
	for i in 10:
		var a := 0.035 - i * 0.003
		draw_rect(Rect2(0, 0, s.x, 8 + i * 7), Color(0.0, 0.006, 0.01, a))
		draw_rect(Rect2(0, s.y - (8 + i * 7), s.x, 8 + i * 7), Color(0.0, 0.006, 0.01, a))
