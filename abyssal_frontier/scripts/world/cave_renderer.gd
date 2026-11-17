class_name CaveRenderer
extends Node2D
## Paints the trench: floor strata, rock walls, bioluminescent flora and hazards.

var gen: LevelGenerator
var info: Dictionary
var _wall_runs: Array[Dictionary] = []
var _speckles: Array[Dictionary] = []
var _flora: Array[Dictionary] = []
var _cracks: Array[Dictionary] = []
var _lava: Array[Dictionary] = []
var _top_edges: Array[Dictionary] = []
var _bottom_edges: Array[Dictionary] = []
var _ribs: Array[Dictionary] = []
var _craters: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(level: LevelGenerator, sector_info: Dictionary) -> void:
	gen = level
	info = sector_info
	_rng.seed = 1337 + level.sector * 977
	_build()


func _build() -> void:
	_wall_runs.clear()
	_speckles.clear()
	_flora.clear()
	_cracks.clear()
	_lava.clear()
	_top_edges.clear()
	_bottom_edges.clear()
	_ribs.clear()
	_craters.clear()
	var cell := LevelGenerator.CELL
	var w := gen.width
	var h := gen.height

	for y in h:
		var x := 0
		while x < w:
			if gen.is_floor(x, y):
				x += 1
				continue
			var start := x
			while x < w and gen.is_floor(x, y) == false:
				x += 1
			var run := Rect2(start * cell, y * cell, (x - start) * cell, cell)
			var exposed_top := false
			var exposed_bottom := false
			var exposed_left := false
			var exposed_right := false
			for xx in range(start, x):
				if gen.is_floor(xx, y - 1):
					exposed_top = true
				if gen.is_floor(xx, y + 1):
					exposed_bottom = true
			if gen.is_floor(start - 1, y):
				exposed_left = true
			if gen.is_floor(x, y):
				exposed_right = true
			_wall_runs.append({
				"r": run, "top": exposed_top, "bottom": exposed_bottom,
				"left": exposed_left, "right": exposed_right, "seed": _rng.randf(),
			})

	for y in h:
		for x in w:
			if not gen.is_floor(x, y):
				continue
			var p := Vector2(x, y) * cell
			# Sand / sediment speckles.
			if _rng.randf() < 0.24:
				_speckles.append({
					"p": p + Vector2(_rng.randf_range(4, cell - 4), _rng.randf_range(4, cell - 4)),
					"r": _rng.randf_range(0.6, 2.4),
					"a": _rng.randf_range(0.03, 0.13),
					"seed": _rng.randf(),
				})
			# Exposed wall cell top edges.
			if gen.is_wall(x, y - 1):
				_top_edges.append({"p": p, "seed": _rng.randf()})
			if gen.is_wall(x, y + 1):
				_bottom_edges.append({"p": p, "seed": _rng.randf()})
			# Cave flora hugs walls.
			var wall_neighbors := 0
			var dir := Vector2i.ZERO
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if gen.is_wall(x + d.x, y + d.y):
					wall_neighbors += 1
					if _rng.randf() < 0.5:
						dir = d
			if wall_neighbors > 0 and _rng.randf() < 0.20 * float(info.get("flora", 1.0)):
				var kind := _pick_flora_kind()
				_flora.append({
					"p": p + Vector2(_rng.randf_range(8, cell - 8), _rng.randf_range(8, cell - 8)),
					"kind": kind,
					"h": _rng.randf_range(14, 40),
					"seed": _rng.randf(),
					"phase": _rng.randf() * TAU,
					"lean": _rng.randf_range(-0.35, 0.35),
					"dir": dir,
				})
			# Glowing lava fissures in the volcanic rift.
			if (gen.sector == 2 or gen.sector == 4) and _rng.randf() < (0.012 if gen.sector == 2 else 0.030):
				_lava.append({"p": p + Vector2(cell * 0.5, cell * 0.5), "seed": _rng.randf()})
			# Ancient ribs.
			if _rng.randf() < 0.0018:
				_ribs.append({"p": p, "rot": _rng.randf_range(-0.8, 0.8), "scale": _rng.randf_range(0.7, 1.4)})
			# Sediment craters.
			if _rng.randf() < 0.007:
				_craters.append({
					"p": p + Vector2(_rng.randf_range(10, cell - 10), _rng.randf_range(10, cell - 10)),
					"r": _rng.randf_range(8, 20),
					"a": _rng.randf_range(0.03, 0.08),
				})

	# Wall cracks.
	for run in _wall_runs:
		if _rng.randf() < 0.30:
			var r: Rect2 = run["r"]
			var cx := r.position.x + _rng.randf_range(10, maxf(12, r.size.x - 10))
			var cy := r.position.y + _rng.randf_range(8, cell - 8)
			_cracks.append({
				"a": Vector2(cx, cy),
				"b": Vector2(cx + _rng.randf_range(-14, 14), cy + _rng.randf_range(8, 20)),
				"c": Vector2(cx + _rng.randf_range(-22, 22), cy + _rng.randf_range(20, 34)),
				"seed": _rng.randf(),
			})


func _hash01(n: float) -> float:
	var x := sin(n) * 43758.5453
	return x - floorf(x)


func _pick_flora_kind() -> String:
	var roll := _rng.randf()
	match gen.sector:
		0:
			return "kelp" if roll < 0.7 else "coral"
		1:
			return "kelp" if roll < 0.35 else ("coral" if roll < 0.65 else "bulb")
		2:
			return "vent" if roll < 0.45 else ("coral" if roll < 0.8 else "bulb")
		3:
			return "bulb" if roll < 0.65 else "crystal"
		_:
			return "crystal" if roll < 0.6 else "bulb"


func _draw() -> void:
	if gen == null:
		return
	var water: Color = info.get("water", Color(0.01, 0.04, 0.06))
	var base: Color = info.get("base", Color(0.03, 0.12, 0.16))
	var rock: Color = info.get("rock", Color(0.08, 0.2, 0.22))
	var accent: Color = info.get("accent", UI.CYAN)
	var rect := gen.world_rect()

	# Solid rock beyond the playable bounds so the camera can breathe at the edges.
	draw_rect(Rect2(-800, -800, rect.size.x + 1600, rect.size.y + 1600), rock.darkened(0.38))
	draw_rect(rect.grow(26.0), Color(accent.r, accent.g, accent.b, 0.05), false, 3.0)

	# Floor gradient.
	draw_rect(rect, water)
	var bands := 26
	for i in bands:
		var f := float(i) / float(bands - 1)
		var c := water.lerp(base, pow(f, 1.4) * 0.9)
		draw_rect(Rect2(0, rect.size.y * f, rect.size.x, rect.size.y / bands + 1.0), c)

	# Faint current lines.
	for i in 10:
		var y := rect.size.y * (i + 0.5) / 10.0
		var pts := PackedVector2Array()
		for j in 17:
			var x := rect.size.x * j / 16.0
			pts.append(Vector2(x, y + sin(j * 0.7 + i * 1.3) * 16.0))
		draw_polyline(pts, Color(accent.r, accent.g, accent.b, 0.012), 1.0, true)

	# Craters and sediment scars.
	for c in _craters:
		var cp: Vector2 = c["p"]
		var cr: float = c["r"]
		draw_circle(cp, cr, Color(0.0, 0.02, 0.03, c["a"]))
		draw_arc(cp, cr, 0.2, PI * 1.1, 16, Color(accent.r, accent.g, accent.b, 0.04), 1.5, true)

	# Sediment speckles.
	for s in _speckles:
		var c2: Color = base.lightened(0.25)
		draw_circle(s["p"], s["r"], Color(c2.r, c2.g, c2.b, s["a"]))

	# Lava fissures.
	for l in _lava:
		var p: Vector2 = l["p"]
		var a := Color(1.0, 0.42, 0.12, 0.55) if gen.sector == 2 else Color(0.9, 0.22, 0.42, 0.55)
		var glow_col := Color(1.0, 0.25, 0.05, 0.045) if gen.sector == 2 else Color(1.0, 0.15, 0.4, 0.05)
		draw_circle(p, 26.0, glow_col)
		draw_circle(p, 12.0, Color(a.r, a.g, a.b, 0.10))
		var pts := PackedVector2Array([p + Vector2(-18, 10), p + Vector2(-6, 2), p + Vector2(4, -6), p + Vector2(18, -14)])
		draw_polyline(pts, a, 2.0, true)
		draw_polyline(pts, Color(1.0, 0.8, 0.4, 0.22), 4.0, true)

	# Rubble and bones.
	for r in _ribs:
		draw_set_transform(r["p"] + Vector2(24, 24), r["rot"], Vector2(r["scale"], r["scale"]))
		var bone := Color(0.62, 0.68, 0.63, 0.16)
		for i in 4:
			draw_arc(Vector2(i * 7 - 10, 0), 16.0 + i * 2.0, PI * 0.15, PI * 0.95, 12, bone, 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Wall bodies.
	for run in _wall_runs:
		var rr: Rect2 = run["r"]
		var v := float(run["seed"])
		var shade := rock.darkened(0.13 + v * 0.06)
		draw_rect(rr, shade)
		# Strata banding.
		draw_rect(Rect2(rr.position, Vector2(rr.size.x, 3)), rock.darkened(0.02))
		if v > 0.62:
			draw_rect(Rect2(rr.position + Vector2(0, rr.size.y * 0.62), Vector2(rr.size.x, 2)), rock.darkened(0.24))
		# Mottled stone patches.
		for k in 4:
			var h1 := _hash01(v * 91.7 + k * 7.31)
			var h2 := _hash01(v * 37.2 + k * 3.17 + 1.7)
			var h3 := _hash01(v * 11.3 + k * 5.9 + 3.3)
			var bp := rr.position + Vector2(h1 * rr.size.x, 14.0 + h2 * 22.0)
			var br := 5.0 + h3 * 11.0
			var blot := rock.darkened(0.05 + h3 * 0.18)
			draw_circle(bp, br, Color(blot.r, blot.g, blot.b, 0.35))
		for k in 2:
			var sx := rr.position.x + _hash01(v * 51.0 + k * 9.1) * rr.size.x
			var sy := rr.position.y + 8.0 + _hash01(v * 73.0 + k * 4.7) * 30.0
			draw_circle(Vector2(sx, sy), 1.6, Color(0.55, 0.8, 0.78, 0.10))
		# Organic bulges along exposed edges.
		if run["top"]:
			var bx: float = rr.position.x
			while bx < rr.position.x + rr.size.x:
				var rr2 := _rng.randf_range(12.0, 24.0)
				draw_circle(Vector2(bx + rr2, rr.position.y + 26.0), rr2 * 0.9, shade)
				bx += rr2 * 1.6
		if run["bottom"]:
			var bx2: float = rr.position.x
			while bx2 < rr.position.x + rr.size.x:
				var rr3 := _rng.randf_range(10.0, 22.0)
				draw_circle(Vector2(bx2 + rr3, rr.position.y + rr.size.y - 24.0), rr3 * 0.85, shade.darkened(0.06))
				bx2 += rr3 * 1.7
		# Cracks.
		for c in _cracks:
			if rr.has_point(c["a"]):
				draw_polyline(PackedVector2Array([c["a"], c["b"], c["c"]]), rock.darkened(0.45), 1.4, true)

	# Exposed edges: light rim + glow.
	for e in _top_edges:
		var p: Vector2 = e["p"]
		var jitter := float(e["seed"]) * 4.0
		draw_line(p + Vector2(0, 2 + jitter), p + Vector2(LevelGenerator.CELL, 2 + jitter), rock.lightened(0.30), 2.0)
		draw_line(p + Vector2(0, 5 + jitter), p + Vector2(LevelGenerator.CELL, 5 + jitter), Color(accent.r, accent.g, accent.b, 0.14), 5.0)
		if float(e["seed"]) > 0.72:
			draw_circle(p + Vector2(LevelGenerator.CELL * 0.5, 6), 10.0, Color(accent.r, accent.g, accent.b, 0.05))
	for e in _bottom_edges:
		var p2: Vector2 = e["p"]
		var jitter2 := float(e["seed"]) * 3.0
		draw_line(p2 + Vector2(0, LevelGenerator.CELL - 3 - jitter2), p2 + Vector2(LevelGenerator.CELL, LevelGenerator.CELL - 3 - jitter2), rock.darkened(0.35), 2.0)
		draw_line(p2 + Vector2(0, LevelGenerator.CELL - 6 - jitter2), p2 + Vector2(LevelGenerator.CELL, LevelGenerator.CELL - 6 - jitter2), Color(accent.r, accent.g, accent.b, 0.05), 4.0)

	# Flora.
	for f in _flora:
		_draw_flora(f, accent)

	# Glowing arena rings at the Core.
	if gen.sector == 4:
		var center := gen.world_pos(gen.boss_cell)
		for i in range(1, 6):
			draw_arc(center, 140.0 * i, 0.0, TAU, 96, Color(accent.r, accent.g, accent.b, 0.065), 3.0, true)
		draw_circle(center, 560.0, Color(accent.r, accent.g, accent.b, 0.025))
		for i in 12:
			var ang := TAU * i / 12.0 + 0.2
			var pnt := center + Vector2(cos(ang), sin(ang)) * (260.0 + (i % 3) * 90.0)
			draw_circle(pnt, 26.0, Color(1.0, 0.2, 0.3, 0.05))
			draw_circle(pnt, 7.0, Color(1.0, 0.35, 0.3, 0.20))

	# A faint caustic glow at the top of shallow sectors.
	if gen.sector <= 1:
		for i in 8:
			var y := rect.size.y * (i + 0.3) / 8.0
			draw_rect(Rect2(0, y, rect.size.x, 2.0), Color(0.5, 1.0, 1.0, 0.012))


func _draw_flora(f: Dictionary, accent: Color) -> void:
	var p: Vector2 = f["p"]
	var h: float = f["h"]
	var phase: float = f["phase"]
	var seed_v: float = f["seed"]
	var lean: float = f["lean"]
	var kind: String = f["kind"]
	var dir: Vector2i = f["dir"]
	var off := Vector2(dir) * 8.0
	match kind:
		"kelp":
			var c := Color(0.15, 0.55, 0.38, 0.55)
			var pts := PackedVector2Array()
			for i in 7:
				var t := float(i) / 6.0
				pts.append(p + off + Vector2(sin(t * 2.6 + phase) * 5.0 + lean * h * t, -h * t))
			draw_polyline(pts, c, 2.0, true)
			for i in range(1, 6):
				var q := pts[i]
				draw_circle(q + Vector2(3, 0), 3.0, Color(0.2, 0.7, 0.5, 0.30))
		"coral":
			var c2 := Color(0.85, 0.35, 0.45, 0.5) if gen.sector < 3 else Color(0.6, 0.4, 1.0, 0.55)
			for i in 4:
				var ang := -PI * 0.5 + (i - 1.5) * 0.28 + lean
				var tip := p + off + Vector2(cos(ang), sin(ang)) * h * (0.6 + seed_v * 0.4)
				draw_line(p + off, tip, c2, 2.0)
				draw_circle(tip, 2.4, Color(c2.r, c2.g, c2.b, 0.75))
		"bulb":
			var stalk := Color(0.25, 0.55, 0.55, 0.5)
			var tip := p + off + Vector2(sin(phase) * 4.0 + lean * h, -h)
			draw_line(p + off, tip, stalk, 1.6)
			var glow := Color(accent.r, accent.g, accent.b, 0.10)
			draw_circle(tip, 12.0, glow)
			draw_circle(tip, 4.0, Color(accent.r * 1.2, accent.g * 1.2, accent.b * 1.2, 0.85))
			draw_circle(tip, 1.6, Color(1, 1, 1, 0.9))
		"crystal":
			var c3 := Color(accent.r, accent.g, accent.b, 0.75)
			var tip2 := p + off + Vector2(lean * 5.0, -h)
			draw_colored_polygon(PackedVector2Array([
				p + off + Vector2(-5, 0), p + off + Vector2(4, 0), tip2
			]), Color(c3.r, c3.g, c3.b, 0.32))
			draw_polyline(PackedVector2Array([p + off + Vector2(-5, 0), tip2, p + off + Vector2(4, 0)]), c3, 1.5, true)
			draw_circle(tip2, 5.0, Color(accent.r, accent.g, accent.b, 0.10))
		"vent":
			var mound := Color(0.25, 0.12, 0.10, 0.9)
			draw_colored_polygon(PackedVector2Array([
				p + Vector2(-16, 6), p + Vector2(16, 6), p + Vector2(5, -10), p + Vector2(-6, -10)
			]), mound)
			draw_circle(p + Vector2(0, -10), 18.0, Color(1.0, 0.4, 0.1, 0.05))
			draw_circle(p + Vector2(0, -10), 6.0, Color(1.0, 0.55, 0.18, 0.18))
