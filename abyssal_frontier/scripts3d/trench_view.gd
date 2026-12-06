class_name TrenchView3D
extends RefCounted
## Builds the visible rock shell for a TrenchField3D.
##
## Corridors become faceted, noise-displaced tubes. At every node the tube rims
## are stitched to each other (or capped at a dead end), so bends are watertight
## instead of showing a wedge of void. Vertex normals always point into the
## tunnel, so the shell lights correctly from the sub's headlamp.

const COLS := 30


static func build(field: TrenchField3D, rock: Material, joint: Material) -> Node3D:
	var root := Node3D.new()
	root.name = "TrenchShell"
	var noise := FastNoiseLite.new()
	noise.frequency = 0.16
	noise.fractal_octaves = 4
	var fine := FastNoiseLite.new()
	fine.frequency = 0.46
	fine.fractal_octaves = 2
	var coarse := FastNoiseLite.new()
	coarse.frequency = 0.075
	coarse.fractal_octaves = 2

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends := {}

	for i in range(field.segment_count()):
		var pa: Vector3 = field.a[i]
		var pb: Vector3 = field.b[i]
		var dir := (pb - pa).normalized()
		var length := pa.distance_to(pb)
		var steps := maxi(3, int(ceil(length / 1.0)))
		var ext := 0.6 / maxf(length, 0.1)
		var right := dir.cross(Vector3.UP)
		if right.length() < 0.01:
			right = dir.cross(Vector3.RIGHT)
		right = right.normalized()
		var up := right.cross(dir).normalized()

		var prev: Dictionary = {}
		for s in range(steps + 1):
			var t := lerpf(-ext, 1.0 + ext, float(s) / float(steps))
			var c := pa.lerp(pb, t)
			var r := lerpf(field.ra[i], field.rb[i], clampf(t, 0.0, 1.0))
			# Slow irregular widening; only outward, so collision stays valid.
			r *= 1.0 + 0.11 * absf(coarse.get_noise_3dv(c))
			var edge := minf(float(s), float(steps - s)) / float(steps)
			var ring := _make_ring(c, r, right, up, dir, noise, fine, edge)
			if s > 0:
				_stitch(st, prev, ring)
			else:
				var na := field.seg_a[i]
				if na >= 0:
					_add_end(ends, na, ring, -dir)
			if s == steps:
				var nb := field.seg_b[i]
				if nb >= 0:
					_add_end(ends, nb, ring, dir)
			prev = ring

	for node in ends.keys():
		var list: Array = ends[node]
		if list.size() == 1:
			_cap(st, list[0], field.node_pos[node])
		else:
			for i in range(list.size()):
				for j in range(i + 1, list.size()):
					_bridge(st, list[i], list[j])

	var mi := MeshInstance3D.new()
	mi.name = "Tubes"
	mi.mesh = st.commit()
	mi.material_override = rock
	root.add_child(mi)
	return root


static func _add_end(ends: Dictionary, node: int, ring: Dictionary,
		outward: Vector3) -> void:
	if not ends.has(node):
		ends[node] = []
	ends[node].append({"ring": ring, "outward": outward})


static func _make_ring(c: Vector3, r: float, right: Vector3, up: Vector3,
		dir: Vector3, noise: FastNoiseLite, fine: FastNoiseLite,
		edge: float) -> Dictionary:
	var pts := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	for k in COLS:
		var ang := TAU * float(k) / float(COLS)
		# Wider than tall, with outward-only bumps so the visual shell always
		# stays outside the circular collision field and never clips the hull.
		var n := noise.get_noise_3dv(c + (right * cos(ang) + up * sin(ang)) * r)
		var n2 := fine.get_noise_3dv(c + (right * cos(ang) + up * sin(ang)) * r * 1.4)
		var bump := 1.0 + 0.20 * absf(n) + 0.08 * absf(n2) + 0.04 * n
		# Lobed cross-section that twists along the passage, so rings do not
		# stack up like pipe hoops.
		var horn := 1.28 + 0.04 * n
		var vert := 1.0 + 0.05 * absf(n2)
		var wobble := (right * sin(n * 6.0) + up * cos(n2 * 6.0)) * r * 0.05 * edge
		var p := c + wobble + right * cos(ang) * horn * r * bump + up * sin(ang) * vert * r * bump
		# Non-planar rings: each vertex slides along the axis a little.
		p += dir * (n2 * r * 0.26 * edge)
		pts.append(p)
		nrm.append((c - p).normalized())
		var shade := 0.66 + 0.40 * clampf(n * 0.5 + 0.5, 0.0, 1.0)
		var low := clampf(-(p.y - c.y) / maxf(r, 0.1), 0.0, 1.0)
		var base := Color(0.34, 0.40, 0.41).darkened(0.35 * low)
		col.append(Color(base.r * shade, base.g * shade, base.b * shade))
	return {"p": pts, "n": nrm, "c": col, "center": c}


static func _stitch(st: SurfaceTool, a: Dictionary, b: Dictionary) -> void:
	var pa: PackedVector3Array = a["p"]
	var pb: PackedVector3Array = b["p"]
	for k in COLS:
		var k2 := (k + 1) % COLS
		_tri(st, pa[k], pa[k2], pb[k2],
			a["c"][k], a["c"][k2], b["c"][k2],
			a["n"][k], a["n"][k2], b["n"][k2])
		_tri(st, pa[k], pb[k2], pb[k],
			a["c"][k], b["c"][k2], b["c"][k],
			a["n"][k], b["n"][k2], b["n"][k])


## Connect two tube rims at a junction, closing the wedge between them.
static func _bridge(st: SurfaceTool, ea: Dictionary, eb: Dictionary) -> void:
	var ra: Dictionary = ea["ring"]
	var rb: Dictionary = eb["ring"]
	var pa: PackedVector3Array = ra["p"]
	var pb: PackedVector3Array = rb["p"]
	for k in COLS:
		var k2 := (k + 1) % COLS
		_tri(st, pa[k], pa[k2], pb[k2],
			ra["c"][k], ra["c"][k2], rb["c"][k2],
			ra["n"][k], ra["n"][k2], rb["n"][k2])
		_tri(st, pa[k], pb[k2], pb[k],
			ra["c"][k], rb["c"][k2], rb["c"][k],
			ra["n"][k], rb["n"][k2], rb["n"][k])


## Close a dead end with a rock face.
static func _cap(st: SurfaceTool, end: Dictionary, center_pos: Vector3) -> void:
	var ring: Dictionary = end["ring"]
	var outward: Vector3 = end["outward"]
	var pa: PackedVector3Array = ring["p"]
	var n := -outward
	var c: Color = ring["c"][0]
	for k in COLS:
		var k2 := (k + 1) % COLS
		_tri(st, pa[k], pa[k2], center_pos,
			c, c, c.darkened(0.25), n, n, n)


static func _tri(st: SurfaceTool, p1: Vector3, p2: Vector3, p3: Vector3,
		c1: Color, c2: Color, c3: Color,
		n1: Vector3, n2: Vector3, n3: Vector3) -> void:
	# Flat facet normal, forced to face into the tunnel.
	var n := (p2 - p1).cross(p3 - p1)
	var inward := (n1 + n2 + n3).normalized()
	if n.length() < 0.000001:
		n = inward
	else:
		n = n.normalized()
		if n.dot(inward) < 0.0:
			n = -n
	st.set_smooth_group(-1)
	st.set_normal(n)
	st.set_color(c1)
	st.add_vertex(p1)
	st.set_normal(n)
	st.set_color(c2)
	st.add_vertex(p2)
	st.set_normal(n)
	st.set_color(c3)
	st.add_vertex(p3)
