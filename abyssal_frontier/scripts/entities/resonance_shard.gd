class_name ResonanceShard
extends Area2D
## A sector key. Collect all shards to unseal the dive gate.

const TEX := preload("res://assets/textures/shard.png")

var world = null
var player: Player = null
var _time := 0.0
var _taken := false
var _sprite: Sprite2D
var _redraw := 0.0
var _deny_cd := 0.0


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
	_time = randf() * TAU
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.hframes = 4
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * randf_range(1.9, 2.1)
	_sprite.show_behind_parent = true
	_sprite.material = Fx.unshaded()
	add_child(_sprite)
	body_entered.connect(func(body: Node):
		if body is Player:
			_take()
	)


func _process(delta: float) -> void:
	_time += delta
	_deny_cd = maxf(0.0, _deny_cd - delta)
	if world and not _taken:
		if player == null:
			player = world.player
		if player and player.alive and global_position.distance_to(player.global_position) < 46.0:
			_take()
	if _sprite:
		_sprite.position = Vector2(0, sin(_time * 1.8) * 5.0)
		_sprite.frame = int(_time * 6.0) % 4
	_redraw += delta
	if _redraw >= 0.06:
		_redraw = 0.0
		queue_redraw()


## A predator within reach tethers the shard to the trench. Kill it, lure it
## away, or leave the shard behind.
func _guardian_near() -> bool:
	if world == null:
		return false
	for e in world.enemies:
		if is_instance_valid(e) and not e._dead and e.global_position.distance_to(global_position) < 430.0:
			return true
	return false


func _take() -> void:
	if _taken:
		return
	if _guardian_near():
		if _deny_cd <= 0.0 and world:
			_deny_cd = 2.5
			world.notify("SHARD TETHERED // SEVER THE GUARDIAN", UI.AMBER)
			AudioManager.play_sfx("deny", -9.0)
			world.add_trauma(0.10)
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
	draw_line(p + Vector2(0, -150), p, Color(0.55, 1.0, 0.9, 0.04), 18.0)
	draw_line(p + Vector2(0, -150), p, Color(0.65, 1.0, 0.95, 0.08), 5.0)
	for i in 2:
		var r := 24.0 + i * 12.0 + sin(_time * 2.0 + i) * 3.0
		draw_arc(p, r, spin + i * 1.2, spin + i * 1.2 + 4.0, 24, Color(0.55, 1.0, 0.92, 0.22 - i * 0.06), 1.5, true)
	draw_circle(p, 32.0, Color(0.5, 1.0, 0.9, 0.035))
