class_name HudVignette
extends Control
## Baked screen vignette plus lightweight damage / low-oxygen feedback.

const TEX := preload("res://assets/textures/vignette.png")

var player: Player = null
var _time := 0.0
var _damage := 0.0
var _bg: TextureRect


func _ready() -> void:
	UI.anchor_full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = TextureRect.new()
	_bg.texture = TEX
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.show_behind_parent = true
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.anchor_full(_bg)
	add_child(_bg)
	set_process(true)


func flash(amount := 1.0) -> void:
	_damage = maxf(_damage, amount)


func _process(delta: float) -> void:
	_time += delta
	_damage = maxf(0.0, _damage - delta * 1.8)
	queue_redraw()


func _draw() -> void:
	var s := size
	if _damage > 0.0:
		draw_rect(Rect2(Vector2.ZERO, s), Color(1.0, 0.12, 0.10, 0.16 * _damage))
	if player and player.alive and player.hull / player.max_hull < 0.3:
		var pulse := 0.5 + 0.5 * sin(_time * 5.0)
		draw_rect(Rect2(0, 0, s.x, 3), Color(1.0, 0.2, 0.15, 0.15 + pulse * 0.2))
		draw_rect(Rect2(0, s.y - 3, s.x, 3), Color(1.0, 0.2, 0.15, 0.15 + pulse * 0.2))
	if player and player.alive and player.o2 < 20.0:
		var pulse2 := 0.5 + 0.5 * sin(_time * 6.5)
		draw_rect(Rect2(0, 0, s.x, 5), Color(1.0, 0.25, 0.15, 0.10 + pulse2 * 0.18))
		draw_rect(Rect2(0, s.y - 5, s.x, 5), Color(1.0, 0.25, 0.15, 0.10 + pulse2 * 0.18))
