class_name Pickup
extends Area2D
## Floating salvage, oxygen, power cells and repair kits.

const TEX := preload("res://assets/textures/pickups.png")
const FRAMES := {"ferrite": 0, "crystal": 1, "bio": 2, "o2": 3, "battery": 4, "hull": 5}

const COLORS := {
	"ferrite": Color(0.72, 0.80, 0.85),
	"crystal": Color(0.55, 0.88, 1.0),
	"bio": Color(0.55, 1.0, 0.66),
	"o2": Color(0.50, 1.0, 0.60),
	"battery": Color(1.0, 0.76, 0.35),
	"hull": Color(1.0, 0.48, 0.42),
}

var world = null
var player: Player = null
var kind := "ferrite"
var amount := 1
var _time := 0.0
var _collected := false
var _base_y := 0.0
var _magnet := false
var _sprite: Sprite2D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	z_index = 8
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	shape.shape = circle
	# Deferred: pickups are often spawned inside a physics callback (enemy death),
	# and adding a shape mid-flush is illegal in Godot's physics server.
	add_child.call_deferred(shape)
	_time = randf() * TAU
	_sprite = Sprite2D.new()
	_sprite.texture = TEX
	_sprite.hframes = 6
	_sprite.frame = int(FRAMES.get(kind, 0))
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2.ONE * randf_range(1.85, 2.15)
	_sprite.flip_h = randf() < 0.5
	_sprite.material = Fx.unshaded()
	add_child(_sprite)
	queue_redraw()
	_base_y = position.y
	body_entered.connect(func(body: Node):
		if body is Player:
			_collect()
	)


func _process(delta: float) -> void:
	_time += delta
	if player == null and world:
		player = world.player
	if player and player.alive:
		var d := global_position.distance_to(player.global_position)
		var reach := GameState.magnet_radius()
		if d < reach:
			_magnet = true
		if _magnet:
			var pull := 220.0 + (reach - minf(d, reach)) * 3.2
			global_position = global_position.move_toward(player.global_position, pull * delta)
			if d < 24.0:
				_collect()
				return
	else:
		_magnet = false
		position.y = _base_y + sin(_time * 2.0) * 4.0
	if _sprite:
		_sprite.position = Vector2(0, sin(_time * 2.4) * 2.0)
		_sprite.scale = Vector2(2.0, 2.0) * (1.0 + 0.04 * sin(_time * 3.0))


func _collect() -> void:
	if _collected:
		return
	_collected = true
	match kind:
		"ferrite", "crystal", "bio":
			var yield_amount := maxi(1, int(round(float(amount) * GameState.salvage_mult())))
			if GameState.boon_level("scavenger") > 0 and randf() < GameState.boon_level("scavenger") * 0.35:
				yield_amount += 1
			GameState.add_resource(kind, yield_amount)
			if world:
				world.float_text(global_position, "+%d %s" % [yield_amount, GameState.RESOURCE_NAMES[kind]], COLORS[kind])
		"o2":
			if player:
				player.add_o2(30.0)
			if world:
				world.float_text(global_position, "+30 O2", COLORS[kind])
		"battery":
			if player:
				player.add_battery(35.0)
			if world:
				world.float_text(global_position, "+35 POWER", COLORS[kind])
		"hull":
			if player:
				player.heal(30.0)
			if world:
				world.float_text(global_position, "+30 HULL", COLORS[kind])
	AudioManager.play_sfx("pickup", -10.0, 1.0 if kind == "ferrite" else 1.2, 0.06)
	if world:
		world.spawn_impact(global_position, COLORS.get(kind, UI.CYAN), 5)
		world.hud.pulse_cargo()
	queue_free()


func _draw() -> void:
	var col: Color = COLORS.get(kind, UI.WHITE)
	draw_circle(Vector2.ZERO, 22.0, Color(col.r, col.g, col.b, 0.05))
	draw_circle(Vector2.ZERO, 13.0, Color(col.r, col.g, col.b, 0.10))
	draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.28), 1.0, true)
