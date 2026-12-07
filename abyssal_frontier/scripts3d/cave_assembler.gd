class_name CaveAssembler
extends RefCounted
## Places the authored cave kit (rooms + props) onto the procedural corridor
## graph. Corridors stay procedural because prefab tubes cannot join at
## arbitrary angles; rooms have one opening, so they snap to a node cleanly.

const ROOMS := {
	"shard": "res://assets/models/cave/room_shard.glb",
	"gate": "res://assets/models/cave/room_gate.glb",
	"entry": "res://assets/models/cave/room_entry.glb",
}
const PROPS := {
	"kelp": "res://assets/models/cave/prop_kelp.glb",
	"coral": "res://assets/models/cave/prop_coral.glb",
	"stalactites": "res://assets/models/cave/prop_stalactites.glb",
	"boulders": "res://assets/models/cave/prop_boulders.glb",
}


static func decorate(root: Node3D, field: TrenchField3D, sector: int,
		rock_mat: Material, kelp: int, coral: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + sector * 37
	_place_room(root, ROOMS["shard"], field.shard_pos, field, rock_mat)
	_place_room(root, ROOMS["gate"], field.exit_pos, field, rock_mat)
	_scatter(root, field, rng, "kelp", kelp)
	_scatter(root, field, rng, "coral", coral)
	_scatter(root, field, rng, "stalactites", 3)
	_scatter(root, field, rng, "boulders", 3)


static func _nearest_node(field: TrenchField3D, pos: Vector3) -> int:
	var best := 0
	var best_d := 1.0e20
	for i in range(field.node_pos.size()):
		var d := field.node_pos[i].distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


## Direction continuing out through the node, away from the corridor.
static func _out_dir(field: TrenchField3D, node: int) -> Vector3:
	for i in range(field.segment_count()):
		if field.seg_b[i] == node:
			return (field.b[i] - field.a[i]).normalized()
		if field.seg_a[i] == node:
			return (field.a[i] - field.b[i]).normalized()
	return Vector3.FORWARD


static func _place_room(root: Node3D, path: String, pos: Vector3,
		field: TrenchField3D, rock_mat: Material) -> void:
	if not ResourceLoader.exists(path):
		return
	var packed: PackedScene = load(path)
	if packed == null:
		return
	var node := _nearest_node(field, pos)
	var radius: float = field.node_r[node]
	var dir := _out_dir(field, node)
	var room := packed.instantiate()
	root.add_child(room)
	room.global_position = pos
	var s: float = radius / 8.0
	room.scale = Vector3(s, s, s)
	room.look_at(pos + dir, Vector3.UP)
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = rock_mat


static func _scatter(root: Node3D, field: TrenchField3D,
		rng: RandomNumberGenerator, kind: String, count: int) -> void:
	if count <= 0 or not ResourceLoader.exists(PROPS[kind]):
		return
	var packed: PackedScene = load(PROPS[kind])
	if packed == null:
		return
	for i in range(count):
		var seg := rng.randi_range(0, field.segment_count() - 1)
		var t := rng.randf_range(0.12, 0.88)
		var c: Vector3 = field.a[seg].lerp(field.b[seg], t)
		var dir := (field.b[seg] - field.a[seg]).normalized()
		var right := dir.cross(Vector3.UP)
		if right.length() < 0.01:
			right = dir.cross(Vector3.RIGHT)
		right = right.normalized()
		var up := right.cross(dir).normalized()
		var r := lerpf(field.ra[seg], field.rb[seg], t)
		var ang := 0.0
		match kind:
			"stalactites":
				ang = PI * 0.5 + rng.randf_range(-0.4, 0.4)
			"boulders":
				ang = -PI * 0.5 + rng.randf_range(-0.4, 0.4)
			_:
				ang = rng.randf_range(0.0, TAU) * 0.5 - PI * 0.25
		var surf := right * cos(ang) * 1.15 + up * sin(ang) * 0.98
		var inst: Node3D = packed.instantiate()
		root.add_child(inst)
		inst.global_position = c + surf * r * 0.93
		var s := rng.randf_range(0.8, 1.9)
		inst.scale = Vector3(s, s, s) * (r / 8.0) * 0.6
		inst.rotate_y(rng.randf_range(0.0, TAU))
