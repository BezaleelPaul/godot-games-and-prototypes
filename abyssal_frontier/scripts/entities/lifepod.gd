class_name Lifepod
extends Node2D
## Emergency shelter pod. Refills oxygen and reactor power in its lee, and
## counts as a mid-sector checkpoint. The trench's closest thing to a home.

var world = null
var radius := 160.0
var _time := 0.0
var _visited := false
var _glow := 0.0
var _bubbles: CPUParticles2D


func _ready() -> void:
	z_index = 1
	_time = randf() * 8.0
	_bubbles = CPUParticles2D.new()
	_bubbles.texture = Fx.soft_texture()
	_bubbles.amount = 10
	_bubbles.lifetime = 2.6
	_bubbles.local_coords = false
	_bubbles.position = Vector2(0, -26)
	_bubbles.direction = Vector2(0, -1)
	_bubbles.spread = 30.0
	_bubbles.gravity = Vector2(0, -22)
	_bubbles.initial_velocity_min = 10.0
	_bubbles.initial_velocity_max = 26.0
	_bubbles.scale_amount_min = 0.4
	_bubbles.scale_amount_max = 1.2
	_bubbles.color = Color(0.6, 0.95, 1.0, 0.10)
	add_child(_bubbles)


func _physics_process(delta: float) -> void:
	if world == null or world.player == null or not world.player.alive:
		return
	var p: Player = world.player
	var d := global_position.distance_to(p.global_position)
	if d > radius:
		_glow = lerpf(_glow, 0.0, clampf(delta * 2.0, 0.0, 1.0))
		return
	_glow = lerpf(_glow, 1.0, clampf(delta * 3.0, 0.0, 1.0))
	if d < radius * 0.62:
		p.o2 = minf(p.max_o2, p.o2 + 13.0 * delta)
		p.battery = minf(p.max_battery, p.battery + 10.0 * delta)
		if not _visited:
			_visited = true
			world.on_lifepod_visited(self)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var blink := 0.5 + 0.5 * sin(_time * 2.6)
	var safe := Color(0.55, 1.0, 0.85)
	# Anchor legs.
	draw_line(Vector2(-18, 18), Vector2(-30, 34), Color(0.16, 0.24, 0.26), 4.0)
	draw_line(Vector2(18, 18), Vector2(30, 34), Color(0.16, 0.24, 0.26), 4.0)
	# Hull.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-26, 18), Vector2(-30, -8), Vector2(-14, -24), Vector2(14, -24),
		Vector2(30, -8), Vector2(26, 18),
	]), Color(0.20, 0.28, 0.30))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-24, 14), Vector2(-26, -6), Vector2(-12, -20), Vector2(12, -20),
		Vector2(26, -6), Vector2(24, 14),
	]), Color(0.28, 0.38, 0.40))
	# Hatch and porthole.
	draw_circle(Vector2(0, -2), 9.0, Color(0.06, 0.10, 0.11))
	draw_circle(Vector2(0, -2), 6.5, Color(0.10, 0.18, 0.19))
	# Beacon.
	draw_circle(Vector2(0, -30), 22.0 + blink * 8.0, Color(safe.r, safe.g, safe.b, 0.04 * (0.4 + _glow * 0.6)))
	draw_circle(Vector2(0, -30), 4.0, Color(safe.r, safe.g, safe.b, 0.35 + blink * 0.5 * (0.4 + _glow * 0.6)))
	draw_line(Vector2(0, -24), Vector2(0, -28), Color(0.3, 0.45, 0.45), 2.0)
	# Light spilling from the porthole when the pod is active.
	if _glow > 0.01:
		draw_circle(Vector2(0, -2), 16.0, Color(safe.r, safe.g, safe.b, 0.10 * _glow))
	# Scorch mark from the descent.
	draw_line(Vector2(-20, 16), Vector2(18, 16), Color(0.10, 0.12, 0.12, 0.8), 3.0)
