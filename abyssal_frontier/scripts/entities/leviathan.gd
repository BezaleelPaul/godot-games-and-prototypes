class_name Leviathan
extends CharacterBody2D
## Final boss: a multi-phase abyssal leviathan guarding the Core.

var world = null
var player: Player = null
var max_health := 900.0
var health := 900.0
var phase := 1
var active := false
var dead := false
var weak := false
var state := "dormant"
var _state_timer := 0.0
var _attack_cd := 3.0
var _time := 0.0
var _flash := 0.0
var _facing := Vector2.LEFT
var _charge_dir := Vector2.LEFT
var _touch_cd := 0.0
var _volley := 0
var _volley_timer := 0.0
var _summoned := false
var _roared := false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	motion_mode = MOTION_MODE_FLOATING
	z_index = 12
	body_radius = 54.0
	_facing = Vector2.DOWN
	rotation = _facing.angle()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 48.0
	shape.shape = circle
	add_child(shape)
	var glow := PointLight2D.new()
	glow.texture = Fx.soft_texture()
	glow.color = Color(1.0, 0.25, 0.32)
	glow.energy = 1.35
	glow.texture_scale = 6.0
	add_child(glow)
	set_physics_process(false)
	scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 1.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


var body_radius := 54.0


func begin() -> void:
	if active:
		return
	active = true
	set_physics_process(true)
	state = "intro"
	_state_timer = 2.5
	AudioManager.play_sfx("roar", 0.0, 0.7, 0.02)
	AudioManager.play_music("boss", 1.5)
	if world:
		world.add_trauma(0.8)
		world.notify("WARNING // LEVIATHAN", UI.RED, 3.0)
		world.spawn_ring(global_position, Color(1.0, 0.25, 0.3), 40.0, 640.0, 1.4, 4.0)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_time += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	_touch_cd = maxf(0.0, _touch_cd - delta)
	if player == null and world:
		player = world.player
	if world and world.sonar_time > 0.0:
		pass
	queue_redraw()
	if player == null or not player.alive:
		velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
		return

	var to := player.global_position - global_position
	var dist := to.length()
	_facing = to.normalized()
	rotation = lerp_angle(rotation, _facing.angle(), clampf(delta * 2.0, 0.0, 1.0))

	if health <= max_health * 0.62 and phase == 1:
		phase = 2
		_state_timer = 0.8
		AudioManager.play_sfx("roar", -2.0, 0.9, 0.03)
		if world:
			world.notify("PHASE II // THE HUNT BEGINS", UI.AMBER, 2.4)
			world.add_trauma(0.5)
	if health <= max_health * 0.30 and phase == 2:
		phase = 3
		_state_timer = 0.8
		weak = false
		AudioManager.play_sfx("roar", -1.0, 1.05, 0.03)
		if world:
			world.notify("PHASE III // ENRAGED", UI.RED, 2.4)
			world.add_trauma(0.7)

	_state_timer -= delta
	match state:
		"intro":
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				state = "approach"
				_attack_cd = 1.2
		"approach":
			var desired := _facing * maxf(0.0, (dist - 300.0) * 0.6) + _facing.orthogonal() * sin(_time * 0.8) * 60.0
			velocity = velocity.move_toward(desired.limit_length(170.0), 240.0 * delta)
			_attack_cd -= delta
			if _attack_cd <= 0.0:
				_choose_attack()
		"telegraph_charge":
			velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
			_charge_dir = (player.global_position - global_position).normalized()
			_facing = _charge_dir
			if _state_timer <= 0.0:
				state = "charge"
				_state_timer = 0.85
				velocity = _charge_dir * 720.0
				AudioManager.play_sfx("roar", -3.0, 1.2, 0.03)
				if world:
					world.add_trauma(0.55)
		"charge":
			velocity = velocity.move_toward(_charge_dir * 760.0, 2200.0 * delta)
			if _state_timer <= 0.0:
				state = "stun"
				_state_timer = 1.7 if phase < 3 else 1.25
				weak = true
				AudioManager.play_sfx("hit", -2.0, 0.6, 0.02)
				if world:
					world.add_trauma(0.7)
					world.notify("WEAK POINT EXPOSED", UI.AMBER, 1.8)
		"stun":
			velocity = velocity.move_toward(Vector2.ZERO, 260.0 * delta)
			if _state_timer <= 0.0:
				weak = false
				state = "approach"
				_attack_cd = 1.6 if phase == 1 else 1.0
		"ink":
			velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
			_volley_timer -= delta
			if _volley_timer <= 0.0 and _volley < (2 + phase):
				_fire_volley()
				_volley += 1
				_volley_timer = 0.42
			if _state_timer <= 0.0:
				state = "approach"
				_attack_cd = 1.8 if phase == 1 else 1.0
		"summon":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			if _state_timer <= 0.0:
				_summon()
				state = "approach"
				_attack_cd = 2.0
		"recover":
			velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
			if _state_timer <= 0.0:
				state = "approach"
				_attack_cd = 0.8

	move_and_slide()
	if get_slide_collision_count() > 0:
		velocity = velocity.rotated(randf_range(-0.5, 0.5))

	# Contact.
	if dist < 66.0 and _touch_cd <= 0.0:
		_touch_cd = 1.0
		var dmg := 24.0 if state == "charge" else 16.0
		player.take_damage(dmg, global_position)
		if world:
			world.add_trauma(0.6)


func _choose_attack() -> void:
	var roll := randf()
	if phase == 1:
		if roll < 0.55:
			_start_charge()
		else:
			_start_ink()
	else:
		if roll < 0.42:
			_start_charge()
		elif roll < 0.72:
			_start_ink()
		else:
			_start_summon()


func _start_charge() -> void:
	state = "telegraph_charge"
	_state_timer = 0.95 if phase == 1 else 0.75
	weak = false
	AudioManager.play_sfx("alarm", -4.0, 0.8, 0.02)
	if world:
		world.add_trauma(0.25)


func _start_ink() -> void:
	state = "ink"
	_volley = 0
	_volley_timer = 0.0
	_state_timer = 1.6 + phase * 0.35
	AudioManager.play_sfx("boss_hit", -6.0, 0.7, 0.02)


func _start_summon() -> void:
	state = "summon"
	_state_timer = 1.1
	weak = false
	AudioManager.play_sfx("roar", -8.0, 1.3, 0.03)


func _fire_volley() -> void:
	if world == null:
		return
	var count := 8 + phase * 2
	var offset := _time * 0.7
	for i in count:
		var ang := offset + TAU * i / count
		var dir := Vector2(cos(ang), sin(ang))
		if randf() < 0.35:
			dir += _facing * 0.4
		world.spawn_hostile_projectile(global_position + dir * 60.0, dir.normalized(), 11.0)
	AudioManager.play_sfx("fire", -10.0, 0.55, 0.04)
	if world:
		world.spawn_ring(global_position, Color(1.0, 0.25, 0.35), 50.0, 120.0, 0.4, 3.0)


func _summon() -> void:
	if world == null:
		return
	var base := global_position
	for i in 2:
		var ang := randf() * TAU
		var pos := base + Vector2(cos(ang), sin(ang)) * 300.0
		world.spawn_enemy("angler", pos)
	AudioManager.play_sfx("roar", -6.0, 1.15, 0.02)
	world.spawn_ring(global_position, Color(1.0, 0.4, 0.3), 60.0, 300.0, 0.7, 3.0)


func take_damage(amount: float, source := Vector2.ZERO) -> void:
	if dead:
		return
	var mult := 1.7 if weak else 1.0
	var actual := amount * mult
	health = maxf(0.0, health - actual)
	_flash = 1.0
	if world:
		world.float_text(global_position + Vector2(randf_range(-30, 30), -60), str(int(actual)), UI.AMBER if weak else UI.WHITE, 20)
		world.spawn_impact(global_position + (source - global_position).normalized() * -30.0, Color(1.0, 0.5, 0.4), 8)
		world.add_trauma(0.12)
		if world.hud:
			world.hud.set_boss_health(health / max_health)
	AudioManager.play_sfx("boss_hit", -8.0, 1.0, 0.06)
	queue_redraw()
	if health <= 0.0:
		_die()


func _die() -> void:
	if dead:
		return
	dead = true
	weak = false
	set_physics_process(false)
	velocity = Vector2.ZERO
	AudioManager.play_sfx("roar", 0.0, 0.55, 0.02)
	if world:
		world.on_boss_defeated(global_position)
	await get_tree().create_timer(0.6).timeout
	for i in 10:
		if world:
			world.spawn_explosion(global_position + Vector2(randf_range(-80, 80), randf_range(-80, 80)), 1.5, Color(1.0, 0.4, 0.35))
			world.add_trauma(0.35)
		AudioManager.play_sfx("explosion", -6.0, randf_range(0.8, 1.4), 0.1)
		await get_tree().create_timer(0.16).timeout
	if world:
		world.spawn_ring(global_position, Color(1.0, 0.5, 0.4), 60.0, 900.0, 1.2, 6.0)
	queue_free()


func _draw() -> void:
	var flash := _flash
	var body_col := Color(0.22, 0.13, 0.24).lerp(Color(1.0, 0.75, 0.7), flash)
	var edge := Color(0.04, 0.015, 0.06)
	var glow_col := Color(1.0, 0.22, 0.30, 0.05 + 0.04 * (0.5 + 0.5 * sin(_time * 2.0)))
	draw_circle(Vector2(10, 0), 150.0, glow_col)
	draw_circle(Vector2(-50, 0), 210.0, Color(1.0, 0.15, 0.25, 0.025))
	if state == "telegraph_charge":
		body_col = body_col.lerp(Color(0.65, 0.12, 0.12), 0.5 + 0.3 * sin(_time * 20.0))
	# Target line telegraph.
	if state == "telegraph_charge":
		var a := Color(1.0, 0.2, 0.22, 0.35 + 0.2 * sin(_time * 18.0))
		draw_line(Vector2(30, 0), Vector2(620, 0), a, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(30, -26), Vector2(640, 0), Vector2(30, 26)]), Color(1.0, 0.15, 0.15, 0.05))
	# Body: segmented serpent curling behind the head.
	for i in range(12, 0, -1):
		var t := i / 12.0
		var sway := sin(_time * 2.0 - t * 4.0) * (16.0 + t * 26.0)
		var p := Vector2(-44.0 - t * 178.0, sway)
		var r := 44.0 * (1.0 - t * 0.55)
		draw_circle(p, r + 5.0, Color(0.02, 0.02, 0.04, 0.7))
		draw_circle(p, r, body_col.darkened(0.08 + t * 0.10))
		draw_arc(p, r + 1.0, PI * 0.55, PI * 1.45, 18, Color(0.55, 0.3, 0.5, 0.45), 2.0, true)
		draw_arc(p, r * 0.7, -PI * 0.4, PI * 0.35, 14, Color(1.0, 0.35, 0.4, 0.10), 4.0, true)
		# Dorsal spines.
		draw_line(p + Vector2(0, -r * 0.75), p + Vector2(-8, -r - 16.0), Color(0.55, 0.3, 0.45, 0.8), 2.5)
		draw_line(p + Vector2(0, r * 0.72), p + Vector2(-8, r + 12.0), Color(0.45, 0.25, 0.4, 0.6), 2.0)
		if i % 2 == 0:
			draw_circle(p + Vector2(r * 0.4, -r * 0.3), 3.0, Color(1.0, 0.4, 0.45, 0.75))
			draw_circle(p + Vector2(r * 0.4, -r * 0.3), 8.0, Color(1.0, 0.3, 0.35, 0.06))
	# Tail tip glow.
	draw_circle(Vector2(-214, sin(_time * 2.0 - 4.0) * 42.0), 28.0, Color(1.0, 0.25, 0.3, 0.05))
	# Fins.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-10, -40), Vector2(-60, -80), Vector2(-84, -30), Vector2(-36, -20)
	]), Color(0.12, 0.12, 0.2, 0.8))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-10, 40), Vector2(-60, 80), Vector2(-84, 30), Vector2(-36, 20)
	]), Color(0.12, 0.12, 0.2, 0.8))
	# Head.
	var head := PackedVector2Array([
		Vector2(62, 0), Vector2(38, -32), Vector2(-6, -48), Vector2(-44, -30),
		Vector2(-52, 0), Vector2(-44, 30), Vector2(-6, 48), Vector2(38, 32)
	])
	draw_colored_polygon(head, body_col)
	draw_polyline(head, edge, 4.0, true)
	draw_polyline(PackedVector2Array([
		Vector2(38, -32), Vector2(0, -44), Vector2(-30, -34), Vector2(-48, -12)
	]), Color(1.0, 0.42, 0.45, 0.28), 2.0, true)
	# Jaw.
	draw_line(Vector2(62, 0), Vector2(26, -26), edge, 3.0)
	draw_line(Vector2(62, 0), Vector2(26, 26), edge, 3.0)
	for i in 6:
		var tx := 58.0 - i * 5.0
		draw_line(Vector2(tx, -4.0 - i * 3.0), Vector2(tx - 4, 0), Color(0.92, 0.9, 0.75, 0.9), 1.8)
		draw_line(Vector2(tx, 4.0 + i * 3.0), Vector2(tx - 4, 0), Color(0.92, 0.9, 0.75, 0.9), 1.8)
	# Eyes.
	for s in [-1, 1]:
		draw_circle(Vector2(22, 21 * s), 13.0, Color(1.0, 0.2, 0.15, 0.10))
		draw_circle(Vector2(20, 20 * s), 8.0, Color(1.0, 0.25, 0.15, 0.6))
		draw_circle(Vector2(20, 20 * s), 4.5, Color(1.0, 0.65, 0.25, 0.98))
		draw_circle(Vector2(21, 20 * s), 2.0, Color(0.05, 0.02, 0.02))
		draw_arc(Vector2(20, 20 * s), 9.0, 0, TAU, 20, Color(1.0, 0.4, 0.35, 0.5), 1.5, true)
	# Bioluminescent scars.
	for i in 4:
		var x := -30.0 + i * 14.0
		draw_line(Vector2(x, -34 + i * 3.0), Vector2(x + 8, -20 + i * 3.0), Color(1.0, 0.35, 0.3, 0.4), 2.0)
	# Weak point.
	if weak:
		var pulse := 0.5 + 0.5 * sin(_time * 12.0)
		draw_circle(Vector2(-60, 0), 34.0 + pulse * 8.0, Color(1.0, 0.6, 0.2, 0.12))
		draw_circle(Vector2(-60, 0), 16.0, Color(1.0, 0.75, 0.35, 0.6))
		draw_circle(Vector2(-60, 0), 7.0, Color(1, 1, 0.85, 0.9))
		draw_arc(Vector2(-60, 0), 40.0, 0, TAU, 32, Color(1.0, 0.65, 0.3, 0.4), 2.0, true)
	# Stun stars.
	if state == "stun":
		for i in 3:
			var ang := _time * 5.0 + i * TAU / 3.0
			draw_circle(Vector2(0, -60) + Vector2(cos(ang) * 30.0, sin(ang) * 8.0), 2.5, Color(1, 0.9, 0.5, 0.7))
