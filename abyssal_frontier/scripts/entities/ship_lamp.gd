class_name ShipLamp
extends Node2D
## The sub's headlamp: one shadow-casting cone plus a soft spill around the
## hull. Attached to the Player, so it inherits the hull's aim rotation.
##
## The old "lamp" was a translucent polygon drawn on top of the scene - it lit
## nothing. This is a real Light2D, so walls throw shadows and anything outside
## the beam stays dark.

const CONE_ENERGY := 1.75
const SPILL_ENERGY := 0.66
const CONE_SCALE := 4.4      # 256 px texture -> ~563 px reach
const SPILL_SCALE := 1.85     # ~205 px pool around the hull

var _cone: PointLight2D
var _spill: PointLight2D
var _scatter: PointLight2D
var _power := 1.0
var _reach := 1.0
var _t := 0.0


func _ready() -> void:
	_spill = PointLight2D.new()
	_spill.name = "LampSpill"
	_spill.texture = LightKit.radial()
	_spill.texture_scale = SPILL_SCALE
	_spill.color = Color(0.52, 0.76, 1.0)
	_spill.energy = SPILL_ENERGY
	_spill.shadow_enabled = false
	add_child(_spill)

	# Scattering: the water itself glows where the beam passes through it.
	# Wide, dim, and teal, because blue is what survives the water.
	_scatter = PointLight2D.new()
	_scatter.name = "LampScatter"
	_scatter.texture = LightKit.radial()
	_scatter.texture_scale = 3.6
	_scatter.color = Color(0.22, 0.68, 0.95)
	_scatter.energy = 0.0
	_scatter.shadow_enabled = false
	add_child(_scatter)

	_cone = PointLight2D.new()
	_cone.name = "LampCone"
	_cone.texture = LightKit.cone()
	_cone.texture_scale = CONE_SCALE
	_cone.color = Color(1.0, 0.96, 0.88)
	_cone.energy = CONE_ENERGY
	_cone.shadow_enabled = true
	_cone.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	_cone.shadow_filter_smooth = 2.5
	add_child(_cone)
	_apply_scale()


func _process(delta: float) -> void:
	_t += delta
	if _power <= 0.02:
		return
	# A tired cell flickers; a healthy one is steady. Subtle on purpose.
	var wear := clampf(1.0 - _power, 0.0, 1.0)
	if wear > 0.15:
		var flick := 1.0 + sin(_t * 21.0) * 0.05 * wear + sin(_t * 6.7) * 0.03 * wear
		_cone.energy = CONE_ENERGY * _power * flick
		_spill.energy = SPILL_ENERGY * _power * flick


## 0 = off, 1 = full. Drives both lights and the beam's reach.
func set_power(frac: float) -> void:
	var on := clampf(frac, 0.0, 1.0) > 0.02
	if on == (_power > 0.02) and absf(frac - _power) < 0.01:
		return
	_power = clampf(frac, 0.0, 1.0)
	_cone.enabled = on
	_spill.enabled = on
	_scatter.enabled = on
	_cone.energy = CONE_ENERGY * _power
	_spill.energy = SPILL_ENERGY * _power
	_apply_scale()


## Deeper water scatters more of the beam back at the camera.
func set_depth_factor(d: float) -> void:
	if _scatter == null:
		return
	_scatter.energy = (0.08 + clampf(d, 0.0, 1.0) * 0.30) * _power


## Lamplight upgrades widen the beam.
func set_reach(mult: float) -> void:
	_reach = clampf(mult, 0.6, 1.8)
	_apply_scale()


func _apply_scale() -> void:
	if _cone == null or _spill == null:
		return
	var grow := lerpf(0.65, 1.0, _power) * _reach
	_cone.texture_scale = CONE_SCALE * grow
	_spill.texture_scale = SPILL_SCALE * lerpf(0.8, 1.0, _power) * minf(_reach, 1.3)
