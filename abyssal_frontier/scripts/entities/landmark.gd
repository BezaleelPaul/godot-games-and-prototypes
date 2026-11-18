class_name Landmark
extends Node2D
## A large biome landmark: kelp spires, coral arches, thermal chimneys, giant
## fossils, crystal formations or a leviathan skeleton. Pure set dressing with
## a slow idle animation; drawn procedurally to match the pixel style.

var world = null
var style := "arch"
var place_name := ""
var place_id := ""
var discovered := false
var _time := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 1
	_rng.randomize()
	_time = _rng.randf() * 10.0
	rotation = _rng.randf_range(-0.05, 0.05)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	match style:
		"kelp":
			_draw_kelp()
		"reef":
			_draw_reef()
		"rift":
			_draw_rift()
		"river":
			_draw_fossil()
		"void":
			_draw_skeleton()
		"crystal":
			_draw_crystal()
		"core":
			_draw_core()
		"city":
			_draw_city()
		_:
			_draw_arch()


func _draw_kelp() -> void:
	var sway := sin(_time * 0.55) * 10.0
	for i in 5:
		var x := -80.0 + i * 40.0
		var h := 170.0 + (i % 3) * 40.0
		var tip := Vector2(x + sway * (0.4 + i * 0.12), 16.0 - h)
		draw_line(Vector2(x, 18), tip, Color(0.10, 0.30, 0.14), 6.0)
		draw_line(Vector2(x, 18), tip, Color(0.18, 0.45, 0.22), 2.0)
		for k in 4:
			var t := 0.25 + k * 0.18
			var p := Vector2(x, 18).lerp(tip, t)
			var side := 1.0 if k % 2 == 0 else -1.0
			draw_line(p, p + Vector2(side * (20.0 + sway * 0.3), -12.0), Color(0.20, 0.55, 0.26, 0.85), 2.5)
		draw_circle(tip, 4.0, Color(0.55, 1.0, 0.6, 0.16))


func _draw_reef() -> void:
	var l := Vector2(-70, 24)
	var r := Vector2(70, 24)
	var top := Vector2(0, -120)
	var coral := Color(0.36, 0.55, 0.62)
	var glow := Color(0.45, 0.85, 1.0)
	# Coral arch.
	draw_colored_polygon(PackedVector2Array([l, top + Vector2(-26, 8), top + Vector2(26, 8), r]), Color(0.12, 0.20, 0.24))
	draw_line(l, top, coral, 10.0)
	draw_line(r, top, coral, 10.0)
	for i in 6:
		var ang := PI + i * PI / 5.0
		var p := top + Vector2(cos(ang) * 34.0, sin(ang) * 20.0)
		draw_circle(p, 5.0 + (i % 2) * 2.0, Color(glow.r, glow.g, glow.b, 0.12))
	# Sea fans at the feet.
	for i in 4:
		var x := -58.0 + i * 36.0
		for k in 3:
			var a := -PI * 0.5 + (k - 1) * 0.5
			draw_line(Vector2(x, 24), Vector2(x + cos(a) * 26.0, 24 + sin(a) * 34.0), Color(0.35, 0.65, 0.62, 0.5), 1.5)


func _draw_rift() -> void:
	var pulsate := 0.5 + 0.5 * sin(_time * 1.8)
	var hot := Color(1.0, 0.45, 0.18)
	# Chimney.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-56, 24), Vector2(56, 24), Vector2(24, -120), Vector2(-22, -124),
	]), Color(0.17, 0.08, 0.07))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -124), Vector2(24, -120), Vector2(18, -140), Vector2(-16, -142),
	]), Color(0.24, 0.11, 0.09))
	# Glowing cracks.
	for i in 7:
		var x := -46.0 + i * 14.0
		var y := 10.0 - (i % 3) * 34.0
		draw_line(Vector2(x, y), Vector2(x + 5, y - 18), Color(hot.r, hot.g, hot.b, 0.30 + pulsate * 0.35), 2.0)
	# Plume and glow.
	draw_circle(Vector2(0, -136), 46.0 + pulsate * 12.0, Color(hot.r, hot.g, hot.b, 0.05 + pulsate * 0.04))
	draw_circle(Vector2(0, -144), 16.0, Color(1.0, 0.7, 0.3, 0.10 + pulsate * 0.1))
	for i in 5:
		var ey := -150.0 - i * 16.0
		draw_circle(Vector2(sin(_time * 1.1 + i) * 8.0, ey), 3.5, Color(hot.r, hot.g, hot.b, 0.12))


func _draw_fossil() -> void:
	var bone := Color(0.62, 0.60, 0.48)
	var dim := Color(0.42, 0.40, 0.32)
	# Ribcage half-buried in the brine.
	draw_line(Vector2(-150, 20), Vector2(120, 14), dim, 8.0)
	for i in 6:
		var x := -130.0 + i * 42.0
		draw_arc(Vector2(x, 18), 46.0 + (i % 3) * 8.0, PI * 1.02, PI * 1.98, 10, bone, 5.0)
	# Skull.
	draw_circle(Vector2(150, -2), 30.0, dim)
	draw_circle(Vector2(150, -2), 26.0, bone)
	draw_circle(Vector2(160, -8), 7.0, Color(0.05, 0.06, 0.05))
	for i in 4:
		draw_line(Vector2(128 + i * 5, 16), Vector2(128 + i * 5, 30), bone, 3.0)
	# Brine sheen.
	draw_rect(Rect2(-190, 22, 380, 6), Color(0.55, 0.75, 0.45, 0.10))


func _draw_skeleton() -> void:
	var bone := Color(0.56, 0.52, 0.62)
	var dim := Color(0.36, 0.33, 0.44)
	# Spine.
	draw_line(Vector2(-210, 12), Vector2(210, -18), dim, 12.0)
	for i in 10:
		var t := float(i) / 9.0
		var p := Vector2(-210, 12).lerp(Vector2(210, -18), t)
		draw_circle(p, 6.0, bone)
		# Ribs curving down into the rock.
		if i % 2 == 0:
			draw_arc(p, 54.0 + (i % 3) * 10.0, PI * 1.12, PI * 1.9, 12, bone, 4.0)
	# Skull at the far end.
	draw_circle(Vector2(-232, 16), 30.0, dim)
	draw_circle(Vector2(-232, 16), 25.0, bone)
	draw_circle(Vector2(-244, 10), 7.0, Color(0.10, 0.05, 0.14))
	# Faint violet bloom — something still resonates in the bones.
	draw_circle(Vector2(-232, 16), 56.0, Color(0.55, 0.4, 1.0, 0.035))


func _draw_crystal() -> void:
	var glow := Color(0.55, 1.0, 0.95)
	var shake := 0.5 + 0.5 * sin(_time * 1.3)
	var heights := [90.0, 130.0, 210.0, 150.0, 104.0]
	for i in 5:
		var x := -88.0 + i * 44.0
		var h: float = heights[i]
		var w := 16.0 + (i % 2) * 6.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - w, 24), Vector2(x - w * 0.5, 24 - h * 0.72),
			Vector2(x, 24 - h), Vector2(x + w * 0.5, 24 - h * 0.68), Vector2(x + w, 24),
		]), Color(0.16, 0.38, 0.44, 0.92))
		draw_line(Vector2(x, 24), Vector2(x, 24 - h), Color(0.55, 0.95, 1.0, 0.35), 1.5)
		draw_circle(Vector2(x, 24 - h * 0.94), 5.0, Color(glow.r, glow.g, glow.b, 0.15 + shake * 0.2))
	draw_circle(Vector2(0, -60), 150.0, Color(glow.r, glow.g, glow.b, 0.02 + shake * 0.02))
	# Base rubble.
	for i in 6:
		draw_circle(Vector2(-110.0 + i * 44.0, 26.0), 5.0, Color(0.14, 0.30, 0.36, 0.9))


func _draw_core() -> void:
	var hot := Color(1.0, 0.35, 0.4)
	var pulsate := 0.5 + 0.5 * sin(_time * 1.1)
	# Obsidian pillars ringing the warden's door.
	for i in 4:
		var x := -96.0 + i * 64.0
		var h := 140.0 + (i % 2) * 60.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 18, 24), Vector2(x - 10, 24 - h), Vector2(x + 10, 24 - h), Vector2(x + 18, 24),
		]), Color(0.20, 0.07, 0.10))
		draw_line(Vector2(x, 24), Vector2(x, 22 - h), Color(hot.r, hot.g, hot.b, 0.18 + pulsate * 0.16), 2.0)
	draw_circle(Vector2(0, -40), 120.0, Color(hot.r, hot.g, hot.b, 0.025 + pulsate * 0.02))


func _draw_city() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 1.4)
	var hull := Color(0.10, 0.20, 0.28)
	var dark := Color(0.05, 0.10, 0.15)
	var glass := Color(0.20, 0.55, 0.68)
	var neon := Color(0.35, 1.0, 0.95)
	var warm := Color(1.0, 0.72, 0.36)
	# Submerged glow.
	draw_circle(Vector2(0, 10), 190.0, Color(neon.r, neon.g, neon.b, 0.02 + 0.012 * pulse))
	# Platform.
	draw_rect(Rect2(-160, 18, 320, 14), dark)
	draw_line(Vector2(-160, 18), Vector2(160, 18), glass, 2.0)
	# Towers: [x, height, width].
	var towers := [[-118.0, 110.0, 30.0], [-76.0, 186.0, 24.0], [-34.0, 250.0, 40.0],
		[18.0, 160.0, 28.0], [62.0, 214.0, 34.0], [112.0, 126.0, 26.0]]
	for t in towers:
		var x: float = t[0]
		var h: float = t[1]
		var w: float = t[2]
		draw_rect(Rect2(x - w * 0.5, 18.0 - h, w, h), hull)
		draw_rect(Rect2(x - w * 0.5, 18.0 - h, w, 5.0), glass)
		var rows := int(h / 16.0)
		for r in rows:
			for c in 2:
				var lit := 0.35 + 0.65 * absf(sin(_time * 0.8 + r * 1.7 + x))
				var wc := neon if (r + c) % 3 != 0 else warm
				var wx := x - w * 0.28 + c * w * 0.5
				draw_rect(Rect2(wx, 18.0 - h + 12.0 + r * 14.0, 3.0, 4.0),
					Color(wc.r, wc.g, wc.b, 0.30 + 0.45 * lit))
		# Roof beacon.
		draw_circle(Vector2(x, 16.0 - h), 2.0, Color(warm.r, warm.g, warm.b, 0.8))
	# Domes.
	draw_arc(Vector2(-34, 18.0 - 250.0), 20.0, PI, TAU, 14, glass, 3.0)
	draw_circle(Vector2(-34, 18.0 - 254.0), 12.0, Color(neon.r, neon.g, neon.b, 0.08 + 0.05 * pulse))
	draw_arc(Vector2(62, 18.0 - 214.0), 17.0, PI, TAU, 12, glass, 2.5)
	# Central spire.
	draw_line(Vector2(-34, 18.0 - 250.0), Vector2(-34, 18.0 - 292.0), glass, 2.0)
	draw_circle(Vector2(-34, 18.0 - 296.0), 14.0 + pulse * 5.0, Color(warm.r, warm.g, warm.b, 0.10))
	draw_circle(Vector2(-34, 18.0 - 296.0), 4.0 + pulse * 2.0, Color(warm.r, warm.g, warm.b, 0.9))
	# Skybridges.
	draw_line(Vector2(-118, 18.0 - 80.0), Vector2(-76, 18.0 - 70.0), glass, 3.0)
	draw_line(Vector2(18, 18.0 - 70.0), Vector2(62, 18.0 - 90.0), glass, 3.0)
	# Holographic rings.
	for i in 3:
		var rr := 120.0 + i * 24.0
		draw_circle(Vector2(0, -90), rr, Color(neon.r, neon.g, neon.b, 0.008 + 0.006 * pulse))
	# Landing lights along the platform.
	for i in 7:
		var lx := -150.0 + i * 50.0
		draw_rect(Rect2(lx, 30.0, 4.0, 3.0), Color(neon.r, neon.g, neon.b, 0.5 + 0.4 * pulse))


func _draw_arch() -> void:
	# Weathered rock arch, generic to shelf/trench.
	var rock := Color(0.14, 0.24, 0.26)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-92, 24), Vector2(-70, -80), Vector2(-24, -128), Vector2(30, -120),
		Vector2(74, -66), Vector2(92, 24), Vector2(58, 24), Vector2(46, -62),
		Vector2(18, -96), Vector2(-22, -100), Vector2(-52, -62), Vector2(-58, 24),
	]), rock)
	draw_line(Vector2(-70, -80), Vector2(-24, -128), Color(0.22, 0.38, 0.40, 0.7), 2.0)
	draw_line(Vector2(30, -120), Vector2(74, -66), Color(0.22, 0.38, 0.40, 0.7), 2.0)
	# Hanging growth.
	for i in 4:
		var x := -30.0 + i * 22.0
		draw_line(Vector2(x, -104), Vector2(x + sin(_time + i) * 3.0, -86), Color(0.24, 0.55, 0.42, 0.6), 2.0)
