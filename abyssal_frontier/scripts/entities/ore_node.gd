class_name OreNode
extends StaticBody2D
## Mineral node. Shoot it to release salvage.

var world = null
var kind := "ferrite"
var health := 30.0
var max_health := 30.0
var _flash := 0.0
var _time := 0.0
var _seed := 0.0
var _dead := false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	z_index = 4
	_seed = fmod(absf(position.x * 0.37 + position.y * 0.11), 10.0)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 22.0
	shape.shape = circle
	add_child(shape)
	max_health = 26.0 + float(world.sector_index if world else 0) * 8.0
	health = max_health
	rotation = _seed


func _process(delta: float) -> void:
	_time += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 3.5)
		queue_redraw()


func take_damage(amount: float, source := Vector2.ZERO) -> void:
	if _dead:
		return
	health -= amount
	_flash = 1.0
	if world:
		world.spawn_impact(global_position, _col(), 4)
		world.float_text(global_position + Vector2(0, -22), str(int(amount)), _col(), 15)
	queue_redraw()
	if health <= 0.0:
		_break(source)


func _break(_source: Vector2) -> void:
	if _dead:
		return
	_dead = true
	AudioManager.play_sfx("ore", -6.0, 1.0, 0.1)
	if world:
		world.spawn_explosion(global_position, 0.6)
		var count := 2 + (1 if randf() < 0.45 else 0)
		for i in count:
			world.spawn_pickup(kind, 1, global_position + Vector2(randf_range(-18, 18), randf_range(-18, 18)))
		if randf() < 0.18:
			world.spawn_pickup("o2" if randf() < 0.6 else "battery", 1, global_position)
		world.on_ore_destroyed(global_position)
	queue_free()


func _col() -> Color:
	match kind:
		"crystal": return Pickup.COLORS["crystal"]
		"bio": return Pickup.COLORS["bio"]
		_: return Pickup.COLORS["ferrite"]


func _draw() -> void:
	var col := _col()
	var flash := _flash
	var base := Color(0.10, 0.16, 0.18).lerp(Color(0.7, 0.9, 0.9), flash)
	var dark := Color(0.045, 0.08, 0.09).lerp(Color(1.0, 0.7, 0.6), flash)
	var pts := PackedVector2Array()
	var n := 9
	for i in n:
		var ang := TAU * i / n
		var r := 20.0 + sin(i * 2.7 + _seed) * 5.0
		pts.append(Vector2(cos(ang), sin(ang)) * r)
	draw_colored_polygon(pts, base)
	draw_polyline(pts + PackedVector2Array([pts[0]]), dark, 2.0, true)
	# Veins / crystals.
	match kind:
		"crystal":
			for i in 3:
				var ang := -1.2 + i * 0.7
				var p := Vector2(cos(ang), sin(ang)) * 13.0
				var tip := p + Vector2(cos(ang - 0.4), sin(ang - 0.4)) * 11.0
				draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 2), p + Vector2(3, 3), tip]), Color(col.r, col.g, col.b, 0.9))
				draw_line(p, tip, Color(1, 1, 1, 0.6), 1.0)
			draw_circle(Vector2.ZERO, 22.0, Color(col.r, col.g, col.b, 0.05))
		"bio":
			for i in 4:
				var ang := _seed + i * TAU / 4.0
				var p := Vector2(cos(ang), sin(ang)) * (8.0 + i * 2.0)
				draw_circle(p, 3.2, Color(col.r, col.g, col.b, 0.8))
				draw_circle(p, 7.0, Color(col.r, col.g, col.b, 0.08))
		_:
			for i in 3:
				var y := -8.0 + i * 7.0
				draw_polyline(PackedVector2Array([Vector2(-14, y), Vector2(-3, y + 2), Vector2(10, y - 2)]), Color(0.72, 0.78, 0.8, 0.55), 1.6)
				draw_circle(Vector2(12, y - 2), 2.0, Color(0.85, 0.9, 0.92, 0.7))
	# Health pips.
	if health < max_health:
		draw_rect(Rect2(-24, -34, 48, 4), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-24, -34, 48 * clampf(health / max_health, 0.0, 1.0), 4), Color(0.75, 0.9, 0.95, 0.85))
