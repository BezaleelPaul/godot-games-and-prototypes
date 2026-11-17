class_name Fx
extends RefCounted
## Procedural visual effects helpers.

static var _soft: Texture2D
static var _spark: Texture2D
static var _unshaded: CanvasItemMaterial
static var effect_scale := 1.0


static func unshaded() -> CanvasItemMaterial:
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


static func soft_texture() -> Texture2D:
	if _soft != null:
		return _soft
	_soft = _radial(64, 1.7)
	return _soft


static func spark_texture() -> Texture2D:
	if _spark != null:
		return _spark
	_spark = _radial(24, 0.9)
	return _spark


static func _radial(size_px: int, power: float) -> Texture2D:
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var c := (size_px - 1) * 0.5
	for y in size_px:
		for x in size_px:
			var d := Vector2(x - c, y - c).length() / c
			var a := pow(clampf(1.0 - d, 0.0, 1.0), power)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


static func burst(parent: Node, pos: Vector2, color: Color, count := 12, speed := 120.0, size := 1.0, lifetime := 0.6, z := 25) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = spark_texture()
	p.position = pos
	p.amount = maxi(1, int(count * effect_scale))
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = true
	p.local_coords = false
	p.direction = Vector2.RIGHT
	p.spread = 180.0
	p.gravity = Vector2(0, 20)
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.25 * size
	p.scale_amount_max = 0.9 * size
	p.color = color
	p.z_index = z
	parent.add_child(p)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = lifetime + 0.4
	p.add_child(timer)
	timer.timeout.connect(p.queue_free)
	timer.start()
	return p


static func trail(parent: Node, color: Color, z := 5) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = soft_texture()
	p.amount = 12
	p.lifetime = 0.9
	p.local_coords = false
	p.direction = Vector2.LEFT
	p.spread = 24.0
	p.gravity = Vector2(0, -6)
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 40.0
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.7
	p.color = color
	p.z_index = z
	parent.add_child(p)
	return p
