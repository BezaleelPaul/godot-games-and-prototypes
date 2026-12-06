class_name MapScreen
extends Control
## Full-trench chart. GTA-style: explored cave, named places, wrecks, shelters,
## objectives and the player. Opened with M / Back, pauses the dive.

signal closed()

var world = null
var _map_tex: ImageTexture
var _map_version := -1
var _acc := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = get_viewport().get_visible_rect().size
	get_viewport().size_changed.connect(func(): size = get_viewport().get_visible_rect().size)
	visible = false


func bind(world_ref) -> void:
	world = world_ref


func open() -> void:
	visible = true
	_map_version = -1
	_rebuild_texture()
	queue_redraw()
	move_to_front()
	AudioManager.play_sfx("sonar", -8.0, 1.3, 0.03)


func close() -> void:
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_acc += delta
	if _acc < 0.3:
		return
	_acc = 0.0
	if world and world.explored_version != _map_version:
		_rebuild_texture()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("map") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _rebuild_texture() -> void:
	if world == null or world.gen == null:
		return
	var gen: LevelGenerator = world.gen
	var img := Image.create(gen.width, gen.height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.008, 0.025, 0.032, 0.95))
	var explored: PackedByteArray = world.explored
	for y in gen.height:
		for x in gen.width:
			var i := y * gen.width + x
			if i >= explored.size() or explored[i] == 0:
				continue
			if gen.cells[i] == LevelGenerator.WALL:
				img.set_pixel(x, y, Color(0.16, 0.42, 0.45, 0.95))
			else:
				img.set_pixel(x, y, Color(0.06, 0.23, 0.26, 0.98))
	_map_tex = ImageTexture.create_from_image(img)
	_map_version = world.explored_version


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.008, 0.016, 0.975))
	if world == null or world.gen == null:
		return
	var gen: LevelGenerator = world.gen
	var accent: Color = world.info.get("accent", UI.CYAN)
	var panel := Rect2(56, 36, size.x - 112, size.y - 72)
	draw_rect(panel, Color(0.008, 0.028, 0.036, 0.97))
	draw_rect(panel, Color(accent.r, accent.g, accent.b, 0.35), false, 1.0)
	# Corner brackets.
	var arm := 18.0
	for c in [panel.position, Vector2(panel.end.x, panel.position.y), Vector2(panel.position.x, panel.end.y), panel.end]:
		var sx := 1.0 if c.x == panel.position.x else -1.0
		var sy := 1.0 if c.y == panel.position.y else -1.0
		draw_line(c, c + Vector2(arm * sx, 0), Color(accent.r, accent.g, accent.b, 0.75), 2.0)
		draw_line(c, c + Vector2(0, arm * sy), Color(accent.r, accent.g, accent.b, 0.75), 2.0)

	# Header.
	draw_string(UI.BODY_BOLD, panel.position + Vector2(24, 32), "TRENCH CHART", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, accent)
	var place_title := String(world.info.get("name", "THE TRENCH"))
	draw_string(UI.BODY_BOLD, panel.position + Vector2(250, 31), "//  " + place_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.62, 0.78, 0.80))
	var depth_text := "%s M  —  %s M" % [_thousands(int(world.info.get("depth_start", 0.0))), _thousands(int(world.info.get("depth_end", 0.0)))]
	draw_string(UI.BODY_BOLD, Vector2(panel.end.x - 300, panel.position.y + 31), depth_text, HORIZONTAL_ALIGNMENT_RIGHT, 276, 15, UI.AMBER)

	# Map area.
	var map_rect := Rect2(panel.position + Vector2(24, 52), Vector2(panel.size.x - 48, panel.size.y - 108))
	var sc := minf(map_rect.size.x / float(gen.width), map_rect.size.y / float(gen.height))
	var origin := map_rect.position + (map_rect.size - Vector2(gen.width, gen.height) * sc) * 0.5
	draw_rect(Rect2(origin, Vector2(gen.width, gen.height) * sc), Color(0.004, 0.018, 0.024, 0.95))
	if _map_tex and world.explored_version != _map_version:
		_rebuild_texture()
	if _map_tex:
		draw_texture_rect(_map_tex, Rect2(origin, Vector2(gen.width, gen.height) * sc), false)
	draw_rect(Rect2(origin, Vector2(gen.width, gen.height) * sc), Color(accent.r, accent.g, accent.b, 0.25), false, 1.0)

	var cell := float(LevelGenerator.CELL)
	# Gate / shards / beacon.
	if world.gate and not world.is_boss_sector():
		_diamond(origin + world.gate.global_position / cell * sc, 6.0, UI.GREEN if world.gate.is_open else UI.RED)
	for s in world.shard_positions:
		_diamond(origin + s / cell * sc, 5.0, Color(0.55, 1.0, 0.9))
	if world.beacon:
		_diamond(origin + world.beacon.global_position / cell * sc, 7.0, Color(0.6, 1.0, 0.9))
	# Wrecks and shelters.
	for w in world.wreck_nodes:
		if is_instance_valid(w):
			draw_rect(Rect2(origin + w.global_position / cell * sc - Vector2(3, 3), Vector2(6, 6)), Color(0.62, 0.66, 0.62, 0.85))
	for gate in world.domains:
		if is_instance_valid(gate):
			var dp: Vector2 = origin + gate.global_position / cell * sc
			var dc: Color = UI.GREEN if gate.cleared else gate.element
			draw_arc(dp, 9.0, 0, TAU, 20, dc, 2.0, true)
			draw_circle(dp, 3.0, dc)
			draw_string(UI.BODY_BOLD, Vector2(dp.x - 34, dp.y + 22), "DOMAIN", HORIZONTAL_ALIGNMENT_CENTER, 68, 10, Color(dc.r, dc.g, dc.b, 0.9))
	for pod in world.lifepods:
		if is_instance_valid(pod):
			var pp: Vector2 = origin + pod.global_position / cell * sc
			draw_circle(pp, 5.0, Color(0.45, 1.0, 0.75, 0.20))
			draw_circle(pp, 3.0, Color(0.55, 1.0, 0.82, 0.95))
	# Named places.
	for mark in world.landmark_nodes:
		if not is_instance_valid(mark):
			continue
		var p: Vector2 = origin + mark.global_position / cell * sc
		var known: bool = mark.discovered
		var col := Color(accent.r, accent.g, accent.b, 0.95 if known else 0.42)
		_diamond(p, 6.0 if known else 4.0, col)
		if known and not mark.place_name.is_empty():
			var label: String = String(mark.place_name)
			var tw := UI.BODY_BOLD.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var lx := clampf(p.x - tw * 0.5, panel.position.x + 8, panel.end.x - tw - 8)
			draw_string(UI.BODY_BOLD, Vector2(lx, p.y - 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.97, 0.97))
	# Player.
	if world.player:
		var pp2: Vector2 = origin + world.player.global_position / cell * sc
		var ang: float = world.player.aim_dir.angle()
		draw_circle(pp2, 10.0, Color(0.6, 1.0, 1.0, 0.10))
		draw_colored_polygon(PackedVector2Array([
			pp2 + Vector2(cos(ang), sin(ang)) * 8.0,
			pp2 + Vector2(cos(ang + 2.4), sin(ang + 2.4)) * 6.0,
			pp2 + Vector2(cos(ang - 2.4), sin(ang - 2.4)) * 6.0,
		]), UI.WHITE)

	# Footer legend.
	var fy := panel.end.y - 30.0
	draw_circle(Vector2(panel.position.x + 24, fy), 4.0, UI.WHITE)
	draw_string(UI.BODY_BOLD, Vector2(panel.position.x + 36, fy + 4), "NEREID", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.66, 0.80, 0.84))
	draw_circle(Vector2(panel.position.x + 126, fy), 4.0, Color(0.55, 1.0, 0.82))
	draw_string(UI.BODY_BOLD, Vector2(panel.position.x + 138, fy + 4), "SHELTER", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.66, 0.80, 0.84))
	draw_rect(Rect2(Vector2(panel.position.x + 232, fy - 4), Vector2(7, 7)), Color(0.62, 0.66, 0.62))
	draw_string(UI.BODY_BOLD, Vector2(panel.position.x + 246, fy + 4), "WRECK", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.66, 0.80, 0.84))
	_diamond(Vector2(panel.position.x + 330, fy), 5.0, accent)
	draw_string(UI.BODY_BOLD, Vector2(panel.position.x + 342, fy + 4), "NAMED PLACE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.66, 0.80, 0.84))
	var discovered := "PLACES DISCOVERED  %d" % GameState.places_count()
	draw_string(UI.BODY_BOLD, Vector2(panel.end.x - 380, fy + 4), discovered, HORIZONTAL_ALIGNMENT_RIGHT, 240, 13, UI.AMBER)
	draw_string(UI.BODY_BOLD, Vector2(panel.end.x - 130, fy + 4), "M / BACK  —  CLOSE", HORIZONTAL_ALIGNMENT_RIGHT, 110, 12, Color(0.55, 0.70, 0.74))


func _diamond(p: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)
	]), c)
	draw_circle(p, r * 2.0, Color(c.r, c.g, c.b, 0.10))


func _thousands(v: int) -> String:
	var s := str(v)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
