class_name MarineSnow
extends Control
## Screen-space marine snow and drifting bubbles for atmosphere.

var tint := Color(0.6, 0.9, 1.0)
var _time := 0.0
var _motes: Array[Dictionary] = []
var _bubbles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 4471
	for i in 110:
		_motes.append({
			"p": Vector2(_rng.randf(), _rng.randf()),
			"r": _rng.randf_range(0.4, 1.9),
			"spd": _rng.randf_range(0.005, 0.03),
			"a": _rng.randf_range(0.05, 0.32),
			"ph": _rng.randf() * TAU,
		})
	for i in 18:
		_bubbles.append({
			"p": Vector2(_rng.randf(), _rng.randf()),
			"r": _rng.randf_range(1.5, 5.0),
			"spd": _rng.randf_range(0.02, 0.06),
			"ph": _rng.randf() * TAU,
			"a": _rng.randf_range(0.05, 0.18),
		})
	size = get_viewport().get_visible_rect().size
	get_viewport().size_changed.connect(func(): size = get_viewport().get_visible_rect().size)
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	for m in _motes:
		var p: Vector2 = m["p"]
		p.y -= float(m["spd"]) * delta
		if p.y < -0.02:
			p.y = 1.02
			p.x = _rng.randf()
		m["p"] = p
	for b in _bubbles:
		var p2: Vector2 = b["p"]
		p2.y -= float(b["spd"]) * delta
		if p2.y < -0.03:
			p2.y = 1.03
			p2.x = _rng.randf()
		b["p"] = p2
	queue_redraw()


func _draw() -> void:
	var s := size
	for m in _motes:
		var p: Vector2 = m["p"]
		var sp := Vector2(p.x * s.x + sin(_time * 0.5 + float(m["ph"])) * 7.0, p.y * s.y)
		draw_circle(sp, m["r"], Color(tint.r, tint.g, tint.b, m["a"]))
	for b in _bubbles:
		var p2: Vector2 = b["p"]
		var bp := Vector2(p2.x * s.x + sin(_time * 0.8 + float(b["ph"])) * 9.0, p2.y * s.y)
		var r: float = b["r"]
		draw_arc(bp, r, 0.0, TAU, 12, Color(tint.r, tint.g, tint.b, float(b["a"])), 1.0, true)
		draw_circle(bp + Vector2(-r * 0.3, -r * 0.3), r * 0.25, Color(1, 1, 1, float(b["a"]) * 0.5))
