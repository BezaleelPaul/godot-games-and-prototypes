class_name TrenchField3D
extends RefCounted
## Analytic trench: a union of tapered capsule corridors.
##
## Collision is a distance query rather than a mesh, so the hull can never
## wedge: it is always pushed back to the nearest point inside the tunnel and
## the outward velocity is removed. The visual mesh is built separately.

var a := PackedVector3Array()
var b := PackedVector3Array()
var ra := PackedFloat32Array()
var rb := PackedFloat32Array()

var node_pos := PackedVector3Array()
var node_r := PackedFloat32Array()
var seg_a := PackedInt32Array()
var seg_b := PackedInt32Array()

var start_pos := Vector3.ZERO
var exit_pos := Vector3.ZERO
var shard_pos := Vector3.ZERO
var enemy_pos: Array[Vector3] = []
var route: Array[Vector3] = []
## Rooms the assembler should place: [{"kind": "shard", "node": 12}, ...].
var rooms: Array[Dictionary] = []


func add_segment(p0: Vector3, p1: Vector3, r0: float, r1: float) -> void:
	a.append(p0)
	b.append(p1)
	ra.append(r0)
	rb.append(r1)
	seg_a.append(-1)
	seg_b.append(-1)


func add_segment_i(ia: int, ib: int, r0: float, r1: float) -> void:
	a.append(node_pos[ia])
	b.append(node_pos[ib])
	ra.append(r0)
	rb.append(r1)
	seg_a.append(ia)
	seg_b.append(ib)


func add_node(p: Vector3, r: float) -> int:
	node_pos.append(p)
	node_r.append(r)
	return node_pos.size() - 1


func segment_count() -> int:
	return a.size()


## Nearest boundary of the corridor union. `clearance` is positive inside.
func query(p: Vector3) -> Dictionary:
	var best_clear := -1.0e20
	var best_q := Vector3.ZERO
	var best_normal := Vector3.UP
	var best_radius := 1.0
	var best_dir := Vector3.FORWARD
	for i in a.size():
		var ab := b[i] - a[i]
		var l2 := ab.length_squared()
		var t := 0.0
		if l2 > 0.0001:
			t = clampf((p - a[i]).dot(ab) / l2, 0.0, 1.0)
		var q := a[i] + ab * t
		var r := lerpf(ra[i], rb[i], t)
		var d := p.distance_to(q)
		var clear := r - d
		if clear > best_clear:
			best_clear = clear
			best_q = q
			best_radius = r
			var n := p - q
			best_normal = n.normalized() if n.length() > 0.001 else Vector3.UP
			best_dir = ab.normalized() if l2 > 0.0001 else Vector3.FORWARD
	return {
		"clearance": best_clear,
		"nearest": best_q,
		"radius": best_radius,
		"normal": best_normal,
		"dir": best_dir,
	}


## Build a field from an authored map (tools/maps/build_maps.py). Returns
## false when the data is unusable so the caller can fall back to generation.
func load_map(map: Dictionary) -> bool:
	var nodes: Array = map.get("nodes", [])
	var segs: Array = map.get("segments", [])
	if nodes.size() < 2 or segs.is_empty():
		return false
	for n in nodes:
		var p: Array = n.get("p", [])
		if p.size() < 3:
			return false
		add_node(Vector3(float(p[0]), float(p[1]), float(p[2])),
			maxf(5.0, float(n.get("r", 8.0))))
	for s in segs:
		var ia := int(s.get("a", -1))
		var ib := int(s.get("b", -1))
		if ia < 0 or ib < 0 or ia == ib:
			return false
		if ia >= node_pos.size() or ib >= node_pos.size():
			return false
		add_segment_i(ia, ib, float(s.get("ra", node_r[ia])),
			float(s.get("rb", node_r[ib])))

	var marks: Dictionary = map.get("markers", {})
	start_pos = node_pos[_mark(marks, "start", 0)]
	exit_pos = node_pos[_mark(marks, "exit", node_pos.size() - 1)]
	shard_pos = node_pos[_mark(marks, "shard", node_pos.size() - 1)]

	route.clear()
	for p in node_pos:
		route.append(p)
	enemy_pos.clear()
	for e in map.get("enemies", []):
		enemy_pos.append(Vector3(float(e[0]), float(e[1]), float(e[2])))

	rooms.clear()
	for r in map.get("rooms", []):
		rooms.append({"kind": String(r.get("kind", "gate")),
			"node": clampi(int(r.get("node", 0)), 0, node_pos.size() - 1)})
	return true


func _mark(marks: Dictionary, key: String, fallback: int) -> int:
	return clampi(int(marks.get(key, fallback)), 0, node_pos.size() - 1)


func nearest_node(p: Vector3) -> int:
	var best := 0
	var best_d := 1.0e20
	for i in range(node_pos.size()):
		var d := node_pos[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	return best


const SECTOR_SHAPE := [
	{"nodes": 16, "rmin": 7.0, "rmax": 9.5, "branches": 2, "pitch": -0.05, "loop": true},
	{"nodes": 18, "rmin": 5.8, "rmax": 8.0, "branches": 3, "pitch": -0.08, "loop": true},
	{"nodes": 16, "rmin": 6.5, "rmax": 9.0, "branches": 2, "pitch": -0.05, "loop": false},
	{"nodes": 18, "rmin": 5.4, "rmax": 7.6, "branches": 2, "pitch": -0.12, "loop": true},
	{"nodes": 16, "rmin": 6.0, "rmax": 8.5, "branches": 2, "pitch": -0.10, "loop": false},
	{"nodes": 18, "rmin": 6.5, "rmax": 9.5, "branches": 3, "pitch": -0.04, "loop": true},
	{"nodes": 20, "rmin": 7.5, "rmax": 11.0, "branches": 2, "pitch": -0.02, "loop": true},
	{"nodes": 16, "rmin": 6.0, "rmax": 8.0, "branches": 2, "pitch": -0.08, "loop": false},
	{"nodes": 18, "rmin": 7.0, "rmax": 10.0, "branches": 2, "pitch": -0.09, "loop": true},
]


func build_slice(seed_value: int) -> void:
	build_sector(0, seed_value)


func build_sector(index: int, seed_value: int) -> void:
	var shape: Dictionary = SECTOR_SHAPE[clampi(index, 0, SECTOR_SHAPE.size() - 1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pos := Vector3.ZERO
	var yaw := 0.0
	var pitch: float = shape["pitch"]
	var radius: float = (shape["rmin"] + shape["rmax"]) * 0.5
	start_pos = pos
	var prev_node := add_node(pos, radius)
	route.append(pos)

	var nodes: int = shape["nodes"]
	var branches: int = shape["branches"]
	var branch_at: Array[int] = []
	for b in range(branches):
		branch_at.append(3 + int(round(float(b) * float(nodes - 4) / float(maxi(1, branches)))))
	for i in range(nodes):
		yaw += rng.randf_range(-0.42, 0.42)
		pitch = clampf(pitch + rng.randf_range(-0.09, 0.09), -0.34, 0.16)
		var dir := Vector3(sin(yaw), pitch, -cos(yaw)).normalized()
		var step := rng.randf_range(15.0, 23.0)
		var next := pos + dir * step
		var r2 := clampf(radius + rng.randf_range(-1.6, 1.6), shape["rmin"], shape["rmax"])
		# Occasional chambers widen the passage into a room.
		if i == int(nodes * 0.3) or i == int(nodes * 0.7):
			r2 = minf(r2 * 1.35, 13.5)
		var next_node := add_node(next, r2)
		add_segment_i(prev_node, next_node, radius, r2)
		prev_node = next_node
		pos = next
		radius = r2
		route.append(pos)
		if i in branch_at:
			_make_branch(rng, prev_node, pos, radius, yaw, i)
		if i == 3 or i == 6 or i == int(nodes * 0.75) or i == nodes - 2:
			enemy_pos.append(pos + Vector3(rng.randf_range(-2, 2), 1.2,
				rng.randf_range(-2, 2)))

	# A loop makes the cave a network instead of a single corridor snake.
	if bool(shape["loop"]) and nodes > 9:
		add_segment_i(3, mini(8, nodes - 2), 6.2, 6.2)

	exit_pos = pos
	# The shard chamber is the end of the last branch.
	if shard_pos == Vector3.ZERO:
		shard_pos = pos + Vector3(0, 3, 0)
	rooms.clear()
	rooms.append({"kind": "shard", "node": nearest_node(shard_pos)})
	rooms.append({"kind": "gate", "node": nearest_node(exit_pos)})


func _make_branch(rng: RandomNumberGenerator, origin_node: int, origin: Vector3,
		radius: float, yaw: float, index: int) -> void:
	var side := 1.0 if rng.randf() > 0.5 else -1.0
	var dir := Vector3(sin(yaw + side * 1.15), rng.randf_range(-0.12, 0.14),
		-cos(yaw + side * 1.15)).normalized()
	var p := origin
	var r := radius * 0.92
	var node := origin_node
	for step in range(3):
		var nxt := p + dir * rng.randf_range(10.0, 15.0)
		var nxt_node := add_node(nxt, r * 1.06)
		add_segment_i(node, nxt_node, r, r * 1.06)
		node = nxt_node
		p = nxt
		r *= 1.06
		dir = (dir + Vector3(rng.randf_range(-0.18, 0.18),
			rng.randf_range(-0.10, 0.10), rng.randf_range(-0.18, 0.18))).normalized()
	# Widen the final chamber.
	node_r[node] = maxf(r, 12.0)
	if index == 9:
		shard_pos = p
