class_name Enemy
extends CharacterBody2D
## Abyssal fauna. Three species with distinct behaviour and silhouettes.

const TEX_ANGLER := preload("res://assets/textures/angler.png")
const TEX_JELLY := preload("res://assets/textures/jelly.png")
const TEX_EEL := preload("res://assets/textures/eel.png")
const TEX_KAIJU := preload("res://assets/textures/kaiju.png")
# Doom-style turntable: 8 facing angles x 4 swim frames, pre-rendered in Blender.
const TEX_ANGLER_DOOM := preload("res://assets/textures/angler_doom.png")
const TEX_JELLY_DOOM := preload("res://assets/textures/jelly_doom.png")
const TEX_EEL_DOOM := preload("res://assets/textures/eel_doom.png")
const TEX_KAIJU_DOOM := preload("res://assets/textures/kaiju_doom.png")

var kind := "angler"
var elite := false
var size_scale := 1.0
var variant := -1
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
var _tint := Color(1, 1, 1)
var _sprite: Sprite2D
var _directional: DoomSprite = null
var _shape: CollisionShape2D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	motion_mode = MOTION_MODE_FLOATING
	z_index = 6
	# Individual variation: no two predators are the same size.
	if size_scale == 1.0:
		size_scale = randf_range(0.9, 1.08)
	if variant < 0:
		variant = randi() % 3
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
	_shape = shape

	# The angler is pre-rendered from 8 angles, so it selects a row instead of
	# rotating. Every other species still uses a single-view sprite.
	if kind in ["angler", "jelly", "eel", "kaiju"]:
		_directional = DoomSprite.new()
	_sprite = _directional if _directional else Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(2.0, 2.0) * size_scale
	_sprite.show_behind_parent = true
	match kind:
		"jelly":
			if _directional:
				_sprite.texture = TEX_JELLY_DOOM
				_directional.setup(4, 8)
				_sprite.scale = Vector2(1.05, 1.05) * size_scale
			else:
				_sprite.texture = TEX_JELLY
				_sprite.hframes = 12
		"eel":
			if _directional:
				_sprite.texture = TEX_EEL_DOOM
				_directional.setup(4, 8)
				_sprite.scale = Vector2(1.0, 1.0) * size_scale
			else:
				_sprite.texture = TEX_EEL
				_sprite.hframes = 12
		"kaiju":
			if _directional:
				_sprite.texture = TEX_KAIJU_DOOM
				_directional.setup(4, 8)
				_sprite.scale = Vector2(1.25, 1.25) * size_scale
			else:
				_sprite.texture = TEX_KAIJU
				_sprite.hframes = 9
				_sprite.scale = Vector2(1.7, 1.7) * size_scale
		_:
			if _directional:
				_sprite.texture = TEX_ANGLER_DOOM
				_directional.setup(4, 8)
				# 128 px cell rendered near 1:1; the old 48x32 art ran at 2x.
				_sprite.scale = Vector2(0.95, 0.95) * size_scale
			else:
				_sprite.texture = TEX_ANGLER
				_sprite.hframes = 6
	# Boss-class creatures carry a heat aura: a dark silhouette in the void
	# needs some light of its own or the fight is unfair.
	if kind == "kaiju":
		var aura := Sprite2D.new()
		aura.texture = Fx.soft_texture()
		var amat := CanvasItemMaterial.new()
		amat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		amat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		aura.material = amat
		aura.modulate = Color(1.0, 0.30, 0.16, 0.13)
		aura.scale = Vector2(6.0, 4.4)
		add_child(aura)
	add_child(_sprite)
	# Only radial jellies may mirror; directional predators must keep their
	# head aligned with the node's rotation toward movement.
	_sprite.flip_h = kind == "jelly" and _directional == null and randf() < 0.5
	_tint = SpeciesPalette.tint(
		kind, float(world.depth_factor) if world else 0.0, randf())
	_sprite.modulate = _tint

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
		"kaiju":
			max_health = 360.0 * scale_up
			speed = 82.0
			contact_damage = 26.0 * dmg_up
			aggro_radius = 900.0
			body_radius = 54.0
		_:
			max_health = 42.0 * scale_up
			speed = 140.0
			contact_damage = 11.0 * dmg_up
			aggro_radius = 560.0
			body_radius = 20.0
	# Descent contract pressure.
	max_health *= GameState.enemy_hp_mult()
	contact_damage *= GameState.enemy_damage_mult()
	if elite:
		max_health *= 2.3
		contact_damage *= 1.35
		speed *= 1.12
		aggro_radius *= 1.3
		body_radius += 6.0
		if _sprite:
			if _directional:
				_sprite.scale *= 1.15
			else:
				_sprite.scale = Vector2(2.4, 2.4) * size_scale
	# The biome shapes its predators.
	if world:
		match String(world.biome):
			"kelp":
				aggro_radius *= 0.62
				speed *= 1.15
			"rift":
				speed *= 1.12
				max_health *= 0.9
			"void":
				aggro_radius *= 1.6
				speed *= 0.88
			"crystal":
				aggro_radius *= 1.12
	# Apex individuals: physically larger, far more hull.
	body_radius *= size_scale
	max_health *= size_scale
	if _shape and _shape.shape is CircleShape2D:
		(_shape.shape as CircleShape2D).radius = body_radius
	health = max_health
	rotation = _facing.angle()
	if _directional:
		_sprite.rotation = -rotation
	scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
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
	var hull_noise := 0.0
	if player != null and "noise" in player:
		hull_noise = float(player.noise)
	var aggro := aggro_radius * light_factor * GameState.aggro_mult() * (1.0 + hull_noise * 0.55)
	match kind:
		"jelly":
			_jelly(delta, d)
		"eel":
			_eel(delta, d, aggro)
		"kaiju":
			_kaiju(delta, d, aggro)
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
	_move_manual(delta)
	if velocity.length() > 4.0:
		_facing = velocity.normalized()
	if kind != "jelly":
		rotation = lerp_angle(rotation, _facing.angle(), clampf(delta * 5.0, 0.0, 1.0))
	if _sprite:
		_sprite.position = Vector2(0, sin(_time * 1.8) * 1.2)
		_sprite.modulate = _tint.lerp(Color(1.0, 0.55, 0.45), _flash)
		if _directional:
			# Cancel the body rotation so the turntable stays upright, then
			# let the sheet pick the view for the travel direction.
			_sprite.rotation = -rotation
			_directional.face(_facing)
			_directional.tick(delta, 6.0)
		else:
			_sprite.frame = variant * 2 + int(_time * 3.0) % 2

	# Contact damage.
	if d < body_radius + 19.0 and _attack_cd <= 0.0:
		_attack_cd = 0.85
		player.take_damage(contact_damage, global_position)
		if world:
			world.spawn_impact(player.global_position, Color(1.0, 0.45, 0.3), 6)
	queue_redraw()


func _move_manual(delta: float) -> void:
	var step := velocity * delta
	if step.length() < 0.01:
		return
	var next := global_position + step
	if _blocked(next):
		var nx := Vector2(next.x, global_position.y)
		var ny := Vector2(global_position.x, next.y)
		if not _blocked(nx):
			global_position = nx
			velocity.y *= -0.2
		elif not _blocked(ny):
			global_position = ny
			velocity.x *= -0.2
		else:
			# Both axes blocked: steer around the corner instead of freezing.
			var heading := velocity.normalized()
			if heading.length() < 0.1:
				heading = Vector2.RIGHT.rotated(randf() * TAU)
			var best := heading
			var best_score := -2.0
			var probe := maxf(14.0, minf(body_radius * 0.8, 24.0))
			for i in 8:
				var dir := heading.rotated(i * TAU / 8.0)
				if not _blocked(global_position + dir * probe):
					var score := dir.dot(heading)
					if score > best_score:
						best_score = score
						best = dir
			velocity = best * velocity.length()
	else:
		global_position = next


func _blocked(pos: Vector2) -> bool:
	if world == null or world.gen == null:
		return false
	# Cap the probe radius: huge creatures may overlap walls visually, but their
	# centre must be able to pass through one-cell corridors or they freeze.
	var r := minf(body_radius * 0.72, 18.0)
	for off in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if world.gen.is_wall_at(pos + off):
			return true
	return false


func _angler(delta: float, d: float, aggro: float) -> void:
	# Readable attack: wind up, commit to a straight lunge, then recover with a
	# soft flank. The recovery window is where the player is meant to punish.
	_state_timer -= delta
	match _state:
		"windup":
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
			var aim := Vector2.ZERO
			if world:
				aim = world.nav_dir(global_position)
			if aim.length() < 0.1:
				aim = (player.global_position - global_position).normalized()
			_facing = aim
			if _state_timer <= 0.0:
				_state = "lunge"
				_state_timer = 0.34
				velocity = _facing * speed * 2.6
				AudioManager.play_sfx("boost", -15.0, 1.4, 0.04)
		"lunge":
			velocity = velocity.move_toward(_facing * speed * 2.6, 1700.0 * delta)
			if _state_timer <= 0.0:
				_state = "recover"
				_state_timer = 1.2
		"recover":
			velocity = velocity.move_toward(Vector2.ZERO, 380.0 * delta)
			if _state_timer <= 0.0:
				_state = "patrol"
				_state_timer = 1.0
				_attack_cd = 1.8
		_:
			if d < aggro:
				if not _aggro:
					_aggro = true
					if _growl_cd <= 0.0:
						_growl_cd = 5.0
						AudioManager.play_sfx("roar", -22.0, 1.6, 0.05)
				if d < 260.0 and _attack_cd <= 0.0:
					_state = "windup"
					_state_timer = 0.55
					AudioManager.play_sfx("alarm", -21.0, 1.6, 0.04)
				else:
					var to := Vector2.ZERO
					if world:
						to = world.nav_dir(global_position)
					if to.length() < 0.1:
						to = (player.global_position - global_position).normalized()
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
			var aim := Vector2.ZERO
			if world:
				aim = world.nav_dir(global_position)
			if aim.length() < 0.1:
				aim = (player.global_position - global_position).normalized()
			_facing = aim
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


func _kaiju(delta: float, d: float, aggro: float) -> void:
	_state_timer -= delta
	match _state:
		"windup":
			velocity = velocity.move_toward(Vector2.ZERO, 320.0 * delta)
			_facing = (player.global_position - global_position).normalized()
			rotation = lerp_angle(rotation, _facing.angle(), delta * 2.0)
			if _state_timer <= 0.0:
				_state = "lunge"
				_state_timer = 0.7
				velocity = _facing * 620.0
				AudioManager.play_sfx("roar", -10.0, 0.8, 0.04)
				if world:
					world.add_trauma(0.35)
		"lunge":
			velocity = velocity.move_toward(_facing * 620.0, 900.0 * delta)
			if _state_timer <= 0.0:
				_state = "recover"
				_state_timer = 1.4
		"recover":
			velocity = velocity.move_toward(Vector2.ZERO, 260.0 * delta)
			if _state_timer <= 0.0:
				_state = "patrol"
				_state_timer = 2.2
				_attack_cd = 3.5
		_:
			if d < aggro:
				if not _aggro:
					_aggro = true
					if world:
						world.on_kaiju_aggro(self)
						world.add_trauma(0.5)
					AudioManager.play_sfx("roar", -8.0, 0.65, 0.04)
				if d < 720.0 and _attack_cd <= 0.0:
					_state = "windup"
					_state_timer = 0.85
					AudioManager.play_sfx("alarm", -12.0, 0.8, 0.04)
				else:
					var to := Vector2.ZERO
					if world:
						to = world.nav_dir(global_position)
					if to.length() < 0.1:
						to = (player.global_position - global_position).normalized()
					velocity = velocity.move_toward(to * speed, 240.0 * delta)
			else:
				_aggro = false
				_wander(delta, 0.45)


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
	# An exhausted predator is exposed: this is the reward for baiting a lunge.
	if _state == "recover":
		amount *= 1.6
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
		if elite:
			drops += 2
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
		"kaiju": return Color(1.0, 0.32, 0.24)
		_: return Color(1.0, 0.55, 0.4)


func _draw() -> void:
	if world and world.sonar_time > 0.0:
		draw_arc(Vector2.ZERO, body_radius + 14.0, 0, TAU, 24, Color(0.6, 1.0, 0.95, 0.55), 2.0, true)
	if elite:
		var gold := Color(1.0, 0.78, 0.32)
		var pulse := 0.45 + 0.25 * sin(_time * 5.0)
		draw_arc(Vector2.ZERO, body_radius + 20.0, 0, TAU, 26, Color(gold.r, gold.g, gold.b, pulse), 2.0, true)
		draw_circle(Vector2.ZERO, body_radius + 26.0, Color(gold.r, gold.g, gold.b, 0.035))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-10, -body_radius - 34), Vector2(0, -body_radius - 46),
			Vector2(10, -body_radius - 34), Vector2(0, -body_radius - 38),
		]), gold)
	if _flash > 0.0:
		draw_circle(Vector2.ZERO, body_radius + 5.0, Color(1, 1, 1, 0.10 * _flash))
	if health < max_health:
		var w := 44.0
		draw_rect(Rect2(-w * 0.5, -body_radius - 32.0, w, 4), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(-w * 0.5, -body_radius - 32.0, w * clampf(health / max_health, 0.0, 1.0), 4), Color(1.0, 0.55, 0.45, 0.9))
	if _aggro and kind != "jelly":
		draw_circle(Vector2(0, -body_radius - 44.0), 3.0, Color(1.0, 0.35, 0.3, 0.8))
	# Angler lure glow.
	if kind == "angler":
		var lure := Vector2(28, -24)
		draw_circle(lure, 17.0, Color(0.95, 1.0, 0.65, 0.055))
		draw_circle(lure, 5.0, Color(1.0, 1.0, 0.75, 0.22))
	# Jelly electric discharge.
	if kind == "jelly" and _pulse > 0.15:
		for i in 6:
			var ang := _time * 3.0 + i * TAU / 6.0
			var a := Vector2(cos(ang), sin(ang)) * 26.0
			var b := Vector2(cos(ang + 0.3), sin(ang + 0.3)) * (62.0 + _pulse * 34.0)
			draw_line(a, b, Color(0.7, 0.95, 1.0, _pulse * 0.55), 1.5, true)
	# Kaiju charge telegraph.
	if kind == "kaiju" and _state == "windup":
		var ka := Color(1.0, 0.30, 0.20, 0.45 + 0.35 * sin(_time * 16.0))
		draw_line(Vector2(40, 0), Vector2(300, 0), ka, 4.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(40, -18), Vector2(320, 0), Vector2(40, 18)
		]), Color(1.0, 0.24, 0.16, 0.06))
	# Eel lunge telegraph.
	if kind == "eel" and _state == "windup":
		var a2 := Color(1.0, 0.25, 0.25, 0.5 + 0.3 * sin(_time * 20.0))
		draw_line(Vector2(18, 0), Vector2(210, 0), a2, 2.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(18, -10), Vector2(220, 0), Vector2(18, 10)
		]), Color(1.0, 0.2, 0.2, 0.05))
