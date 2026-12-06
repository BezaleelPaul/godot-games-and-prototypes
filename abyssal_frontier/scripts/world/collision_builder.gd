extends RefCounted
class_name CollisionBuilder
## Builds the static trench walls from the level grid.
##
## Greedy rectangle merging keeps the collision shape count far below one per
## grid row (~97 merged rectangles on a full sector instead of thousands).


## Return a StaticBody2D holding merged wall rectangles for `gen`.
static func build(gen: LevelGenerator, cell: int) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "TrenchWalls"
	body.collision_layer = 1
	body.collision_mask = 0
	var used := PackedByteArray()
	used.resize(gen.width * gen.height)
	used.fill(0)
	for y in gen.height:
		for x in gen.width:
			var idx := y * gen.width + x
			if used[idx] == 1 or gen.is_floor(x, y):
				continue
			var max_x := x
			while max_x + 1 < gen.width and not gen.is_floor(max_x + 1, y) and used[y * gen.width + max_x + 1] == 0:
				max_x += 1
			var max_y := y
			while max_y + 1 < gen.height:
				var row_ok := true
				for xx in range(x, max_x + 1):
					if gen.is_floor(xx, max_y + 1) or used[(max_y + 1) * gen.width + xx] == 1:
						row_ok = false
						break
				if not row_ok:
					break
				max_y += 1
			for yy in range(y, max_y + 1):
				for xx in range(x, max_x + 1):
					used[yy * gen.width + xx] = 1
			var w := (max_x - x + 1) * cell
			var h := (max_y - y + 1) * cell
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(w, h)
			shape.shape = rect
			shape.position = Vector2(x * cell + w * 0.5, y * cell + h * 0.5)
			body.add_child(shape)
	return body
