extends RefCounted
class_name NavField
## BFS flow field over the level grid.
##
## Every walkable cell stores its step distance to the player, so predators can
## choose the neighbour with the lowest value instead of pathfinding from
## scratch. Built once every 0.45 s by World, then queried by each enemy.

var _field := PackedInt32Array()


## Rebuild the field from `origin`. Leaves the field empty when the origin is
## outside the grid or inside a wall.
func rebuild(gen: LevelGenerator, origin: Vector2) -> void:
	if gen == null:
		_field = PackedInt32Array()
		return
	var total := gen.width * gen.height
	if _field.size() != total:
		_field.resize(total)
	_field.fill(-1)
	var c := gen.cell_of(origin)
	if c.x < 0 or c.y < 0 or c.x >= gen.width or c.y >= gen.height:
		return
	if gen.is_wall(c.x, c.y):
		return
	var start := c.y * gen.width + c.x
	_field[start] = 0
	var queue := PackedInt32Array([start])
	var head := 0
	while head < queue.size():
		var idx := queue[head]
		head += 1
		var d := _field[idx]
		var x := idx % gen.width
		var y := int(idx / gen.width)
		for off in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var nx: int = x + int(off.x)
			var ny: int = y + int(off.y)
			if nx < 0 or ny < 0 or nx >= gen.width or ny >= gen.height:
				continue
			var ni := ny * gen.width + nx
			if _field[ni] != -1 or gen.is_wall(nx, ny):
				continue
			_field[ni] = d + 1
			queue.append(ni)


## Unit direction of the next step toward the player, or ZERO if unreachable.
func direction(gen: LevelGenerator, from: Vector2) -> Vector2:
	if gen == null or _field.size() != gen.width * gen.height:
		return Vector2.ZERO
	var c := gen.cell_of(from)
	if c.x < 0 or c.y < 0 or c.x >= gen.width or c.y >= gen.height:
		return Vector2.ZERO
	var d := _field[c.y * gen.width + c.x]
	if d <= 0:
		return Vector2.ZERO
	var best := d
	var best_dir := Vector2.ZERO
	for off in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var nx: int = c.x + int(off.x)
		var ny: int = c.y + int(off.y)
		if nx < 0 or ny < 0 or nx >= gen.width or ny >= gen.height:
			continue
		var qd := _field[ny * gen.width + nx]
		if qd >= 0 and qd < best:
			best = qd
			best_dir = Vector2(off)
	return best_dir.normalized()
