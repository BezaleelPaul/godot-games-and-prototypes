class_name ResonanceShard
extends Area2D
## A sector key. Collect all shards to unseal the dive gate.

var world = null
var player: Player = null
var _time := 0.0
var _taken := false


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	z_index = 9
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0
	shape.shape = circle
	add_child(shape)
	body_entered.connect(func(body: Node):
		if body is Player:
			_take()
	)


func _process(delta: float) -> void:
	_time += delta
	if world and not _taken:
		if player == null:
			player = world.player
		if player and player.alive and global_position.distance_to(player.global_position) < 46.0:
			_take()
	queue_redraw()


func _take() -> void:
	if _taken:
		return
	_taken = true
	if world:
		world.collect_shard(self)
	AudioManager.play_sfx("shard", 0.0)
	queue_free()


func _draw() -> void:
	var bob := sin(_time * 1.8) * 5.0
	var spin := _time * 0.8
	var p := Vector2(0, bob)
	# Beam.
	draw_line(p + Vector2(0, -150), p, Color(0.55, 1.0, 0.9, 0.04), 18.0)
	draw_line(p + Vector2(0, -150), p, Color(0.65, 1.0, 0.95, 0.08), 5.0)
	# Rings.
	for i in 3:
		var r := 22.0 + i * 12.0 + sin(_time * 2.0 + i) * 3.0
		draw_arc(p, r, spin + i * 1.2, spin + i * 1.2 + 4.0, 32, Color(0.55, 1.0, 0.92, 0.25 - i * 0.05), 1.5, true)
	draw_circle(p, 34.0, Color(0.5, 1.0, 0.9, 0.045))
	draw_circle(p, 20.0, Color(0.6, 1.0, 0.95, 0.08))
	# Crystal.
	var pts := PackedVector2Array([
		p + Vector2(0, -17), p + Vector2(9, 0), p + Vector2(0, 17), p + Vector2(-9, 0)
	])
	draw_colored_polygon(pts, Color(0.55, 1.0, 0.92, 0.9))
	draw_polyline(PackedVector2Array([p + Vector2(0, -17), p + Vector2(0, 17)]), Color(1, 1, 1, 0.85), 1.5)
	draw_polyline(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(9, 0)]), Color(1, 1, 1, 0.4), 1.0)
	draw_circle(p, 6.0, Color(1, 1, 1, 0.5))
	draw_circle(p, 40.0, Color(0.5, 1.0, 0.9, 0.03))
