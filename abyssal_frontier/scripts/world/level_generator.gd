class_name LevelGenerator
extends RefCounted
## Procedural trench generator. Builds a connected cave grid plus points of interest.

const CELL := 48
const WALL := 1
const FLOOR := 0

var width := 68
var height := 50
var cells := PackedByteArray()
var rng := RandomNumberGenerator.new()
var sector := 0
var sector_data: Dictionary = {}
var boss := false

var spawn := Vector2i(3, 3)
var exit_cell := Vector2i(60, 42)
var boss_cell := Vector2i(26, 20)
var distance := PackedInt32Array()
var floor_cells: Array[Vector2i] = []
var shard_cells: Array[Vector2i] = []
var ore_cells: Array[Vector2i] = []
var enemy_cells: Array[Vector2i] = []
var vent_cells: Array[Vector2i] = []
var pickup_cells: Array[Vector2i] = []
var save_pods: Array[Vector2i] = []

var _used: Dictionary = {}


func generate(sector_index: int, seed_value: int, boss_level := false) -> void:
	sector = sector_index
	sector_data = GameState.SECTORS[clampi(sector_index, 0, GameState.SECTORS.size() - 1)]
	boss = boss_level
	var grid_size: Vector2i = sector_data.get("size", Vector2i(68, 50))
	width = grid_size.x
	height = grid_size.y
	rng.seed = seed_value + sector * 7919
	cells.resize(width * height)
	cells.fill(WALL)
	_used.clear()
	shard_cells.clear()
	ore_cells.clear()
	enemy_cells.clear()
	vent_cells.clear()
	pickup_cells.clear()
	save_pods.clear()

	if boss:
		_generate_arena()
	else:
		_generate_cave()

	_rebuild_floor_list()
	_connect_spawn_to_exit()
	_compute_distance()
	_place_points_of_interest()


## Free-exploration map: one huge contiguous trench with room for every biome.
func generate_open(seed_value: int) -> void:
	boss = false
	sector = 5
	sector_data = GameState.open_map_data()
	var grid_size: Vector2i = sector_data.get("size", Vector2i(148, 116))
	width = grid_size.x
	height = grid_size.y
	rng.seed = seed_value
	cells.resize(width * height)
	cells.fill(WALL)
	_used.clear()
	shard_cells.clear()
	ore_cells.clear()
	enemy_cells.clear()
	vent_cells.clear()
	pickup_cells.clear()
	save_pods.clear()
	_generate_cave()
	_rebuild_floor_list()
	_connect_spawn_to_exit()
	_compute_distance()
	_place_points_of_interest()


func _generate_cave() -> void:
	spawn = Vector2i(3 + rng.randi_range(0, 2), 3 + rng.randi_range(0, 2))
	exit_cell = Vector2i(width - 4 - rng.randi_range(0, 2), height - 6 - rng.randi_range(0, 2))
	_carve_room(spawn, 3)
	_carve_room(exit_cell, 3)

	# A chain of wide waypoints guarantees a connected route from top to bottom.
	var points: Array[Vector2i] = [spawn]
	var count := 7 + width / 18
	for i in count:
		var margin := 4
		var p := Vector2i(
			rng.randi_range(margin, width - margin - 1),
			rng.randi_range(margin, height - margin - 1)
		)
		# Bias waypoints into a loose diagonal so the trench descends.
		p.x = clampi(p.x, 4, width - 5)
		p.y = clampi(int(float(height - 8) * (float(i + 1) / float(count + 1)) + rng.randf_range(-5.0, 5.0)), 4, height - 6)
		points.append(p)
	points.append(exit_cell)

	for i in range(points.size() - 1):
		_carve_corridor(points[i], points[i + 1], rng.randi_range(2, 3))
		_carve_room(points[i + 1], rng.randi_range(1, 3))

	# Extra loop corridors make the cave less linear.
	var extras := 4 + sector
	for i in extras:
		var a: Vector2i = points[rng.randi_range(1, points.size() - 2)]
		var b: Vector2i = points[rng.randi_range(1, points.size() - 2)]
		if a != b:
			_carve_corridor(a, b, 2)

	# Tectonic ravines: long, meandering trenches that cut the cave in two and
	# give the map a sense of scale instead of a corridor snake.
	for i in 1 + int(sector / 3):
		var ra := Vector2i(rng.randi_range(6, width - 7), rng.randi_range(4, height / 3))
		var rb := Vector2i(rng.randi_range(6, width - 7), rng.randi_range(height * 2 / 3, height - 6))
		_carve_ravine(ra, rb, rng.randi_range(3, 5))

	# Open seafloor basins: wide clearings with a soft, noisy rim, the closest
	# this grid gets to an abyssal plain.
	for i in 2 + sector / 2:
		var bc := _random_cell(10)
		_carve_basin(bc, rng.randi_range(7, 14), rng.randi_range(5, 10))

	# Erode edges: grow small pockets of open water off existing caves.
	var erosion := 180 + sector * 30
	for i in erosion:
		var p := _random_cell(1)
		if _is_wall(p.x, p.y):
			if _floor_neighbours(p) >= 1 and rng.randf() < 0.55:
				_set_floor(p.x, p.y)
		else:
			if rng.randf() < 0.25:
				var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
				var d: Vector2i = dirs[rng.randi_range(0, 3)]
				var q := p + d
				if _is_inside(q.x, q.y) and q.x > 1 and q.y > 1 and q.x < width - 2 and q.y < height - 2:
					_set_floor(q.x, q.y)

	# A few larger chambers.
	for i in 3 + sector / 2:
		var p := _random_cell(5)
		if is_floor(p.x, p.y):
			_carve_room(p, rng.randi_range(2, 4))

	# Keep the spawn and exit chambers clean and connected.
	_carve_room(spawn, 4)
	_carve_room(exit_cell, 4)
	# Seal the very border.
	for x in width:
		_set_wall(x, 0)
		_set_wall(x, height - 1)
	for y in height:
		_set_wall(0, y)
		_set_wall(width - 1, y)



## A meandering trench. The wobble is what stops it reading as a straight
## corridor: a ravine should look carved by water, not drawn with a ruler.
func _carve_ravine(a: Vector2i, b: Vector2i, radius: int) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	steps = maxi(steps, 1)
	var perp := Vector2(b - a).orthogonal().normalized()
	for i in steps + 1:
		var t := float(i) / float(steps)
		var point := Vector2(a).lerp(Vector2(b), t)
		var wob := sin(t * 6.0 + float(sector)) * 2.6 + sin(t * 13.0 + 1.3) * 1.1
		point += perp * wob
		var c := Vector2i(roundi(point.x), roundi(point.y))
		var r := radius + int(round(sin(t * 9.0 + 1.7) * 0.8))
		_carve_disc(c, r)


func _carve_disc(c: Vector2i, r: int) -> void:
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			if not _is_inside(x, y):
				continue
			var d := Vector2(x - c.x, y - c.y).length()
			var wobble := sin(float(x) * 1.7 + float(y) * 2.3) * 0.35 if r > 1 else 0.0
			if d <= float(r) + wobble:
				_set_floor(x, y)


## A wide clearing whose rim follows a couple of sine harmonics, so it reads as
## a natural basin rather than a stamped ellipse.
func _carve_basin(c: Vector2i, rx: int, ry: int) -> void:
	var r_x := maxi(1, rx)
	var r_y := maxi(1, ry)
	for y in range(c.y - r_y - 2, c.y + r_y + 3):
		for x in range(c.x - r_x - 2, c.x + r_x + 3):
			if not _is_inside(x, y):
				continue
			var nx := float(x - c.x) / float(r_x)
			var ny := float(y - c.y) / float(r_y)
			var nd := sqrt(nx * nx + ny * ny)
			var ang := atan2(ny, nx)
			var wobble := sin(ang * 3.0 + float(sector)) * 0.12 + sin(ang * 7.0 + 2.1) * 0.06
			if nd <= 1.0 + wobble:
				_set_floor(x, y)


func _generate_arena() -> void:
	width = sector_data.get("size", Vector2i(52, 40)).x
	height = sector_data.get("size", Vector2i(52, 40)).y
	spawn = Vector2i(width / 2, 5)
	exit_cell = spawn
	boss_cell = Vector2i(width / 2, height - 10)

	# Open arena.
	for y in range(3, height - 3):
		for x in range(3, width - 3):
			_set_floor(x, y)

	# Symmetric basalt pillars.
	var pillars := [
		Vector2i(-12, -7), Vector2i(12, -7), Vector2i(-16, 4), Vector2i(16, 4),
		Vector2i(-8, 9), Vector2i(8, 9), Vector2i(-19, -3), Vector2i(19, -3),
	]
	for p in pillars:
		var c := Vector2i(width / 2 + p.x, height / 2 + p.y)
		_carve_room(c, 0)
		_set_wall(c.x, c.y)
		_set_wall(c.x + 1, c.y)
		_set_wall(c.x, c.y + 1)
		_set_wall(c.x + 1, c.y + 1)
		# Glowing vent ring is added by the world.

	# Carve an approach corridor at the top for the intro camera.
	for y in range(0, 4):
		for x in range(width / 2 - 2, width / 2 + 2):
			_set_wall(x, y)
	for x in range(width / 2 - 2, width / 2 + 2):
		_set_floor(x, 2)

	# Seal border.
	for x in width:
		_set_wall(x, 0)
		_set_wall(x, height - 1)
	for y in height:
		_set_wall(0, y)
		_set_wall(width - 1, y)


func _rebuild_floor_list() -> void:
	floor_cells.clear()
	for y in height:
		for x in width:
			if not _is_wall(x, y):
				floor_cells.append(Vector2i(x, y))


func _connect_spawn_to_exit() -> void:
	_compute_distance()
	if boss:
		return
	if distance[_idx(exit_cell.x, exit_cell.y)] < 0:
		_carve_corridor(spawn, exit_cell, 2)
		_carve_room(exit_cell, 4)
		_rebuild_floor_list()
		_compute_distance()


func _compute_distance() -> void:
	distance.resize(width * height)
	distance.fill(-1)
	if _is_wall(spawn.x, spawn.y):
		_set_floor(spawn.x, spawn.y)
	var queue: Array[Vector2i] = [spawn]
	distance[_idx(spawn.x, spawn.y)] = 0
	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		var d := distance[_idx(p.x, p.y)]
		for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = p + dir
			if q.x < 0 or q.y < 0 or q.x >= width or q.y >= height:
				continue
			var qi := _idx(q.x, q.y)
			if distance[qi] != -1 or _is_wall(q.x, q.y):
				continue
			distance[qi] = d + 1
			queue.append(q)


func _place_points_of_interest() -> void:
	if boss:
		ore_cells = _pick_cells(6, 5, 9999, 8)
		pickup_cells = _pick_cells(7, 8, 9999, 7)
		vent_cells = [
			Vector2i(width / 2 - 16, height / 2 + 4),
			Vector2i(width / 2 + 16, height / 2 + 4),
			Vector2i(width / 2 - 10, height / 2 - 9),
			Vector2i(width / 2 + 10, height / 2 - 9),
		]
		return

	var core_count := int(sector_data.get("cores", 3))
	shard_cells = _pick_spread_cells(core_count, 10.0, 9999)
	for c in shard_cells:
		_used[_idx(c.x, c.y)] = true
		# Carve a small pocket around each shard so it is never buried.
		_carve_room(c, 1)

	var ore_mult := 1.0 + GameState.contract_mod("ore", 0.0)
	ore_cells = _pick_cells(int(round(float(sector_data.get("ore", 20)) * ore_mult)), 10, 9999, 7)
	enemy_cells = _pick_cells(int(sector_data.get("enemy_count", 6)), 14, 9999, 9)
	vent_cells = _pick_cells(int(sector_data.get("hazards", 3)), 12, 9999, 10)
	pickup_cells = _pick_cells(13 + sector * 3, 8, 9999, 5)

	# A guaranteed oxygen and repair cache near the midpoint.
	var mid := _pick_cells(1, 15, 9999, 0)
	if not mid.is_empty():
		pickup_cells.append(mid[0])
		_used[_idx(mid[0].x, mid[0].y)] = true


func _pick_cells(count: int, min_from_spawn: int, max_from_spawn: int, spacing: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var attempts := 0
	while out.size() < count and attempts < count * 60 + 200:
		attempts += 1
		var p := _random_cell(3)
		if not is_floor(p.x, p.y):
			continue
		var d := distance[_idx(p.x, p.y)]
		if d < min_from_spawn or d > max_from_spawn:
			continue
		if _used.has(_idx(p.x, p.y)):
			continue
		if spacing > 0:
			var too_close := false
			for q in out:
				if absi(q.x - p.x) + absi(q.y - p.y) < spacing:
					too_close = true
					break
			if too_close:
				continue
		# Never place objects inside the spawn or exit room.
		if _dist_cells(p, spawn) < 4 or (not boss and _dist_cells(p, exit_cell) < 4):
			continue
		out.append(p)
		_used[_idx(p.x, p.y)] = true
	return out


func _pick_spread_cells(count: int, min_spacing: float, max_from_spawn: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if count <= 0:
		return out
	var candidates: Array[Vector2i] = []
	for c in floor_cells:
		var d := distance[_idx(c.x, c.y)]
		if d >= 12 and d <= max_from_spawn and not _used.has(_idx(c.x, c.y)):
			candidates.append(c)
	# Sample from the far half of the map to encourage exploration.
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return distance[_idx(a.x, a.y)] > distance[_idx(b.x, b.y)]
	)
	for c in candidates:
		var ok := true
		for q in out:
			if c.distance_to(q) < min_spacing:
				ok = false
				break
		if ok and _dist_cells(c, spawn) > 8 and _dist_cells(c, exit_cell) > 6:
			out.append(c)
			if out.size() >= count:
				break
	if out.size() < count:
		for c in candidates:
			if not out.has(c):
				out.append(c)
				if out.size() >= count:
					break
	return out


func _carve_room(center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if not _is_inside(x, y):
				continue
			if x < 2 or y < 2 or x >= width - 2 or y >= height - 2:
				continue
			var d := Vector2(x - center.x, y - center.y).length()
			if d <= float(radius) + 0.35:
				_set_floor(x, y)


func _carve_corridor(a: Vector2i, b: Vector2i, radius: int) -> void:
	var p := a
	var guard := 0
	while p != b and guard < width * height * 3:
		guard += 1
		_carve_circle(p, radius)
		var dx := signi(b.x - p.x)
		var dy := signi(b.y - p.y)
		if rng.randf() < 0.55 and dx != 0:
			p.x += dx
		elif dy != 0:
			p.y += dy
		elif dx != 0:
			p.x += dx
		# Occasional wiggle.
		if rng.randf() < 0.08:
			var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
			for d in dirs:
				if not _is_wall(p.x + d.x, p.y + d.y):
					p += d
					break
	_carve_circle(b, radius)


func _carve_circle(center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if not _is_inside(x, y):
				continue
			if x < 2 or y < 2 or x >= width - 2 or y >= height - 2:
				continue
			if Vector2(x - center.x, y - center.y).length() <= float(radius) + 0.3:
				_set_floor(x, y)


func _floor_neighbours(p: Vector2i) -> int:
	var n := 0
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not _is_wall(p.x + d.x, p.y + d.y):
			n += 1
	return n


func _random_cell(margin: int) -> Vector2i:
	return Vector2i(rng.randi_range(margin, width - margin - 1), rng.randi_range(margin, height - margin - 1))


func _dist_cells(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a).distance_to(Vector2(b))


func _idx(x: int, y: int) -> int:
	return y * width + x


func _is_inside(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


func _is_wall(x: int, y: int) -> bool:
	if not _is_inside(x, y):
		return true
	return cells[_idx(x, y)] == WALL


func is_floor(x: int, y: int) -> bool:
	return not _is_wall(x, y)


func is_wall(x: int, y: int) -> bool:
	return _is_wall(x, y)


func _set_floor(x: int, y: int) -> void:
	if _is_inside(x, y):
		cells[_idx(x, y)] = FLOOR


func _set_wall(x: int, y: int) -> void:
	if _is_inside(x, y):
		cells[_idx(x, y)] = WALL


func world_pos(cell: Vector2i) -> Vector2:
	return Vector2(cell) * float(CELL) + Vector2(CELL * 0.5, CELL * 0.5)


func world_rect() -> Rect2:
	return Rect2(0, 0, width * CELL, height * CELL)


func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / CELL), floori(pos.y / CELL))


func is_wall_at(pos: Vector2) -> bool:
	var c := cell_of(pos)
	return _is_wall(c.x, c.y)
