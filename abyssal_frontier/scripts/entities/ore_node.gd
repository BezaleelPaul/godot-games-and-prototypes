class_name OreNode
extends StaticBody2D
## Mineral node. Shoot it to release salvage.

const TEX_ORE := preload("res://assets/textures/ore.png")

var world = null
var kind := "ferrite"
var health := 30.0
var max_health := 30.0
var _flash := 0.0
var _time := 0.0
var _seed := 0.0
var _dead := false
var _sprite: Sprite2D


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
	_sprite = Sprite2D.new()
	_sprite.texture = TEX_ORE
	_sprite.hframes = 9
	var kind_index: int = {"ferrite": 0, "crystal": 1, "bio": 2}.get(kind, 0)
	var variant := int(fmod(absf(position.x * 0.73 + position.y * 0.41), 3.0))
	_sprite.frame = kind_index * 3 + variant
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * (1.75 + fmod(absf(position.x * 0.19 + position.y * 0.07), 0.5))
	_sprite.flip_h = variant == 1
	_sprite.show_behind_parent = true
	_sprite.material = Fx.unshaded()
	add_child(_sprite)
	max_health = 26.0 + float(world.sector_index if world else 0) * 8.0
	health = max_health
	rotation = fmod(_seed, 0.44) - 0.22


func _process(delta: float) -> void:
	_time += delta
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 3.5)
		if _sprite:
			_sprite.modulate = Color(1, 1, 1).lerp(Color(1.6, 0.9, 1.2), _flash)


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
	draw_circle(Vector2.ZERO, 30.0, Color(col.r, col.g, col.b, 0.045))
	if health < max_health:
		draw_rect(Rect2(-24, -38, 48, 4), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(-24, -38, 48 * clampf(health / max_health, 0.0, 1.0), 4), Color(0.75, 0.9, 0.95, 0.9))
