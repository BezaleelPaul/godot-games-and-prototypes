class_name Minimap
extends Control
## Sonar map: shows explored cave cells, objectives and sonar contacts.

var world = null
var _time := 0.0
var _acc := 0.0
var _map_version := -1
var _map_tex: ImageTexture


func _ready() -> void:
	custom_minimum_size = Vector2(196, 152)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	_acc += delta
	if _acc >= 0.08:
		_acc = 0.0
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.005, 0.02, 0.027, 0.86))
	if world == null or world.gen == null:
		return
	var gen: LevelGenerator = world.gen
	var pad := 6.0
	var avail := Vector2(size.x - pad * 2.0, size.y - pad * 2.0)
	var sc := minf(avail.x / float(gen.width), avail.y / float(gen.height))
	var origin := (size - Vector2(gen.width, gen.height) * sc) * 0.5
	var accent: Color = world.info.get("accent", UI.CYAN)
	if world.explored_version != _map_version:
		_build_map_texture(world)
	if _map_tex:
		draw_texture_rect(_map_tex, Rect2(origin, Vector2(gen.width, gen.height) * sc), false)

	# Gate.
	if world.gate and not world.is_boss_sector():
		var gp: Vector2 = world.gate.global_position / float(LevelGenerator.CELL)
		var gcol := UI.GREEN if world.gate.is_open else UI.RED
		_diamond(origin + gp * sc, 3.4, gcol)
	# Shards.
	for s in world.shard_positions:
		var sp: Vector2 = s / float(LevelGenerator.CELL)
		_diamond(origin + sp * sc, 2.6, Color(0.55, 1.0, 0.9))
	# Beacon.
	if world.beacon:
		_diamond(origin + world.beacon.global_position / float(LevelGenerator.CELL) * sc, 4.0, Color(0.6, 1.0, 0.9))
	# Enemies visible during sonar.
	if world.sonar_time > 0.0:
		for e in world.enemies:
			if not is_instance_valid(e):
				continue
			var ep: Vector2 = origin + e.global_position / float(LevelGenerator.CELL) * sc
			draw_circle(ep, 2.2, Color(1.0, 0.35, 0.32, 0.9))
	# Named places, shelters and wrecks.
	for mark in world.landmark_nodes:
		if is_instance_valid(mark):
			var lp: Vector2 = origin + mark.global_position / float(LevelGenerator.CELL) * sc
			var mc := Color(accent.r, accent.g, accent.b, 0.9 if mark.discovered else 0.38)
			_diamond(lp, 2.8 if mark.discovered else 2.0, mc)
	for pod in world.lifepods:
		if is_instance_valid(pod):
			draw_circle(origin + pod.global_position / float(LevelGenerator.CELL) * sc, 2.0, Color(0.55, 1.0, 0.82, 0.9))
	for w in world.wreck_nodes:
		if is_instance_valid(w):
			var wp: Vector2 = origin + w.global_position / float(LevelGenerator.CELL) * sc
			draw_rect(Rect2(wp - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.62, 0.66, 0.62, 0.8))
	for gate in world.domains:
		if is_instance_valid(gate):
			var dp: Vector2 = origin + gate.global_position / float(LevelGenerator.CELL) * sc
			draw_arc(dp, 4.0, 0, TAU, 12, UI.GREEN if gate.cleared else gate.element, 1.5, true)
	# Player.
	if world.player:
		var pp: Vector2 = origin + world.player.global_position / float(LevelGenerator.CELL) * sc
		var ang: float = world.player.aim_dir.angle()
		draw_colored_polygon(PackedVector2Array([
			pp + Vector2(cos(ang), sin(ang)) * 5.0,
			pp + Vector2(cos(ang + 2.4), sin(ang + 2.4)) * 4.0,
			pp + Vector2(cos(ang - 2.4), sin(ang - 2.4)) * 4.0,
		]), UI.WHITE)
		draw_circle(pp, 7.0, Color(0.6, 1.0, 1.0, 0.10))
	# Scan sweep.
	var sweep_y := fmod(_time * 26.0, size.y)
	draw_line(Vector2(0, sweep_y), Vector2(size.x, sweep_y), Color(accent.r, accent.g, accent.b, 0.06), 1.0)
	# Frame.
	draw_rect(Rect2(Vector2.ZERO, size), Color(accent.r, accent.g, accent.b, 0.30), false, 1.0)
	var arm := 10.0
	for c in [Vector2(0, 0), Vector2(size.x, 0), Vector2(0, size.y), Vector2(size.x, size.y)]:
		var sx := 1.0 if c.x == 0 else -1.0
		var sy := 1.0 if c.y == 0 else -1.0
		draw_line(c, c + Vector2(arm * sx, 0), Color(accent.r, accent.g, accent.b, 0.6), 1.5)
		draw_line(c, c + Vector2(0, arm * sy), Color(accent.r, accent.g, accent.b, 0.6), 1.5)


func _build_map_texture(world_ref) -> void:
	var gen: LevelGenerator = world_ref.gen
	if gen == null:
		return
	var img := Image.create(gen.width, gen.height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var explored: PackedByteArray = world_ref.explored
	for y in gen.height:
		for x in gen.width:
			var i := y * gen.width + x
			if i >= explored.size() or explored[i] == 0:
				continue
			if gen.cells[i] == LevelGenerator.WALL:
				img.set_pixel(x, y, Color(0.20, 0.50, 0.52, 0.75))
			else:
				img.set_pixel(x, y, Color(0.07, 0.27, 0.30, 0.92))
	_map_tex = ImageTexture.create_from_image(img)
	_map_version = world_ref.explored_version


func _diamond(p: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)
	]), c)
	draw_circle(p, r * 2.2, Color(c.r, c.g, c.b, 0.10))
