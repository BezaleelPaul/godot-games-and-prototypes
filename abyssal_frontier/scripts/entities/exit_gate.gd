class_name ExitGate
extends Node2D
## Dive station gate. Unseals when all resonance shards are recovered.

const TEX := preload("res://assets/textures/gate.png")

var world = null
var is_open := false
var _time := 0.0
var _pulse := 0.0
var _sprite: Sprite2D


func _ready() -> void:
	z_index = 2
	_time = 0.0
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.hframes = 4
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(2.0, 2.0)
	_sprite.modulate = Color(1.0, 0.55, 0.55)
	_sprite.material = Fx.unshaded()
	add_child(_sprite)
	set_process(true)


func open() -> void:
	if is_open:
		return
	is_open = true
	_pulse = 1.0
	if _sprite:
		_sprite.modulate = Color(1, 1, 1)
	if world:
		world.spawn_ring(global_position, Color(0.5, 1.0, 0.9), 30.0, 240.0, 0.9)
		AudioManager.play_sfx("interact", -2.0, 0.7, 0.02)


func _process(delta: float) -> void:
	_time += delta
	_pulse = maxf(0.0, _pulse - delta)
	if _sprite:
		_sprite.frame = int(_time * 8.0) % 4
		_sprite.scale = Vector2(2.0, 2.0) * (1.0 + _pulse * 0.12)


func _draw() -> void:
	var col := Color(0.5, 1.0, 0.85) if is_open else Color(1.0, 0.38, 0.36)
	draw_circle(Vector2.ZERO, 80.0, Color(col.r, col.g, col.b, 0.045 if is_open else 0.025))
