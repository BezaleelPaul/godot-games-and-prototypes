extends Node
## Headless checks for the 3D damage model and asset scale.
##
## These run without rendering: the part classifier and the subsystem effects
## are pure functions, and the model lengths come from imported AABBs.

var pass_count := 0
var fail_count := 0
var _failures: Array[String] = []

const SUB_LENGTH_RANGE := Vector2(3.0, 4.8)
const FISH_LENGTH_RANGE := Vector2(1.4, 2.8)


func _ready() -> void:
	print("=== 3D SYSTEMS TESTS ===")
	await get_tree().process_frame
	_test_hit_parts()
	_test_effects()
	await _test_damage_flow()
	await _test_scale()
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


func _test_hit_parts() -> void:
	# Hull space: -Z bow, +Z stern, +X starboard.
	check(Sub3D.part_for_hit(Vector3(0, 0, -1.3)) == "viewport",
		"a bite on the nose hits the viewport")
	check(Sub3D.part_for_hit(Vector3(-0.6, 0, 1.4)) == "thruster_port",
		"a bite from behind-left hits the port thruster")
	check(Sub3D.part_for_hit(Vector3(0.6, 0, 1.4)) == "thruster_stbd",
		"a bite from behind-right hits the starboard thruster")
	check(Sub3D.part_for_hit(Vector3(-0.6, 0, 0.2)) == "tank_port",
		"a bite on the port flank hits the port tank")
	check(Sub3D.part_for_hit(Vector3(0.6, 0, 0.2)) == "tank_stbd",
		"a bite on the starboard flank hits the starboard tank")
	check(Sub3D.part_for_hit(Vector3(0.3, -0.5, -0.4)) == "arm",
		"a bite under the nose hits the manipulator")
	check(Sub3D.part_for_hit(Vector3(0, 0, 0)) == "hull",
		"a bite on the body hits the hull")


func _test_effects() -> void:
	var full := {
		"viewport": 1.0, "lights": 1.0, "thruster_port": 1.0,
		"thruster_stbd": 1.0, "tank_port": 1.0, "tank_stbd": 1.0,
		"reactor": 1.0, "arm": 1.0,
	}
	var hurt := full.duplicate()
	hurt["thruster_port"] = 0.0
	var both := hurt.duplicate()
	both["thruster_stbd"] = 0.0

	check(Sub3D.speed_factor(full) == 1.0, "undamaged thrust is full")
	check(Sub3D.speed_factor(hurt) < 0.95,
		"one dead thruster costs speed (%.2f)" % Sub3D.speed_factor(hurt))
	check(Sub3D.speed_factor(both) < Sub3D.speed_factor(hurt),
		"both dead costs more")
	check(Sub3D.speed_factor(both) >= 0.5, "both dead still leaves steerage")

	var cracked := full.duplicate()
	cracked["viewport"] = 0.0
	check(Sub3D.light_factor(cracked) < 0.65, "cracks scatter the lamp")
	check(Sub3D.o2_drain(cracked) > Sub3D.o2_drain(full),
		"a cracked viewport leaks oxygen")

	var reactor := full.duplicate()
	reactor["reactor"] = 0.0
	check(Sub3D.power_drain(reactor) > Sub3D.power_drain(full),
		"a damaged reactor drains power faster")
	check(not Sub3D.can_boost(reactor), "a dead reactor locks boost")
	check(Sub3D.can_boost(full), "a healthy reactor allows boost")

	var tank := full.duplicate()
	tank["tank_port"] = 0.0
	check(Sub3D.drift_factor(tank) > 0.5, "a breached tank pulls to one side")
	check(absf(Sub3D.drift_factor(full)) < 0.001, "matched tanks drift nothing")


func _test_damage_flow() -> void:
	var sub := Sub3D.new()
	add_child(sub)
	await get_tree().process_frame
	sub.global_position = Vector3.ZERO
	sub.global_basis = Basis.IDENTITY

	var hull_before := sub.hull
	sub.bite(Vector3(0, 0, -2.0), 6.0)
	check(sub.parts["viewport"] < 1.0, "a bite from the front damages the viewport")
	check(sub.parts["thruster_port"] == 1.0, "and leaves the thrusters alone")
	check(sub.hull < hull_before, "the bite still costs hull integrity")

	sub.bite(Vector3(-0.6, 0, 2.0), 6.0)
	check(sub.parts["thruster_port"] < 1.0, "a rear bite damages the port drive")

	sub.damage_part("thruster_port", 5.0)
	check(sub.parts["thruster_port"] == 0.0, "subsystem damage clamps at zero")

	var hurt: Array = sub.damaged_parts(3)
	check(hurt.size() >= 2, "damaged_parts reports the worst components")

	sub.repair(1.0)
	check(sub.parts["thruster_port"] == 1.0, "repair restores a subsystem")
	check(sub.parts["viewport"] == 1.0, "repair restores every subsystem")
	sub.queue_free()
	await get_tree().process_frame


func _model_length(root: Node3D, scale_mul := 1.0) -> float:
	var lo := Vector3(1.0e9, 1.0e9, 1.0e9)
	var hi := Vector3(-1.0e9, -1.0e9, -1.0e9)
	root.scale = Vector3.ONE * scale_mul
	add_child(root)
	await get_tree().process_frame
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mi.global_transform * mi.get_aabb()
		lo = Vector3(minf(lo.x, box.position.x), minf(lo.y, box.position.y),
			minf(lo.z, box.position.z))
		hi = Vector3(maxf(hi.x, box.end.x), maxf(hi.y, box.end.y),
			maxf(hi.z, box.end.z))
	root.queue_free()
	return hi.z - lo.z


func _test_scale() -> void:
	var sub_scene: PackedScene = load("res://assets/models/nereid.glb")
	var fish_scene: PackedScene = load("res://assets/models/angler3d.glb")
	check(sub_scene != null and fish_scene != null, "both models import")
	if sub_scene == null or fish_scene == null:
		return

	var sub_len: float = await _model_length(sub_scene.instantiate(), 1.0)
	var fish_len: float = await _model_length(fish_scene.instantiate(),
		Creature3D.MODEL_SCALE)
	check(sub_len >= SUB_LENGTH_RANGE.x and sub_len <= SUB_LENGTH_RANGE.y,
		"NEREID is %.2f m long" % sub_len)
	check(fish_len >= FISH_LENGTH_RANGE.x and fish_len <= FISH_LENGTH_RANGE.y,
		"angler is %.2f m long" % fish_len)
	check(fish_len < sub_len * 0.78,
		"the fish is clearly smaller than the boat (%.2f vs %.2f)"
		% [fish_len, sub_len])
