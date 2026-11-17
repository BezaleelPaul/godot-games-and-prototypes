class_name HudVignette
extends Control
## Dark edge treatment, damage flash and low-oxygen warning pulse.

var player: Player = null
var _time := 0.0
var _damage := 0.0


func _ready() -> void:
	UI.anchor_full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func flash(amount := 1.0) -> void:
	_damage = maxf(_damage, amount)


func _process(delta: float) -> void:
	_time += delta
	_damage = maxf(0.0, _damage - delta * 1.8)
	queue_redraw()


func _draw() -> void:
	var s := size
	var edge := Color(0.0, 0.004, 0.008, 0.30)
	for i in 14:
		var a := 0.35 - i * 0.022
		draw_rect(Rect2(0, 0, s.x, 6 + i * 9), Color(0.0, 0.004, 0.008, a))
		draw_rect(Rect2(0, s.y - (6 + i * 9), s.x, 6 + i * 9), Color(0.0, 0.004, 0.008, a))
		draw_rect(Rect2(0, 0, 6 + i * 9, s.y), Color(0.0, 0.004, 0.008, a * 0.8))
		draw_rect(Rect2(s.x - (6 + i * 9), 0, 6 + i * 9, s.y), Color(0.0, 0.004, 0.008, a * 0.8))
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
