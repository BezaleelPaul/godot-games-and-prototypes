class_name Pickup
extends Area2D
## Floating salvage, oxygen, power cells and repair kits.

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


func _ready() -> void:
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	z_index = 8
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	shape.shape = circle
	add_child(shape)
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
		if d < 190.0:
			_magnet = true
		if _magnet:
			var pull := 220.0 + (190.0 - minf(d, 190.0)) * 3.2
			global_position = global_position.move_toward(player.global_position, pull * delta)
			if d < 24.0:
				_collect()
				return
	else:
		_magnet = false
		position.y = _base_y + sin(_time * 2.0) * 4.0
	queue_redraw()


func _collect() -> void:
	if _collected:
		return
	_collected = true
	match kind:
		"ferrite", "crystal", "bio":
			GameState.add_resource(kind, amount)
			if world:
				world.float_text(global_position, "+%d %s" % [amount, GameState.RESOURCE_NAMES[kind]], COLORS[kind])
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
	var bob := sin(_time * 2.4 + position.x * 0.01) * 2.0
	var p := Vector2(0, bob)
	draw_circle(p, 16.0, Color(col.r, col.g, col.b, 0.06))
	draw_circle(p, 10.0, Color(col.r, col.g, col.b, 0.10))
	match kind:
		"ferrite":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -5), p + Vector2(2, -7), p + Vector2(7, 0), p + Vector2(0, 6), p + Vector2(-6, 3)]), col.darkened(0.1))
			draw_polyline(PackedVector2Array([p + Vector2(-6, -5), p + Vector2(2, -2), p + Vector2(0, 6)]), col.lightened(0.4), 1.2)
		"crystal":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -9), p + Vector2(7, 0), p + Vector2(0, 9), p + Vector2(-7, 0)]), Color(col.r, col.g, col.b, 0.85))
			draw_polyline(PackedVector2Array([p + Vector2(0, -9), p + Vector2(0, 9)]), Color(1, 1, 1, 0.7), 1.0)
			draw_circle(p, 13.0, Color(col.r, col.g, col.b, 0.08))
		"bio":
			draw_circle(p, 7.0, Color(col.r, col.g, col.b, 0.8))
			draw_circle(p + Vector2(-2, -2), 3.0, Color(1, 1, 1, 0.6))
			for i in 3:
				var a := _time * 2.0 + i * TAU / 3.0
				draw_circle(p + Vector2(cos(a), sin(a)) * 8.0, 2.0, Color(col.r, col.g, col.b, 0.5))
		"o2":
			draw_rect(Rect2(p + Vector2(-5, -9), Vector2(10, 18)), Color(0.05, 0.18, 0.14, 0.9))
			draw_rect(Rect2(p + Vector2(-4, -8), Vector2(8, 16)), Color(col.r, col.g, col.b, 0.55))
			draw_rect(Rect2(p + Vector2(-2, -7), Vector2(4, 10)), Color(0.85, 1, 0.9, 0.75))
			draw_rect(Rect2(p + Vector2(-2, -12), Vector2(4, 3)), col)
		"battery":
			draw_rect(Rect2(p + Vector2(-6, -9), Vector2(12, 18)), Color(0.16, 0.10, 0.03, 0.95))
			draw_rect(Rect2(p + Vector2(-5, -8), Vector2(10, 16)), Color(col.r, col.g, col.b, 0.5))
			draw_rect(Rect2(p + Vector2(-3, -12), Vector2(6, 3)), col)
			draw_polyline(PackedVector2Array([p + Vector2(0, -6), p + Vector2(-3, 1), p + Vector2(1, 1), p + Vector2(-1, 7)]), Color(1, 1, 1, 0.85), 1.6)
		"hull":
			draw_rect(Rect2(p + Vector2(-9, -7), Vector2(18, 14)), Color(0.28, 0.08, 0.08, 0.9))
			draw_rect(Rect2(p + Vector2(-8, -6), Vector2(16, 12)), Color(col.r, col.g, col.b, 0.45))
			draw_rect(Rect2(p + Vector2(-1, -5), Vector2(2, 10)), Color(1, 0.9, 0.9, 0.9))
			draw_rect(Rect2(p + Vector2(-5, -1), Vector2(10, 2)), Color(1, 0.9, 0.9, 0.9))
