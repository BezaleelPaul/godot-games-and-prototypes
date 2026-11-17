class_name Enemy
extends CharacterBody2D
## Abyssal fauna. Three species with distinct behaviour and silhouettes.

var kind := "angler"
var world = null
var player: Player = null

var health := 40.0
var max_health := 40.0
var speed := 135.0
var contact_damage := 12.0
var aggro_radius := 520.0
var body_radius := 20.0

var _time := 0.0
var _facing := Vector2.RIGHT
var _state := "wander"
var _state_timer := 0.0
var _attack_cd := 0.0
var _flash := 0.0
var _home := Vector2.ZERO
var _wander_dir := Vector2.RIGHT
var _wander_timer := 0.0
var _pulse := 0.0
var _pulse_timer := 2.4
var _drift_angle := 0.0
var _aggro := false
var _growl_cd := 0.0
var _dead := false
var _spawn_anim := 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	motion_mode = MOTION_MODE_FLOATING
	z_index = 6
	_home = position
	_time = randf() * 10.0
	_wander_timer = randf_range(0.5, 2.0)
	_drift_angle = randf() * TAU
	_spawn_anim = 1.0

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	shape.shape = circle
	add_child(shape)

	var scale_up := 1.0 + float(world.sector_index if world else 0) * 0.20
	var dmg_up := 1.0 + float(world.sector_index if world else 0) * 0.16
	match kind:
		"jelly":
			max_health = 30.0 * scale_up
			speed = 38.0
			contact_damage = 6.0 * dmg_up
			aggro_radius = 160.0
			body_radius = 22.0
		"eel":
			max_health = 60.0 * scale_up
			speed = 105.0
			contact_damage = 15.0 * dmg_up
			aggro_radius = 500.0
			body_radius = 18.0
		_:
			max_health = 42.0 * scale_up
			speed = 140.0
			contact_damage = 11.0 * dmg_up
			aggro_radius = 560.0
			body_radius = 20.0
	health = max_health
	rotation = _facing.angle()
	scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	if not is_inside_tree():
		return
	_time += delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	_spawn_anim = maxf(0.0, _spawn_anim - delta * 2.0)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_growl_cd = maxf(0.0, _growl_cd - delta)
	if player == null and world:
		player = world.player
	if _dead:
		return
	if player == null or not player.alive:
		_wander(delta, 0.4)
		move_and_slide()
		queue_redraw()
		return

	var d := global_position.distance_to(player.global_position)
	var light_factor := 1.28 if player.lights_on else 0.82
	var aggro := aggro_radius * light_factor
	match kind:
		"jelly":
			_jelly(delta, d)
		"eel":
			_eel(delta, d, aggro)
		_:
			_angler(delta, d, aggro)

	# Soft separation so predators do not stack into one blob.
	if world:
		var push := Vector2.ZERO
		for other in world.enemies:
			if other == self or not is_instance_valid(other):
				continue
			var od := global_position.distance_to(other.global_position)
			if od > 0.1 and od < 52.0:
				push += (global_position - other.global_position).normalized() * (52.0 - od) * 2.4
		velocity += push * delta
	move_and_slide()
	if get_slide_collision_count() > 0 and kind != "jelly":
		velocity = velocity.rotated(randf_range(-0.6, 0.6))
	if velocity.length() > 4.0:
		_facing = velocity.normalized()
	if kind != "jelly":
		rotation = lerp_angle(rotation, _facing.angle(), clampf(delta * 5.0, 0.0, 1.0))

	# Contact damage.
	if d < body_radius + 19.0 and _attack_cd <= 0.0:
		_attack_cd = 0.85
		player.take_damage(contact_damage, global_position)
		if world:
			world.spawn_impact(player.global_position, Color(1.0, 0.45, 0.3), 6)
	queue_redraw()


func _angler(delta: float, d: float, aggro: float) -> void:
	if d < aggro:
		if not _aggro:
			_aggro = true
			if _growl_cd <= 0.0:
				_growl_cd = 5.0
				AudioManager.play_sfx("roar", -22.0, 1.6, 0.05)
		var to := (player.global_position - global_position).normalized()
		var wobble := to.orthogonal() * sin(_time * 4.0) * 0.32
		velocity = (to + wobble).normalized() * speed
	else:
		_aggro = false
		_wander(delta, 0.55)


func _jelly(delta: float, d: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(2.5, 5.0)
		_drift_angle += randf_range(-1.6, 1.6)
	velocity = Vector2(cos(_drift_angle), sin(_drift_angle) + 0.25).normalized() * speed
	_pulse = maxf(0.0, _pulse - delta * 2.2)
	_pulse_timer -= delta
	if _pulse_timer <= 0.0:
		_pulse_timer = 3.1
		_pulse = 1.0
		if d < 155.0:
			player.take_damage(contact_damage * 1.6, global_position)
		if world:
			world.spawn_ring(global_position, Color(0.55, 0.75, 1.0), 16.0, 150.0, 0.55, 2.0)
			AudioManager.play_sfx("hit", -18.0, 1.8, 0.05)
	_aggro = d < aggro_radius


func _eel(delta: float, d: float, aggro: float) -> void:
	_state_timer -= delta
	match _state:
		"windup":
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			_facing = (player.global_position - global_position).normalized()
			if _state_timer <= 0.0:
				_state = "lunge"
				_state_timer = 0.34
				velocity = _facing * 560.0
				AudioManager.play_sfx("boost", -14.0, 1.3, 0.04)
		"lunge":
			velocity = velocity.move_toward(_facing * 560.0, 1600.0 * delta)
			if _state_timer <= 0.0:
				_state = "recover"
				_state_timer = 1.0
		"recover":
			velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
			if _state_timer <= 0.0:
				_state = "patrol"
				_state_timer = 1.2
				_attack_cd = 1.6
		_:
			if d < aggro and _attack_cd <= 0.0:
				_state = "windup"
				_state_timer = 0.48
				_aggro = true
				AudioManager.play_sfx("alarm", -20.0, 1.5, 0.04)
			else:
				_aggro = false
				_wander(delta, 0.7)


func _wander(delta: float, speed_mult: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(1.4, 3.4)
		_wander_dir = Vector2.RIGHT.rotated(randf() * TAU)
	if global_position.distance_to(_home) > 250.0:
		_wander_dir = (_home - global_position).normalized()
	velocity = velocity.move_toward(_wander_dir * speed * speed_mult, 220.0 * delta)


func take_damage(amount: float, source := Vector2.ZERO) -> void:
	if _dead:
		return
	health -= amount
	_flash = 1.0
	if GameState.settings.get("damage_numbers", true) and world:
		world.float_text(global_position + Vector2(randf_range(-8, 8), -24), str(int(amount)), Color(1.0, 0.9, 0.55), 16)
	if source != Vector2.ZERO:
		velocity += (global_position - source).normalized() * 120.0
	if world:
		world.spawn_impact(global_position, Color(1.0, 0.8, 0.6), 4)
	queue_redraw()
	if health <= 0.0:
		_die()


func _die() -> void:
	if _dead:
		return
	_dead = true
	AudioManager.play_sfx("explosion", -7.0, 1.15, 0.08)
	GameState.add_kill()
	if world:
		world.spawn_explosion(global_position, 0.85, _blood_color())
		var rolls := []
		match kind:
			"angler":
				rolls = ["bio", "bio", "ferrite", "o2"]
			"jelly":
				rolls = ["bio", "bio", "bio", "battery"]
			"eel":
				rolls = ["crystal", "crystal", "bio", "ferrite"]
		var drops := 1 + (1 if randf() < 0.55 else 0)
		for i in drops:
			var r: String = rolls[randi() % rolls.size()]
			if r == "o2" or r == "battery":
				if randf() < 0.35:
					world.spawn_pickup(r, 1, global_position + Vector2(randf_range(-20, 20), randf_range(-20, 20)))
			else:
				world.spawn_pickup(r, 1, global_position + Vector2(randf_range(-22, 22), randf_range(-22, 22)))
		world.enemy_died(self)
	queue_free()


func _blood_color() -> Color:
	match kind:
		"jelly": return Color(0.5, 0.7, 1.0)
		"eel": return Color(0.8, 0.95, 0.7)
		_: return Color(1.0, 0.55, 0.4)


func _draw() -> void:
	match kind:
		"jelly":
			_draw_jelly()
		"eel":
			_draw_eel()
		_:
			_draw_angler()
	if world and world.sonar_time > 0.0:
		draw_arc(Vector2.ZERO, body_radius + 14.0, 0, TAU, 32, Color(0.6, 1.0, 0.95, 0.55), 2.0, true)
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, body_radius + 5.0, Color(1, 1, 1, 0.12 * _flash))
	if health < max_health:
		var w := 44.0
		draw_rect(Rect2(-w * 0.5, -body_radius - 26.0, w, 4), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(-w * 0.5, -body_radius - 26.0, w * clampf(health / max_health, 0.0, 1.0), 4), Color(1.0, 0.55, 0.45, 0.9))
	if _aggro and kind != "jelly":
		draw_circle(Vector2(0, -body_radius - 38.0), 3.0, Color(1.0, 0.35, 0.3, 0.8))


func _draw_angler() -> void:
	var flash := _flash
	var body := Color(0.10, 0.16, 0.18).lerp(Color(1.0, 0.85, 0.7), flash)
	var edge := Color(0.03, 0.07, 0.08)
	# Tail.
	var wag := sin(_time * 6.0) * 6.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(-22, 0), Vector2(-42, -13 + wag), Vector2(-38, 0), Vector2(-42, 13 + wag)
	]), body.darkened(0.15))
	# Body.
	draw_colored_polygon(PackedVector2Array([
		Vector2(26, 0), Vector2(14, -16), Vector2(-8, -20), Vector2(-26, -12), Vector2(-26, 12),
		Vector2(-8, 20), Vector2(14, 16)
	]), body)
	draw_polyline(PackedVector2Array([
		Vector2(26, 0), Vector2(14, -16), Vector2(-8, -20), Vector2(-26, -12), Vector2(-26, 12),
		Vector2(-8, 20), Vector2(14, 16), Vector2(26, 0)
	]), edge, 2.0, true)
	# Jaw / teeth.
	draw_line(Vector2(26, 0), Vector2(9, -11), edge, 2.0)
	draw_line(Vector2(26, 0), Vector2(9, 11), edge, 2.0)
	for i in 4:
		var tx := 23.0 - i * 4.0
		draw_line(Vector2(tx, -3.0 - i * 2.2), Vector2(tx - 2, 0.0), Color(0.9, 0.9, 0.82, 0.85), 1.2)
		draw_line(Vector2(tx, 3.0 + i * 2.2), Vector2(tx - 2, 0.0), Color(0.9, 0.9, 0.82, 0.85), 1.2)
	# Eye.
	draw_circle(Vector2(12, -6), 4.0, Color(0.9, 0.85, 0.55))
	draw_circle(Vector2(13, -6), 1.8, Color(0.05, 0.03, 0.02))
	# Lure.
	var lure_bob := sin(_time * 2.4) * 6.0
	var stalk := PackedVector2Array([
		Vector2(8, -16), Vector2(6, -30), Vector2(18, -38 + lure_bob * 0.2), Vector2(30, -32 + lure_bob)
	])
	draw_polyline(stalk, body.darkened(0.25), 2.0)
	var lure := Vector2(30, -32 + lure_bob)
	draw_circle(lure, 22.0, Color(0.9, 0.95, 0.6, 0.05))
	draw_circle(lure, 10.0, Color(0.9, 0.95, 0.55, 0.13))
	draw_circle(lure, 4.0, Color(1.0, 1.0, 0.7, 0.9))
	draw_circle(lure, 1.8, Color(1, 1, 1, 0.9))
	# Dorsal spines.
	for i in 4:
		var x := -4.0 + i * 6.0
		draw_line(Vector2(x, -19), Vector2(x + 2, -25), Color(0.3, 0.4, 0.38, 0.6), 1.5)


func _draw_jelly() -> void:
	var flash := _flash
	var col := Color(0.32, 0.38, 0.85, 0.55).lerp(Color(1, 0.8, 0.9, 0.8), flash)
	var glow := Color(0.45, 0.65, 1.0, 0.10 + _pulse * 0.12)
	draw_circle(Vector2.ZERO, 44.0 + _pulse * 14.0, glow)
	# Dome.
	var dome := PackedVector2Array()
	for i in 17:
		var ang := PI + PI * i / 16.0
		var r := 25.0 + sin(_time * 2.0) * 2.0
		dome.append(Vector2(cos(ang) * r, sin(ang) * r))
	dome.append(Vector2(25, 6))
	dome.append(Vector2(-25, 6))
	draw_colored_polygon(dome, col)
	draw_polyline(dome, Color(0.75, 0.85, 1.0, 0.5), 1.5, true)
	# Inner bell.
	draw_arc(Vector2(0, 2), 14.0, PI, TAU, 18, Color(0.8, 0.9, 1.0, 0.35), 2.0, true)
	# Tentacles.
	for i in 6:
		var x := -20.0 + i * 8.0
		var pts := PackedVector2Array()
		for j in 6:
			var t := float(j) / 5.0
			pts.append(Vector2(x + sin(_time * 3.0 + i * 1.2 + t * 2.0) * 4.0 * t, 6.0 + t * 30.0))
		draw_polyline(pts, Color(0.55, 0.65, 1.0, 0.45), 1.6, true)
	# Electric discharge.
	if _pulse > 0.15:
		for i in 7:
			var ang := _time * 3.0 + i * TAU / 7.0
			var a := Vector2(cos(ang), sin(ang)) * 27.0
			var b := Vector2(cos(ang + 0.3), sin(ang + 0.3)) * (60.0 + _pulse * 40.0)
			var mid := (a + b) * 0.5 + Vector2(randf_range(-8, 8), randf_range(-8, 8))
			draw_polyline(PackedVector2Array([a, mid, b]), Color(0.7, 0.95, 1.0, _pulse * 0.7), 1.5, true)
	# Bioluminescent spots.
	for i in 4:
		var ang2 := i * TAU / 4.0 + _time * 0.8
		draw_circle(Vector2(cos(ang2) * 14.0, sin(ang2) * 14.0 - 6.0), 2.0, Color(0.8, 1.0, 1.0, 0.7))


func _draw_eel() -> void:
	var flash := _flash
	var body := Color(0.10, 0.22, 0.14).lerp(Color(1.0, 0.9, 0.7), flash)
	var edge := Color(0.03, 0.09, 0.05)
	# Sinuous body behind the head.
	var pts := PackedVector2Array()
	for i in 10:
		var t := float(i) / 9.0
		var x := 4.0 - t * 62.0
		var y := sin(_time * 4.5 - t * 4.0) * (4.0 + t * 9.0)
		pts.append(Vector2(x, y))
	draw_polyline(pts, body.darkened(0.25), 9.0, true)
	draw_polyline(pts, body, 5.0, true)
	# Fins.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-18, -3), Vector2(-42, -12), Vector2(-54, -2), Vector2(-36, 2)
	]), Color(0.18, 0.4, 0.25, 0.55))
	# Head.
	draw_colored_polygon(PackedVector2Array([
		Vector2(24, 0), Vector2(10, -10), Vector2(-4, -8), Vector2(-2, 0), Vector2(-4, 8), Vector2(10, 10)
	]), body)
	draw_polyline(PackedVector2Array([
		Vector2(24, 0), Vector2(10, -10), Vector2(-4, -8), Vector2(-2, 0), Vector2(-4, 8), Vector2(10, 10), Vector2(24, 0)
	]), edge, 1.6, true)
	# Jaw.
	draw_line(Vector2(24, 0), Vector2(6, -7), edge, 1.5)
	draw_line(Vector2(24, 0), Vector2(6, 7), edge, 1.5)
	for i in 3:
		draw_line(Vector2(20 - i * 4, -2 - i), Vector2(18 - i * 4, 0), Color(0.9, 0.95, 0.8, 0.8), 1.0)
	# Eye + photophores.
	draw_circle(Vector2(8, -5), 3.0, Color(1.0, 0.9, 0.5))
	draw_circle(Vector2(9, -5), 1.4, Color(0.05, 0.05, 0.02))
	for i in 4:
		var t2 := i / 4.0
		draw_circle(Vector2(2 - t2 * 40.0, sin(_time * 4.5 - t2 * 4.0) * (4.0 + t2 * 9.0)), 1.8, Color(0.6, 1.0, 0.7, 0.8))
	# Windup telegraph.
	if _state == "windup":
		var a := Color(1.0, 0.25, 0.25, 0.5 + 0.3 * sin(_time * 20.0))
		draw_line(Vector2(18, 0), Vector2(210, 0), a, 2.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(18, -10), Vector2(220, 0), Vector2(18, 10)
		]), Color(1.0, 0.2, 0.2, 0.05))
