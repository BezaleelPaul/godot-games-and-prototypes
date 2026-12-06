class_name DomainBoss
extends CharacterBody2D
## Genshin-style domain guardian. Three phases: charges and volleys, then a
## resonance shield held up by pylons, then an enraged final phase.

const TEX := preload("res://assets/textures/leviathan_doom.png")

var world = null
var player: Player = null
var domain = null
var boss_name := "DOMAIN GUARDIAN"
var element := Color(0.45, 1.0, 0.9)
var max_health := 1250.0
var health := 1250.0
var phase := 1
var active := false
var dead := false
var weak := false
var shielded := false
var cinematic := false
var pylons: Array = []
var body_radius := 58.0

var _time := 0.0
var _state := "dormant"
var _state_timer := 0.0
var _attack_cd := 2.0
var _flash := 0.0
var _facing := Vector2.DOWN
var _charge_dir := Vector2.RIGHT
var _touch_cd := 0.0
var _volley := 0
var _volley_timer := 0.0
var _sprite: DoomSprite
var _base_tint := Color(0.70, 1.18, 1.10)


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	motion_mode = MOTION_MODE_FLOATING
	z_index = 12
	_facing = Vector2.DOWN
	rotation = _facing.angle()
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 48.0
	shape.shape = circle
	add_child(shape)
	_sprite = DoomSprite.new()
	_sprite.texture = TEX
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.setup(4, 8)
	_sprite.scale = Vector2(2.0, 2.0)
	_sprite.show_behind_parent = true
	_sprite.modulate = _base_tint
	add_child(_sprite)
	var aura := Sprite2D.new()
	aura.texture = Fx.soft_texture()
	var aura_mat := CanvasItemMaterial.new()
	aura_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aura_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	aura.material = aura_mat
	aura.modulate = Color(element.r, element.g, element.b, 0.16)
	aura.scale = Vector2(8.5, 6.5)
	aura.show_behind_parent = true
	add_child(aura)
	set_physics_process(false)
	scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 1.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func start() -> void:
	if active:
		return
	active = true
	set_physics_process(true)
	_state = "intro"
	_state_timer = 2.0
	AudioManager.play_sfx("roar", 0.0, 0.7, 0.02)
	if world:
		world.add_trauma(0.9)
		world.spawn_ring(global_position, element, 40.0, 760.0, 1.5, 5.0)
		world.notify("DOMAIN GUARDIAN // " + boss_name, UI.AMBER, 3.0)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_time += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	_touch_cd = maxf(0.0, _touch_cd - delta)
	if player == null and world:
		player = world.player
	if _sprite:
		_sprite.rotation = -rotation
		_sprite.face(_facing)
		_sprite.tick(delta, 5.0)
		var tint := _base_tint.lerp(Color(1.4, 0.7, 0.6), _flash)
		if _state == "telegraph_charge":
			tint = tint.lerp(Color(1.3, 0.5, 0.45), 0.35 + 0.25 * sin(_time * 20.0))
		if weak:
			tint = tint.lerp(Color(1.4, 1.2, 0.7), 0.25 + 0.20 * sin(_time * 10.0))
		_sprite.modulate = tint
	queue_redraw()
	if player == null or not player.alive:
		velocity = velocity.move_toward(Vector2.ZERO, 300.0 * delta)
		return

	if _state == "intro":
		velocity = Vector2.ZERO
		_state_timer -= delta
		var aim := (player.global_position - global_position).normalized()
		rotation = lerp_angle(rotation, aim.angle(), delta * 1.6)
		if _state_timer <= 0.0:
			_state = "approach"
			_attack_cd = 1.0
		move_and_slide()
		return

	# Phase transitions.
	if phase == 1 and health <= max_health * 0.70:
		_enter_phase_two()
	elif phase == 2 and health <= max_health * 0.35:
		_enter_phase_three()

	if shielded:
		_state = "shield"
		velocity = velocity.move_toward(Vector2.ZERO, 280.0 * delta)
		_volley_timer -= delta
		if _volley_timer <= 0.0:
			_volley_timer = 1.9
			_fire_volley(6)
		_contact()
		move_and_slide()
		return

	var to := player.global_position - global_position
	var dist := to.length()
	_facing = to.normalized()
	rotation = lerp_angle(rotation, _facing.angle(), delta * 2.0)
	_state_timer -= delta
	match _state:
		"approach":
			var desired := _facing * maxf(0.0, (dist - 280.0) * 0.6) + _facing.orthogonal() * sin(_time * 0.8) * 50.0
			velocity = velocity.move_toward(desired.limit_length(185.0), 250.0 * delta)
			_attack_cd -= delta
			if _attack_cd <= 0.0:
				_choose_attack()
		"telegraph_charge":
			velocity = velocity.move_toward(Vector2.ZERO, 700.0 * delta)
			_charge_dir = (player.global_position - global_position).normalized()
			if _state_timer <= 0.0:
				_state = "charge"
				_state_timer = 0.85
				velocity = _charge_dir * 760.0
				AudioManager.play_sfx("roar", -3.0, 1.15, 0.03)
				if world:
					world.add_trauma(0.55)
		"charge":
			velocity = velocity.move_toward(_charge_dir * 780.0, 2200.0 * delta)
			if _state_timer <= 0.0:
				_state = "stun"
				_state_timer = 1.6 if phase < 3 else 1.15
				weak = true
				AudioManager.play_sfx("hit", -2.0, 0.6, 0.02)
				if world:
					world.add_trauma(0.7)
					world.notify("WEAK POINT EXPOSED  //  BURN IT DOWN", UI.AMBER, 2.0)
		"stun":
			velocity = velocity.move_toward(Vector2.ZERO, 260.0 * delta)
			if _state_timer <= 0.0:
				weak = false
				_state = "approach"
				_attack_cd = 1.5 if phase == 1 else 0.9
		"volley":
			velocity = velocity.move_toward(Vector2.ZERO, 420.0 * delta)
			_volley_timer -= delta
			if _volley_timer <= 0.0 and _volley < 2 + phase:
				_fire_volley(8 + phase * 2)
				_volley += 1
				_volley_timer = 0.45
			if _state_timer <= 0.0:
				_state = "approach"
				_attack_cd = 1.2
		"summon":
			velocity = velocity.move_toward(Vector2.ZERO, 500.0 * delta)
			if _state_timer <= 0.0:
				_summon()
				_state = "approach"
				_attack_cd = 1.8
	_contact()
	move_and_slide()
	if get_slide_collision_count() > 0:
		velocity = velocity.rotated(randf_range(-0.5, 0.5))


func _contact() -> void:
	if player == null:
		return
	var dist := global_position.distance_to(player.global_position)
	if dist < 68.0 and _touch_cd <= 0.0:
		_touch_cd = 1.0
		var dmg := (26.0 if _state == "charge" else 17.0) * GameState.enemy_damage_mult()
		player.take_damage(dmg, global_position)
		if world:
			world.add_trauma(0.6)


func _enter_phase_two() -> void:
	phase = 2
	shielded = true
	weak = false
	_state = "shield"
	_volley_timer = 1.6
	if world:
		world.notify("PHASE II // RESONANCE SHIELD", element, 3.0)
		world.spawn_ring(global_position, element, 40.0, 520.0, 1.0, 4.0)
		world.spawn_domain_pylons(self)
	AudioManager.play_sfx("roar", -2.0, 0.92, 0.03)


func _enter_phase_three() -> void:
	phase = 3
	shielded = false
	weak = false
	_state = "approach"
	_attack_cd = 0.8
	if world:
		world.notify("PHASE III // THE GUARDIAN ENRAGES", UI.RED, 3.0)
		world.add_trauma(0.6)
	AudioManager.play_sfx("roar", -1.0, 1.05, 0.03)


func _choose_attack() -> void:
	var roll := randf()
	if phase == 1:
		if roll < 0.58:
			_start_charge()
		else:
			_start_volley()
	else:
		if roll < 0.42:
			_start_charge()
		elif roll < 0.74:
			_start_volley()
		else:
			_start_summon()


func _start_charge() -> void:
	_state = "telegraph_charge"
	_state_timer = 0.9 if phase < 3 else 0.7
	weak = false
	AudioManager.play_sfx("alarm", -4.0, 0.8, 0.02)
	if world:
		world.add_trauma(0.25)


func _start_volley() -> void:
	_state = "volley"
	_volley = 0
	_volley_timer = 0.0
	_state_timer = 1.5 + phase * 0.3
	AudioManager.play_sfx("boss_hit", -6.0, 0.7, 0.02)


func _start_summon() -> void:
	_state = "summon"
	_state_timer = 1.0
	AudioManager.play_sfx("roar", -8.0, 1.3, 0.03)


func _fire_volley(count: int) -> void:
	if world == null:
		return
	var offset := _time * 0.7
	for i in count:
		var ang := offset + TAU * i / count
		var dir := Vector2(cos(ang), sin(ang))
		world.spawn_hostile_projectile(global_position + dir * 64.0, dir.normalized(), 11.0 * GameState.enemy_damage_mult())
	AudioManager.play_sfx("fire", -10.0, 0.55, 0.04)
	if world:
		world.spawn_ring(global_position, element, 50.0, 130.0, 0.4, 3.0)


func _summon() -> void:
	if world == null:
		return
	for i in 2:
		var ang := randf() * TAU
		world.spawn_enemy("angler", global_position + Vector2(cos(ang), sin(ang)) * 280.0)
	AudioManager.play_sfx("roar", -6.0, 1.15, 0.02)
	world.spawn_ring(global_position, element, 60.0, 300.0, 0.7, 3.0)


func on_pylon_destroyed(pylon: Node) -> void:
	pylons.erase(pylon)
	if not shielded:
		return
	if pylons.is_empty():
		shielded = false
		weak = true
		_state = "stun"
		_state_timer = 2.6
		AudioManager.play_sfx("shard", -2.0, 0.55, 0.03)
		if world:
			world.notify("SHIELD COLLAPSED  //  ATTACK NOW", UI.AMBER, 3.0)
			world.spawn_ring(global_position, element, 60.0, 700.0, 1.0, 5.0)
			world.add_trauma(0.6)


func take_damage(amount: float, source := Vector2.ZERO) -> void:
	if dead:
		return
	if shielded:
		if world:
			world.float_text(global_position + Vector2(0, -70), "SHIELDED", element, 18)
			world.spawn_impact(global_position + (source - global_position).normalized() * -40.0, element, 4)
		return
	var mult := 2.0 if weak else 1.0
	var actual := amount * mult
	health = maxf(0.0, health - actual)
	_flash = 1.0
	if world:
		world.float_text(global_position + Vector2(randf_range(-30, 30), -60), str(int(actual)), UI.AMBER if weak else UI.WHITE, 20)
		world.spawn_impact(global_position + (source - global_position).normalized() * -30.0, element, 8)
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
	shielded = false
	set_physics_process(false)
	velocity = Vector2.ZERO
	AudioManager.play_sfx("roar", 0.0, 0.55, 0.02)
	if world:
		world.on_domain_boss_died(self)
	await get_tree().create_timer(0.5).timeout
	for i in 8:
		if world:
			world.spawn_explosion(global_position + Vector2(randf_range(-80, 80), randf_range(-80, 80)), 1.4, element)
			world.add_trauma(0.3)
		AudioManager.play_sfx("explosion", -6.0, randf_range(0.8, 1.4), 0.1)
		await get_tree().create_timer(0.15).timeout
	if world:
		world.spawn_ring(global_position, element, 60.0, 900.0, 1.2, 6.0)
	queue_free()


func _draw() -> void:
	var glow := Color(element.r, element.g, element.b, 0.05 + 0.04 * (0.5 + 0.5 * sin(_time * 2.0)))
	draw_circle(Vector2(8, 0), 150.0, glow)
	draw_circle(Vector2(-40, 0), 210.0, Color(element.r, element.g, element.b, 0.02))
	# Rotating elemental sigil.
	for i in 3:
		var r := 120.0 + i * 26.0
		var a0 := _time * (0.4 + i * 0.15) + i * 2.0
		draw_arc(Vector2.ZERO, r, a0, a0 + 2.2, 22, Color(element.r, element.g, element.b, 0.10 + i * 0.03), 2.0, true)
	# Shield ring.
	if shielded:
		var pulse := 0.5 + 0.5 * sin(_time * 5.0)
		draw_arc(Vector2.ZERO, 96.0, 0, TAU, 40, Color(element.r, element.g, element.b, 0.30 + pulse * 0.25), 4.0, true)
		draw_circle(Vector2.ZERO, 88.0, Color(element.r, element.g, element.b, 0.035))
	# Charge telegraph.
	if _state == "telegraph_charge":
		var a := Color(1.0, 0.3, 0.24, 0.35 + 0.2 * sin(_time * 18.0))
		draw_line(Vector2(30, 0), Vector2(640, 0), a, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(30, -26), Vector2(660, 0), Vector2(30, 26)]), Color(1.0, 0.2, 0.16, 0.05))
	# Weak point marker.
	if weak:
		var wp := Vector2(0, -30)
		draw_circle(wp, 18.0 + 5.0 * sin(_time * 9.0), Color(1.0, 0.85, 0.4, 0.18))
		draw_circle(wp, 6.0, Color(1.0, 0.9, 0.5, 0.9))
