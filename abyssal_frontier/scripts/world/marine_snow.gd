class_name MarineSnow
extends Control
## Scrolling pixel-art marine snow. Two tiled layers = two draw calls.

const TEX := preload("res://assets/textures/snow.png")

var tint := Color(0.62, 0.92, 1.0)
var drift := Vector2.ZERO
var _time := 0.0
var _acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	size = get_viewport().get_visible_rect().size
	get_viewport().size_changed.connect(func(): size = get_viewport().get_visible_rect().size)
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	_acc += delta
	if _acc < 0.05:
		return
	_acc = 0.0
	queue_redraw()


func _draw() -> void:
	var s := size
	if s.x < 4.0:
		return
	var drift_wave := sin(_time * 0.12) * 22.0
	# Near layer.
	var off_y := fmod(_time * (18.0 + drift.y), 512.0)
	var off_x := fmod(_time * (5.0 + drift.x) + drift_wave, 512.0)
	draw_set_transform(Vector2(-off_x, -off_y))
	draw_texture_rect(TEX, Rect2(0, 0, s.x + 512.0, s.y + 512.0), true, Color(tint.r, tint.g, tint.b, 0.30))
	draw_set_transform(Vector2.ZERO)
