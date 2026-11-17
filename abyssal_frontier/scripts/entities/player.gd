class_name Player
extends CharacterBody2D
## The NEREID submersible: movement, torpedoes, sonar, lights and survival systems.

signal died()
signal damaged(amount: float)
signal fired()
signal sonar_fired()

const BASE_SPEED := 255.0
const ACCEL := 1050.0
const FRICTION := 520.0
const BOOST_MULT := 1.85
const BOOST_DRAIN := 17.0

var world = null
var alive := true
var hull := 100.0
var max_hull := 100.0
var o2 := 100.0
var max_o2 := 100.0
var battery := 100.0
var max_battery := 100.0
var lights_on := true
var boosting := false
var aim_dir := Vector2.RIGHT
var aim_world := Vector2.ZERO
var invuln := 0.0
var fire_cooldown := 0.0
var sonar_cooldown := 0.0
var damage_flash := 0.0
var speed_mult := 1.0
var light_mult := 1.0
var light_radius := 1.0
var depth := 0.0
var sonar_charge := 0.0
var _time := 0.0
var _alarm_timer := 0.0
var _thrust := 0.0
var _prop_angle := 0.0
var _glow: Sprite2D
var _bubbles: CPUParticles2D
var _bubble_tex: Texture2D
var _sprite: Sprite2D
var quality := 2


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	motion_mode = MOTION_MODE_FLOATING
	z_index = 10
	max_hull = GameState.max_hull()
	max_o2 = GameState.max_o2()
	max_battery = GameState.max_battery()
	hull = max_hull
	o2 = max_o2
	battery = max_battery
	speed_mult = GameState.speed_mult()
	light_mult = GameState.light_mult()

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	add_child(shape)

	_sprite = Sprite2D.new()
	_sprite.texture = load("res://assets/textures/sub.png")
	_sprite.hframes = 3
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(2.0, 2.0)
	_sprite.show_behind_parent = true
	_sprite.material = Fx.unshaded()
	add_child(_sprite)

	_bubble_tex = _radial_texture(16, 1.0)
	var glow_mat := CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow = Sprite2D.new()
	_glow.texture = load("res://assets/textures/glow.png")
	_glow.material = glow_mat
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_glow.position = Vector2(14, 0)
	_glow.scale = Vector2(5.2, 5.2) * light_mult
	_glow.modulate = Color(0.45, 0.95, 1.0, 0.24)
	_glow.show_behind_parent = true
	add_child(_glow)

	_bubbles = CPUParticles2D.new()
	_bubbles.texture = _bubble_tex
	_bubbles.amount = 18
	_bubbles.lifetime = 1.3
	_bubbles.local_coords = false
	_bubbles.position = Vector2(-28, 0)
	_bubbles.direction = Vector2(-1, 0)
	_bubbles.spread = 30.0
	_bubbles.gravity = Vector2(0, -14)
	_bubbles.initial_velocity_min = 18.0
	_bubbles.initial_velocity_max = 55.0
	_bubbles.scale_amount_min = 0.15
	_bubbles.scale_amount_max = 0.5
	_bubbles.color = Color(0.62, 0.95, 1.0, 0.20)
	_bubbles.emitting = false
	_bubbles.z_index = -1
	add_child(_bubbles)

	aim_world = global_position + Vector2.RIGHT * 100.0


func _physics_process(delta: float) -> void:
	_time += delta
	if not alive:
		_bubbles.emitting = false
		return
	invuln = maxf(0.0, invuln - delta)
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	sonar_cooldown = maxf(0.0, sonar_cooldown - delta)
	damage_flash = maxf(0.0, damage_flash - delta * 4.0)
	sonar_charge = maxf(0.0, sonar_charge - delta)

	_update_aim()
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_dir.length() > 1.0:
		input_dir = input_dir.normalized()

	boosting = Input.is_action_pressed("boost") and battery > 2.0 and input_dir.length() > 0.1 and alive
	if boosting:
		battery = maxf(0.0, battery - BOOST_DRAIN * delta)
		if _thrust < 0.1:
			AudioManager.play_sfx("boost", -12.0, 0.9, 0.04)
	var target_speed := BASE_SPEED * speed_mult * (BOOST_MULT if boosting else 1.0)
	var target_vel := input_dir * target_speed
	if input_dir.length() > 0.05:
		velocity = velocity.move_toward(target_vel, ACCEL * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	# Water resistance.
	velocity = velocity.limit_length(target_speed * 1.08)
	_move_with_walls(delta)

	# Rotate the hull toward the aim direction.
	if aim_dir.length() > 0.1:
		rotation = lerp_angle(rotation, aim_dir.angle(), clampf(delta * 9.0, 0.0, 1.0))

	var spd := velocity.length()
	_thrust = lerpf(_thrust, 1.0 if spd > 20.0 else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	_bubbles.emitting = quality > 0 and (spd > 55.0 or boosting)
	_bubbles.amount = 18 if boosting else 8
	_prop_angle += delta * (5.0 + spd * 0.07)
	if _sprite:
		_sprite.position = Vector2(0, sin(_time * 2.0) * 1.2)
		_sprite.frame = 1 if spd < 22.0 and not boosting else (int(_time * 10.0) % 3)
		_sprite.modulate = Color(1, 1, 1).lerp(Color(1.0, 0.42, 0.38), damage_flash)
		modulate.a = (0.55 + 0.45 * absf(sin(_time * 24.0))) if invuln > 0.0 else 1.0

	# Survival systems.
	var o2_drain := 0.90 + float(world.depth_factor if world else 0.0) * 0.20
	o2 = maxf(0.0, o2 - o2_drain * delta)
	var drain := 0.0
	if lights_on:
		drain += 0.55
	if battery > 0.0:
		battery = maxf(0.0, battery - drain * delta)
	if not boosting:
		battery = minf(max_battery, battery + 1.5 * delta)
	if battery <= 0.0 and lights_on:
		lights_on = false
		if world:
			world.notify("POWER DEPLETED — FLOODLIGHTS OFFLINE", UI.RED)
	if o2 <= 0.0:
		hull = maxf(0.0, hull - 5.2 * delta)
		damage_flash = maxf(damage_flash, 0.25)
		if hull <= 0.0:
			_die()
	if o2 < 20.0:
		_alarm_timer -= delta
		if _alarm_timer <= 0.0:
			_alarm_timer = 2.6
			AudioManager.play_sfx("alarm", -13.0, 1.0, 0.02)

	if _glow:
		_glow.visible = lights_on and battery > 0.0
		var flicker := 1.0
		if battery < 15.0:
			flicker = 0.55 + 0.45 * absf(sin(_time * 17.0))
		_glow.modulate.a = 0.24 * flicker

	# Gameplay inputs.
	if Input.is_action_just_pressed("fire"):
		_fire()
	if Input.is_action_just_pressed("sonar"):
		_use_sonar()
	if Input.is_action_just_pressed("toggle_light"):
		_toggle_lights()

	queue_redraw()


func _move_with_walls(delta: float) -> void:
	var step := velocity * delta
	if step.length() < 0.01:
		return
	var substeps := maxi(1, int(ceil(step.length() / 6.0)))
	var sub := step / float(substeps)
	for i in substeps:
		var nx := global_position + Vector2(sub.x, 0.0)
		if not _blocked(nx):
			global_position = nx
		else:
			velocity.x = 0.0
		var ny := global_position + Vector2(0.0, sub.y)
		if not _blocked(ny):
			global_position = ny
		else:
			velocity.y = 0.0


func _blocked(pos: Vector2) -> bool:
	if world == null or world.gen == null:
		return false
	var r := 14.0
	for off in [
		Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r),
		Vector2(r * 0.7, r * 0.7), Vector2(-r * 0.7, r * 0.7),
		Vector2(r * 0.7, -r * 0.7), Vector2(-r * 0.7, -r * 0.7)
	]:
		if world.gen.is_wall_at(pos + off):
			return true
	return false


func _update_aim() -> void:
	var stick := Vector2(
		Input.get_axis("aim_left", "aim_right"),
		Input.get_axis("aim_up", "aim_down")
	)
	if stick.length() > 0.35:
		aim_dir = stick.normalized()
	else:
		var mouse := get_global_mouse_position()
		if mouse.distance_to(global_position) > 8.0:
			aim_dir = (mouse - global_position).normalized()
		else:
			aim_dir = Vector2.RIGHT.rotated(rotation)
	aim_world = global_position + aim_dir * 260.0


func _fire() -> void:
	if fire_cooldown > 0.0 or battery < 4.0 or not alive:
		return
	if world == null:
		return
	fire_cooldown = 0.44
	battery = maxf(0.0, battery - 4.0)
	GameState.run["stats"]["shots"] = int(GameState.run.get("stats", {}).get("shots", 0)) + 1
	var muzzle := global_position + aim_dir * 30.0
	world.spawn_torpedo(muzzle, aim_dir)
	world.spawn_muzzle(muzzle, aim_dir)
	world.add_trauma(0.10)
	AudioManager.play_sfx("fire", -7.0, 1.0, 0.07)
	fired.emit()
	queue_redraw()


func _use_sonar() -> void:
	if sonar_cooldown > 0.0 or battery < 20.0 or not alive:
		if sonar_cooldown <= 0.0 and battery < 20.0 and world:
			world.notify("INSUFFICIENT POWER FOR SONAR", UI.AMBER)
		return
	sonar_cooldown = 8.0
	battery = maxf(0.0, battery - 20.0)
	sonar_charge = 1.0
	if world:
		world.sonar_pulse(global_position)
	AudioManager.play_sfx("sonar", -4.0, 0.9, 0.01)
	sonar_fired.emit()


func _toggle_lights() -> void:
	if not lights_on and battery < 1.0:
		if world:
			world.notify("NO POWER FOR FLOODLIGHTS", UI.AMBER)
		AudioManager.play_sfx("deny", -10.0)
		return
	lights_on = not lights_on
	AudioManager.play_sfx("interact", -14.0, 1.2, 0.03)
	if world:
		world.notify("FLOODLIGHTS " + ("ONLINE" if lights_on else "OFFLINE"), UI.CYAN if lights_on else UI.MUTED, 1.4)


func take_damage(amount: float, source_pos := Vector2.ZERO) -> void:
	if not alive or invuln > 0.0 or amount <= 0.0:
		return
	hull = maxf(0.0, hull - amount)
	invuln = 0.85
	damage_flash = 1.0
	AudioManager.play_sfx("damage", -3.0, 1.0, 0.06)
	if world:
		world.add_trauma(0.45)
		world.spawn_impact(global_position, Color(1.0, 0.45, 0.35))
		world.on_player_hurt(amount)
		if source_pos != Vector2.ZERO:
			velocity += (global_position - source_pos).normalized() * 150.0
	damaged.emit(amount)
	if hull <= 0.0:
		_die()


func heal(amount: float) -> void:
	if not alive:
		return
	hull = minf(max_hull, hull + amount)


func add_o2(amount: float) -> void:
	o2 = minf(max_o2, o2 + amount)


func add_battery(amount: float) -> void:
	battery = minf(max_battery, battery + amount)


func refill() -> void:
	hull = max_hull
	o2 = max_o2
	battery = max_battery
	lights_on = true


func _die() -> void:
	if not alive:
		return
	alive = false
	_bubbles.emitting = false
	if _glow:
		_glow.visible = false
	AudioManager.play_sfx("death", 0.0)
	if world:
		world.on_player_death(global_position)
	visible = false
	died.emit()


func _radial_texture(size_px: int, power: float) -> Texture2D:
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var c := (size_px - 1) * 0.5
	for y in size_px:
		for x in size_px:
			var d := Vector2(x - c, y - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, power) * 0.85
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _draw() -> void:
	if not alive:
		return
	var bob := Vector2(0, sin(_time * 2.0) * 1.2)
	# Aim/light cone.
	if lights_on and battery > 0.0:
		var cone_len := 230.0 * light_mult
		var spread := 74.0 * light_mult
		var cone := PackedVector2Array([
			bob + Vector2(22, 0),
			bob + Vector2(cone_len, -spread),
			bob + Vector2(cone_len * 1.2, 0),
			bob + Vector2(cone_len, spread),
		])
		draw_colored_polygon(cone, Color(0.5, 0.95, 1.0, 0.075))
		var inner := PackedVector2Array([
			bob + Vector2(24, 0),
			bob + Vector2(cone_len * 0.7, -spread * 0.5),
			bob + Vector2(cone_len * 0.9, 0),
			bob + Vector2(cone_len * 0.7, spread * 0.5),
		])
		draw_colored_polygon(inner, Color(0.65, 1.0, 1.0, 0.055))
		draw_circle(bob + Vector2(30, 0), 10.0, Color(0.7, 1.0, 1.0, 0.10))
	# Boost exhaust.
	if boosting:
		var thrust_len := 22.0 + sin(_time * 24.0) * 5.0
		var f := PackedVector2Array([
			bob + Vector2(-22, -5), bob + Vector2(-22 - thrust_len, 0), bob + Vector2(-22, 5),
		])
		draw_colored_polygon(f, Color(0.45, 1.0, 1.0, 0.45))
		draw_circle(bob + Vector2(-26, 0), 8.0, Color(0.5, 1.0, 1.0, 0.14))
	# Boost aura.
	if boosting:
		draw_arc(bob, 27.0 + sin(_time * 20.0) * 2.0, 0, TAU, 20, Color(0.5, 1.0, 1.0, 0.20), 2.0, true)
	# Invulnerability shimmer.
	if invuln > 0.0:
		draw_arc(bob, 24.0, 0, TAU, 20, Color(1.0, 1.0, 1.0, 0.22), 1.0, true)
