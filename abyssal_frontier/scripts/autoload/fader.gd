extends CanvasLayer
## Persistent scene-transition fader.

var _rect: ColorRect
var _busy := false


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rect = ColorRect.new()
	_rect.color = Color(0.004, 0.012, 0.018, 1.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_rect.position = Vector2.ZERO
	_rect.size = get_viewport().get_visible_rect().size
	add_child(_rect)
	get_viewport().size_changed.connect(_fit_rect)
	await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", 0.0, 0.7).set_ease(Tween.EASE_OUT)
	await tw.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _fit_rect() -> void:
	if _rect:
		_rect.position = Vector2.ZERO
		_rect.size = get_viewport().get_visible_rect().size


func go_to(path: String, fade_time := 0.35) -> void:
	if _busy:
		return
	_busy = true
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_rect, "color:a", 1.0, fade_time).set_ease(Tween.EASE_IN)
	await tw.finished
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("Failed to change scene to %s: %s" % [path, error_string(err)])
	await get_tree().process_frame
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_rect, "color:a", 0.0, 0.55).set_ease(Tween.EASE_OUT)
	await tw2.finished
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


func flash(color := Color(0.8, 0.95, 1.0, 0.55), duration := 0.4) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = Vector2.ZERO
	rect.size = get_viewport().get_visible_rect().size
	add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 0.0, duration)
	await tw.finished
	rect.queue_free()
