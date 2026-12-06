class_name Player
extends CharacterBody2D
## The NEREID submersible: movement, torpedoes, sonar, lights and survival systems.

signal died()
signal damaged(amount: float)
signal fired()
signal sonar_fired()

const BASE_SPEED := 255.0
const HULL_HALF := 38.0
const HULL_RADIUS := 21.0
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
var fire_cooldown_max := 0.44
var sonar_cooldown := 0.0
var damage_flash := 0.0
var speed_mult := 1.0
var weapon_index := 0
var light_mult := 1.0
var _lamp: ShipLamp
var _directional: DoomSprite
var _sub_tint := Color(0.86, 0.88, 0.91)
# 0 = drifting silent, 1 = loud enough to wake the trench.
var noise := 0.0
var light_radius := 1.0
var current := Vector2.ZERO
var depth := 0.0
var sonar_charge := 0.0
var shield_active := false
var shield_timer := 0.0
var _time := 0.0
var _alarm_timer := 0.0
var _crush_cd := 0.0
var _impact_cd := 0.0
var _creak_cd := 14.0
var _engine: AudioStreamPlayer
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
	fire_cooldown_max = GameState.fire_cooldown()
	if GameState.boon_level("aegis") > 0:
		shield_active = true
		shield_timer = GameState.shield_interval()

	var shape := CollisionShape2D.new()
	# The hull is long, not round. A capsule keeps the bow and stern out of the
	# rock instead of letting the sprite slide through the wall.
	var capsule := CapsuleShape2D.new()
	capsule.radius = 24.0
	capsule.height = 136.0
	shape.shape = capsule
	shape.rotation = deg_to_rad(90.0)
	add_child(shape)

	# 8 headings x 8 prop frames, pre-rendered in Blender.
	_directional = DoomSprite.new()
	_sprite = _directional
	_sprite.texture = load("res://assets/textures/sub_doom.png")
	_directional.setup(8, 8)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(1.0, 1.0)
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

	# Real lamp. The drawn cone in _draw() stays as a faint volumetric haze.
	# The hull is unshaded so the player can always find their ship, but it
	# still dims with depth instead of glowing white in the void.
	if world:
		var d := clampf(float(world.depth_factor), 0.0, 1.0)
		_sub_tint = Color(0.86, 0.88, 0.91) * lerpf(1.0, 0.84, d)
	# A real engine bed: a seamless loop whose volume and pitch follow speed.
	var engine_stream := load("res://assets/audio/engine_loop.wav") as AudioStreamWAV
	if engine_stream:
		engine_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		engine_stream.loop_begin = 0
		engine_stream.loop_end = engine_stream.data.size() / 2
		_engine = AudioStreamPlayer.new()
		_engine.name = "EngineLoop"
		_engine.stream = engine_stream
		_engine.volume_db = -58.0
		_engine.pitch_scale = 0.85
		add_child(_engine)
		_engine.play()

	_lamp = ShipLamp.new()
	_lamp.name = "ShipLamp"
	add_child(_lamp)
	_lamp.set_reach(light_mult)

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


## Re-apply the light sprite scale after the world sets the biome light multiplier.
func refresh_light() -> void:
	if _glow:
		_glow.scale = Vector2(5.2, 5.2) * light_mult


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
		battery = maxf(0.0, battery - BOOST_DRAIN * GameState.boost_drain_mult() * delta)
		if _thrust < 0.1:
			AudioManager.play_sfx("boost", -12.0, 0.9, 0.04)
	var target_speed := BASE_SPEED * speed_mult * (GameState.boost_mult() if boosting else 1.0)
	var target_vel := input_dir * target_speed
	if input_dir.length() > 0.05:
		velocity = velocity.move_toward(target_vel, ACCEL * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	# Biome current pushes the hull.
	if current.length() > 0.01:
		velocity += current * delta
	# Water resistance.
	velocity = velocity.limit_length(target_speed * 1.08)
	_move_with_walls(delta)

	# Rotate the hull toward the aim direction — but never into rock. A hull
	# that turns inside a wall has no valid move left and locks in place.
	if aim_dir.length() > 0.1:
		var want := lerp_angle(rotation, aim_dir.angle(), clampf(delta * 9.0, 0.0, 1.0))
		if not _blocked(global_position, want):
			rotation = want

	var spd := velocity.length()
	_thrust = lerpf(_thrust, 1.0 if spd > 20.0 else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	_bubbles.emitting = quality > 0 and (spd > 55.0 or boosting)
	_bubbles.amount = 18 if boosting else 8
	_prop_angle += delta * (5.0 + spd * 0.07)
	if _sprite:
		_sprite.position = Vector2(0, sin(_time * 2.0) * 1.2)
		# Cancel the hull's aim rotation and pick the matching heading row.
		_sprite.rotation = -rotation
		_directional.face(aim_dir if aim_dir.length() > 0.1 else velocity)
		_directional.tick(delta, 14.0 if (spd > 22.0 or boosting) else 7.0)
		_sprite.modulate = _sub_tint.lerp(Color(1.0, 0.42, 0.38), damage_flash)
		modulate.a = (0.55 + 0.45 * absf(sin(_time * 24.0))) if invuln > 0.0 else 1.0

	# Survival systems.
	var o2_drain := (0.90 + float(world.depth_factor if world else 0.0) * 0.20) * GameState.o2_drain_mult()
	o2 = maxf(0.0, o2 - o2_drain * delta)
	var drain := 0.0
	if lights_on:
		drain += 0.55
	if battery > 0.0:
		battery = maxf(0.0, battery - drain * delta)
	if not boosting:
		battery = minf(max_battery, battery + GameState.battery_regen() * delta)
	if battery <= 0.0 and lights_on:
		lights_on = false
		if world:
			world.notify("POWER DEPLETED — FLOODLIGHTS OFFLINE", UI.RED)
	_impact_cd = maxf(0.0, _impact_cd - delta)
	if _engine:
		var rev := clampf(spd / 200.0, 0.0, 1.0)
		_engine.volume_db = lerpf(_engine.volume_db, -58.0 + rev * 40.0, clampf(delta * 4.0, 0.0, 1.0))
		_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.82 + rev * 0.55, clampf(delta * 3.0, 0.0, 1.0))

	# Pressed steel groans; deeper water groans more often.
	if world != null:
		_creak_cd -= delta
		if _creak_cd <= 0.0:
			var deep := clampf((world.current_depth - 1200.0) / 5000.0, 0.0, 1.0)
			_creak_cd = randf_range(18.0, 34.0) * (1.0 - deep * 0.55)
			if randf() < 0.30 + deep * 0.60:
				AudioManager.play_sfx("creak", -16.0 + deep * 6.0, randf_range(0.78, 1.08), 0.03)

	# Sound is how predators find you: thrusters and pings carry.
	noise = maxf(0.0, noise - delta * 0.55)
	if boosting:
		noise = minf(1.0, noise + delta * 2.2)
		# Boosting draws hard from the same reactor the weapons use.
		battery = maxf(0.0, battery - 6.0 * delta)
	elif spd > 60.0:
		noise = minf(1.0, noise + delta * 0.75)
	# Pressure: past the hull's rating, the sea starts taking the ship apart.
	_crush_cd = maxf(0.0, _crush_cd - delta)
	if world != null:
		var over: float = world.current_depth - GameState.crush_depth()
		if over > 0.0:
			var crush := 0.8 + over / 900.0
			hull = maxf(0.0, hull - crush * delta)
			if _crush_cd <= 0.0:
				_crush_cd = 7.0
				world.notify("HULL STRESS // RATED DEPTH EXCEEDED", UI.RED)
				AudioManager.play_sfx("alarm", -10.0, 0.9, 0.02)
	if _lamp:
		var want := 0.0
		if lights_on and battery > 0.0:
			# Dims toward half power as the cell drains, never below that.
			want = clampf(0.55 + 0.45 * (battery / maxf(1.0, max_battery)), 0.0, 1.0)
		_lamp.set_power(want)
		if world != null:
			_lamp.set_depth_factor(float(world.depth_factor))
	# Resonance aegis recharges one absorbing layer at a time.
	if GameState.boon_level("aegis") > 0:
		if not shield_active:
			shield_timer = maxf(0.0, shield_timer - delta)
			if shield_timer <= 0.0:
				shield_active = true
				if world:
					world.spawn_ring(global_position, Color(0.7, 0.6, 1.0), 22.0, 70.0, 0.45, 2.0)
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
	if Input.is_action_just_pressed("weapon_cycle"):
		cycle_weapon()
	if Input.is_action_just_pressed("sonar"):
		_use_sonar()
	if Input.is_action_just_pressed("toggle_light"):
		_toggle_lights()

	queue_redraw()


func _move_with_walls(delta: float) -> void:
	# Recover from any overlap before trying to move, so a bad spawn or an
	# older rotation cannot leave the sub permanently wedged.
	if world != null and world.gen != null and _blocked(global_position):
		var fix := resolve_overlap(world.gen, global_position, rotation)
		global_position = fix[0]
		rotation = fix[1]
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
			_hull_impact(velocity.length())
			velocity.x = 0.0
		var ny := global_position + Vector2(0.0, sub.y)
		if not _blocked(ny):
			global_position = ny
		else:
			_hull_impact(velocity.length())
			velocity.y = 0.0


## Contact with rock. Loudness follows speed, and the hull shakes.
func _hull_impact(speed: float) -> void:
	if _impact_cd > 0.0 or speed < 32.0:
		return
	_impact_cd = 0.30
	var loud := clampf((speed - 32.0) / 200.0, 0.0, 1.0)
	AudioManager.play_sfx("hull_hit", lerpf(-21.0, -4.0, loud), randf_range(0.84, 1.06), 0.03)
	if loud > 0.22 and randf() < 0.55:
		AudioManager.play_sfx("hull_scrape", lerpf(-24.0, -11.0, loud), randf_range(0.9, 1.12), 0.04)
	if world != null:
		world.add_trauma(lerpf(0.04, 0.30, loud))


func _blocked(pos: Vector2, rot := -999.0) -> bool:
	if world == null:
		return false
	var use := rotation if rot < -900.0 else rot
	return hull_blocked(world.gen, pos, use)


## Sample the hull as a capsule: three discs along its length. Movement is
## manual, so this is the only thing keeping the submersible out of the walls.
static func hull_blocked(gen, pos: Vector2, rot: float,
		half := HULL_HALF, radius := HULL_RADIUS) -> bool:
	if gen == null:
		return false
	var dir := Vector2.RIGHT.rotated(rot)
	var side := dir.orthogonal()
	for t: float in [-half, 0.0, half]:
		var c: Vector2 = pos + dir * t
		for off in [Vector2.ZERO, side * radius, -side * radius,
				dir * radius, -dir * radius]:
			if gen.is_wall_at(c + off):
				return true
	return false


## If the hull is already inside rock (a spawn overlap, or a rotation that was
## allowed before the guard existed), find the nearest clear position *and*
## heading. A short tunnel may have no clear spot at the current angle, so the
## search also tries the axis-aligned headings and turns the hull to fit.
static func resolve_overlap(gen, pos: Vector2, rot: float,
		half := HULL_HALF, radius := HULL_RADIUS) -> Array:
	if not hull_blocked(gen, pos, rot, half, radius):
		return [pos, rot]
	var headings: Array[float] = [rot, 0.0, PI * 0.5, -PI * 0.5]
	for dist: float in [0.0, 6.0, 10.0, 16.0, 24.0, 32.0, 44.0, 60.0, 80.0, 104.0]:
		for i in 12:
			var a := TAU * float(i) / 12.0
			var p: Vector2 = pos + Vector2(cos(a), sin(a)) * dist
			for r: float in headings:
				if not hull_blocked(gen, p, r, half, radius):
					return [p, r]
	return [pos, rot]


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


## Armaments cycled with TAB / LB. All scale off the torpedo damage line,
## so evolution stacks apply to every weapon.
const WEAPONS := [
	{"id": "torpedo", "name": "TORPEDO", "cost": 12.0, "cooldown": 0.44},
	{"id": "scatter", "name": "SCATTER BURST", "cost": 9.0, "cooldown": 0.78},
	{"id": "lance", "name": "ARC LANCE", "cost": 20.0, "cooldown": 2.2},
	{"id": "mine", "name": "DEEP CHARGE", "cost": 14.0, "cooldown": 1.25},
]

func weapon_def() -> Dictionary:
	return WEAPONS[weapon_index]


func weapon_id() -> String:
	return String(WEAPONS[weapon_index]["id"])


func weapon_name() -> String:
	return String(WEAPONS[weapon_index]["name"])


func weapon_cost() -> float:
	return float(WEAPONS[weapon_index]["cost"])


func cycle_weapon() -> void:
	weapon_index = (weapon_index + 1) % WEAPONS.size()
	fire_cooldown_max = float(weapon_def()["cooldown"]) * GameState.cooldown_scale()
	fire_cooldown = minf(fire_cooldown, fire_cooldown_max)
	AudioManager.play_sfx("click", -6.0, 1.15)
	if world:
		world.notify("ARMAMENT // " + weapon_name(), UI.CYAN, 1.5)
	queue_redraw()


func _fire() -> void:
	if fire_cooldown > 0.0 or not alive or world == null:
		return
	var w := weapon_def()
	var cost := float(w["cost"])
	if battery < cost:
		if world:
			world.notify("INSUFFICIENT POWER FOR " + weapon_name(), UI.AMBER, 1.4)
		return
	fire_cooldown_max = float(w["cooldown"]) * GameState.cooldown_scale()
	fire_cooldown = fire_cooldown_max
	battery = maxf(0.0, battery - cost)
	GameState.run["stats"]["shots"] = int(GameState.run.get("stats", {}).get("shots", 0)) + 1
	var muzzle := global_position + aim_dir * 30.0
	match w["id"]:
		"scatter":
			for i in 7:
				var dir := aim_dir.rotated(deg_to_rad(lerpf(-15.0, 15.0, float(i) / 6.0)))
				world.spawn_pellet(global_position + dir * 26.0, dir)
			world.spawn_muzzle(muzzle, aim_dir)
			world.add_trauma(0.16)
			AudioManager.play_sfx("fire", -9.0, 1.35, 0.07)
		"lance":
			world.fire_lance(global_position + aim_dir * 26.0, aim_dir)
			world.add_trauma(0.34)
			AudioManager.play_sfx("fire", -3.0, 0.62, 0.09)
			AudioManager.play_sfx("explosion", -14.0, 1.8, 0.05)
		"mine":
			world.spawn_mine(global_position - aim_dir * 26.0)
			AudioManager.play_sfx("interact", -6.0, 0.8, 0.06)
		_:
			var count := GameState.multishot_count()
			var spread := deg_to_rad(8.0)
			var first_muzzle := Vector2.ZERO
			for i in count:
				var offset := 0.0
				if count > 1:
					offset = (float(i) - float(count - 1) * 0.5) * spread
				var dir := aim_dir.rotated(offset)
				var mz := global_position + dir * 30.0
				if i == 0:
					first_muzzle = mz
				world.spawn_torpedo(mz, dir)
			world.spawn_muzzle(first_muzzle, aim_dir)
			world.add_trauma(0.10)
			AudioManager.play_sfx("fire", -7.0, 1.0, 0.07)
	fired.emit()
	queue_redraw()


func _use_sonar() -> void:
	var cost := GameState.sonar_cost()
	if sonar_cooldown > 0.0 or battery < cost or not alive:
		if sonar_cooldown <= 0.0 and battery < cost and world:
			world.notify("INSUFFICIENT POWER FOR SONAR", UI.AMBER)
		return
	sonar_cooldown = 8.0
	battery = maxf(0.0, battery - cost)
	sonar_charge = 1.0
	if world:
		world.sonar_pulse(global_position)
	AudioManager.play_sfx("sonar", -4.0, 0.9, 0.01)
	AudioManager.play_sfx("sonar_echo", -17.0, 0.95, 0.02)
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
	if shield_active:
		shield_active = false
		shield_timer = GameState.shield_interval()
		invuln = 0.85
		AudioManager.play_sfx("upgrade", -8.0, 1.2)
		if world:
			world.spawn_ring(global_position, Color(0.72, 0.62, 1.0), 18.0, 110.0, 0.5, 3.0)
			world.spawn_impact(global_position, Color(0.72, 0.62, 1.0), 8)
			world.notify("RESONANCE AEGIS ABSORBED THE IMPACT", UI.VIOLET, 1.6)
		return
	var actual := amount * (1.0 - GameState.damage_reduction())
	hull = maxf(0.0, hull - actual)
	invuln = 0.85
	damage_flash = 1.0
	AudioManager.play_sfx("damage", -3.0, 1.0, 0.06)
	if world:
		world.add_trauma(0.45)
		world.spawn_impact(global_position, Color(1.0, 0.45, 0.35))
		world.on_player_hurt(actual)
		if source_pos != Vector2.ZERO:
			velocity += (global_position - source_pos).normalized() * 150.0
	damaged.emit(actual)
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
		draw_colored_polygon(cone, Color(0.5, 0.95, 1.0, 0.026))
		var inner := PackedVector2Array([
			bob + Vector2(24, 0),
			bob + Vector2(cone_len * 0.7, -spread * 0.5),
			bob + Vector2(cone_len * 0.9, 0),
			bob + Vector2(cone_len * 0.7, spread * 0.5),
		])
		draw_colored_polygon(inner, Color(0.65, 1.0, 1.0, 0.02))
		draw_circle(bob + Vector2(30, 0), 10.0, Color(0.7, 1.0, 1.0, 0.05))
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
	# Resonance aegis.
	if shield_active:
		var pulse := 0.45 + 0.25 * sin(_time * 4.0)
		draw_arc(bob, 30.0, 0, TAU, 28, Color(0.72, 0.62, 1.0, pulse), 2.0, true)
		draw_arc(bob, 34.0, 0, TAU, 28, Color(0.72, 0.62, 1.0, pulse * 0.35), 4.0, true)
