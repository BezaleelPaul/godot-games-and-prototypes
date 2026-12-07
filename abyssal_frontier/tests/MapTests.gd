extends Node
## Headless validation of the authored trench maps.
##
## Loads each map the same way the game does, then checks the things that make
## a layout playable: connectivity, marker spacing, hull clearance, radii,
## rooms and enemy placement. Maps are authored by tools/maps/build_maps.py.

var pass_count := 0
var fail_count := 0
var _failures: Array[String] = []

const AUTHORED := [0, 3, 8]


func _ready() -> void:
	print("=== TRENCH MAP TESTS ===")
	await get_tree().process_frame
	for index in AUTHORED:
		_test_authored(index)
	_test_fallback()
	print("=== RESULT: %d PASSED, %d FAILED ===" % [pass_count, fail_count])
	if fail_count > 0:
		for f in _failures:
			print("FAILED: ", f)
	get_tree().quit(0 if fail_count == 0 else 1)


func check(cond: bool, label: String) -> void:
	if cond:
		pass_count += 1
		print("PASS  ", label)
	else:
		fail_count += 1
		_failures.append(label)
		print("FAIL  ", label)


func _node_at(field: TrenchField3D, pos: Vector3) -> int:
	return field.nearest_node(pos)


func _reachable(field: TrenchField3D, from: int) -> Dictionary:
	var seen := {from: true}
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var cur: int = queue.pop_back()
		for i in range(field.segment_count()):
			var n := -1
			if field.seg_a[i] == cur:
				n = field.seg_b[i]
			elif field.seg_b[i] == cur:
				n = field.seg_a[i]
			if n >= 0 and not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


func _test_authored(index: int) -> void:
	var tag := "sector %02d" % (index + 1)
	var path := MapLibrary.path_for(index)
	check(FileAccess.file_exists(path), "%s has an authored map file" % tag)
	var map := MapLibrary.load_sector(index)
	check(not map.is_empty(), "%s map parses" % tag)
	if map.is_empty():
		return

	var field := TrenchField3D.new()
	check(field.load_map(map), "%s map builds a field" % tag)
	check(field.node_pos.size() >= 10, "%s has a real layout (%d nodes)"
		% [tag, field.node_pos.size()])
	check(field.segment_count() >= field.node_pos.size() - 4,
		"%s connects its nodes" % tag)

	# Hull has room to turn everywhere the design puts a junction.
	var min_r := 1.0e9
	for r in field.node_r:
		min_r = minf(min_r, r)
	check(min_r >= 5.5, "%s keeps every junction wide enough (min %.1fm)"
		% [tag, min_r])

	# The three markers must be distinct places, not the same node.
	var s := _node_at(field, field.start_pos)
	var e := _node_at(field, field.exit_pos)
	var sh := _node_at(field, field.shard_pos)
	check(s != e and s != sh and e != sh, "%s markers are distinct nodes" % tag)

	var seen := _reachable(field, s)
	check(seen.has(e), "%s start reaches the exit" % tag)
	check(seen.has(sh), "%s start reaches the shard" % tag)
	check(seen.size() == field.node_pos.size(), "%s has no orphaned corridor"
		% tag)

	# The sub spawns at the start node; the hull must be clear there.
	for pair in [["start", field.start_pos], ["exit", field.exit_pos],
			["shard", field.shard_pos]]:
		var q := field.query(pair[1])
		check(q.clearance >= 2.4, "%s %s is clear for the hull (%.1fm)"
			% [tag, pair[0], q.clearance])

	# Authored contacts must sit inside the tunnel, not in the rock.
	var inside := true
	for pos in field.enemy_pos:
		if field.query(pos).clearance < 1.4:
			inside = false
	check(field.enemy_pos.size() >= 2 and inside,
		"%s places %d contacts inside the tunnel" % [tag, field.enemy_pos.size()])

	# Rooms must reference real nodes and known kinds.
	var rooms_ok := not field.rooms.is_empty()
	for room in field.rooms:
		var node := int(room.get("node", -1))
		if node < 0 or node >= field.node_pos.size():
			rooms_ok = false
		if not CaveAssembler.ROOMS.has(String(room.get("kind", ""))):
			rooms_ok = false
	check(rooms_ok, "%s declares valid rooms" % tag)


func _test_fallback() -> void:
	# A sector with no authored map must still generate and be playable.
	var field := TrenchField3D.new()
	field.build_sector(1, 4242)
	check(field.segment_count() > 10, "procedural fallback builds a trench")
	check(field.query(field.start_pos).clearance > 2.0,
		"fallback start is clear")
	check(not field.rooms.is_empty(), "fallback registers its rooms")
