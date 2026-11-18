class_name Wreck
extends Node2D
## A derelict hull resting on the trench floor. Purely set dressing — the world
## scatters salvage around it. Drawn in-engine so it matches the pixel style.

var world = null
var variant := 0
var _time := 0.0
var _flicker := 1.0
var _rng := RandomNumberGenerator.new()
var _tilt := 0.0


func _ready() -> void:
	z_index = 1
	_rng.randomize()
	_time = _rng.randf() * 10.0
	_tilt = _rng.randf_range(-0.16, 0.16)
	rotation = _tilt
	var bubbles := CPUParticles2D.new()
	bubbles.texture = Fx.soft_texture()
	bubbles.amount = 6
	bubbles.lifetime = 3.4
	bubbles.local_coords = false
	bubbles.position = Vector2(_rng.randf_range(-40, 40), -6)
	bubbles.direction = Vector2(0, -1)
	bubbles.spread = 24.0
	bubbles.gravity = Vector2(0, -16)
	bubbles.initial_velocity_min = 6.0
	bubbles.initial_velocity_max = 18.0
	bubbles.scale_amount_min = 0.4
	bubbles.scale_amount_max = 1.3
	bubbles.color = Color(0.6, 0.9, 1.0, 0.09)
	add_child(bubbles)


func _process(delta: float) -> void:
	_time += delta
	_flicker = 0.5 + 0.5 * absf(sin(_time * 1.7))
	queue_redraw()


func _draw() -> void:
	var hull := Color(0.10, 0.14, 0.16)
	var trim := Color(0.16, 0.22, 0.24)
	var length: float = [96.0, 74.0, 118.0][variant]
	var half_h: float = [22.0, 17.0, 25.0][variant]
	# Main hull, broken along the spine.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-length, 6), Vector2(-length * 0.6, -half_h), Vector2(length * 0.48, -half_h),
		Vector2(length * 0.96, 0), Vector2(length * 0.48, half_h), Vector2(-length * 0.6, half_h),
	]), hull)
	# Torn opening where something got in.
	var bx := length * (0.2 if variant != 1 else -0.12)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bx - 20.0, -half_h), Vector2(bx + 34.0, -half_h),
		Vector2(bx + 18.0, 0), Vector2(bx - 24.0, 2),
	]), Color(0.03, 0.05, 0.06))
	# Exposed ribs.
	var ribs := 5 + variant
	for i in ribs:
		var x := -length * 0.72 + i * (length * 0.33 / maxf(1.0, float(ribs - 1)))
		draw_line(Vector2(x, -half_h + 2.0), Vector2(x + 6.0, half_h - 3.0), trim, 2.0)
	# Emergency lamp, still flickering after thirty-one years.
	var lamp := Vector2(length * 0.6, -half_h * 0.4)
	draw_circle(lamp, 16.0, Color(1.0, 0.55, 0.3, 0.05 * _flicker))
	draw_circle(lamp, 3.5, Color(1.0, 0.62, 0.35, 0.65 * _flicker))
	# Hull streak / weld line.
	draw_line(Vector2(-length * 0.94, 4), Vector2(length * 0.92, -2), Color(0.2, 0.5, 0.5, 0.25), 2.0)
	# Broken tail fin.
	draw_colored_polygon(PackedVector2Array([
		Vector2(length * 0.88, 2), Vector2(length * 1.23, -14), Vector2(length * 1.15, 10),
	]), hull)
	if variant == 2:
		# Aft section torn loose and drifted behind the main hull.
		draw_colored_polygon(PackedVector2Array([
			Vector2(-length * 1.42, 12), Vector2(-length * 1.1, -6), Vector2(-length * 0.98, 8),
			Vector2(-length * 1.18, 20),
		]), Color(0.08, 0.11, 0.13))
		draw_line(Vector2(-length * 1.38, 12), Vector2(-length * 1.12, 2), trim, 2.0)
	# Containers spilled from the hold.
	for i in 2 + variant:
		var px := -length - 24.0 - i * 24.0
		var py := 8.0 + (i % 2) * 6.0
		draw_rect(Rect2(px, py, 18, 12), Color(0.14, 0.18, 0.14))
		draw_line(Vector2(px, py), Vector2(px + 18, py), trim, 1.5)
