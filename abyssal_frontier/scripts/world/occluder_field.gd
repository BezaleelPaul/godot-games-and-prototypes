class_name OccluderField
extends Node2D
## Shadow casters for the trench, generated from the level grid.
##
## The cave itself is baked into one texture, so there are no tile nodes to hang
## occluders on. Walls are merged into rectangles (the same greedy pass the
## collision builder uses) and only the rectangles that touch walkable floor are
## kept - everything else is interior rock that can never cast a visible shadow.
##
## Built once per sector at load. A typical trench yields well under a hundred
## polygons, which one lamp can afford.

const INFLATE := 2.0  # overlap the seam so light does not leak at the edges


func build(gen: LevelGenerator) -> int:
	var cell := LevelGenerator.CELL
	var used := PackedByteArray()
	used.resize(gen.width * gen.height)
	used.fill(0)
	var made := 0

	for y in gen.height:
		for x in gen.width:
			var idx := y * gen.width + x
			if used[idx] == 1 or gen.is_floor(x, y):
				continue
			if not _touches_floor(gen, x, y):
				continue

			var max_x := x
			while max_x + 1 < gen.width:
				var i2 := y * gen.width + max_x + 1
				if used[i2] == 1 or gen.is_floor(max_x + 1, y) or not _touches_floor(gen, max_x + 1, y):
					break
				max_x += 1

			var max_y := y
			while max_y + 1 < gen.height:
				var row_ok := true
				for xx in range(x, max_x + 1):
					var i3 := (max_y + 1) * gen.width + xx
					if used[i3] == 1 or gen.is_floor(xx, max_y + 1) or not _touches_floor(gen, xx, max_y + 1):
						row_ok = false
						break
				if not row_ok:
					break
				max_y += 1

			for yy in range(y, max_y + 1):
				for xx in range(x, max_x + 1):
					used[yy * gen.width + xx] = 1

			_add_rect(x, y, max_x, max_y, cell)
			made += 1

	return made


func _add_rect(x0: int, y0: int, x1: int, y1: int, cell: int) -> void:
	var w := float(x1 - x0 + 1) * cell + INFLATE * 2.0
	var h := float(y1 - y0 + 1) * cell + INFLATE * 2.0
	var poly := OccluderPolygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(-w * 0.5, -h * 0.5),
		Vector2(w * 0.5, -h * 0.5),
		Vector2(w * 0.5, h * 0.5),
		Vector2(-w * 0.5, h * 0.5),
	])
	var o := LightOccluder2D.new()
	o.occluder = poly
	o.position = Vector2(
		(float(x0) + float(x1 - x0 + 1) * 0.5) * cell,
		(float(y0) + float(y1 - y0 + 1) * 0.5) * cell
	)
	add_child(o)


func _touches_floor(gen: LevelGenerator, x: int, y: int) -> bool:
	if gen.is_floor(x - 1, y) or gen.is_floor(x + 1, y):
		return true
	return gen.is_floor(x, y - 1) or gen.is_floor(x, y + 1)
