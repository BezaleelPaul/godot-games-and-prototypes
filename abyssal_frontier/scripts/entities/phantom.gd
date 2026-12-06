class_name Phantom
extends Node2D
## The Pale Choir: a mythic drifter that exists in the deep sectors.
##
## It ignores walls, ignores sonar (it is not a solid contact), and dissolves
## when the headlamp reaches it. What it does instead is drain the cold out of
## the hull, so the horror is pressure rather than damage.

const JELLY := preload("res://assets/textures/jelly_doom.png")

var world = null
var player = null

var _sprite: DoomSprite
var _aura: Sprite2D
var _t := 0.0
var _alpha := 0.0
var _target := 0.0
var _drift := Vector2.ZERO


func _ready() -> void:
	z_index = 4
	_sprite = DoomSprite.new()
	_sprite.texture = JELLY
	_sprite.setup(4, 8)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(3.2, 3.2)
	_sprite.modulate = Color(0.78, 0.62, 1.0, 0.0)
	add_child(_sprite)

	_aura = Sprite2D.new()
	_aura.texture = Fx.soft_texture()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_aura.material = mat
	_aura.modulate = Color(0.55, 0.30, 1.0, 0.0)
	_aura.scale = Vector2(9.0, 9.0)
	add_child(_aura)

	_drift = Vector2(cos(randf() * TAU), sin(randf() * TAU)) * 30.0


func _process(delta: float) -> void:
	_t += delta
	if player == null and world:
		player = world.player
	if player == null:
		return

	var to: Vector2 = player.global_position - global_position
	var d := to.length()
	# It closes slowly, and only ever straight through the rock.
	if d > 60.0:
		global_position += to.normalized() * 24.0 * delta
	global_position += _drift * delta * 0.35
	if global_position.distance_to(player.global_position) > 1400.0:
		queue_free()
		return

	# Light banishes it; darkness lets it thicken.
	var lit: bool = player.lights_on and player.battery > 0.0 and d < 560.0
	_target = 0.0 if lit else 0.55
	_alpha = lerpf(_alpha, _target, clampf(delta * 0.9, 0.0, 1.0))
	var pulse := 0.65 + 0.35 * sin(_t * 0.8)
	_sprite.modulate.a = _alpha * pulse
	_aura.modulate.a = _alpha * 0.22 * pulse
	_sprite.face(to)
	_sprite.tick(delta, 2.2)

	# The cold: a slow oxygen bleed while it is close and unlit.
	if _alpha > 0.25 and d < 300.0:
		player.o2 = maxf(0.0, player.o2 - 1.4 * delta)
