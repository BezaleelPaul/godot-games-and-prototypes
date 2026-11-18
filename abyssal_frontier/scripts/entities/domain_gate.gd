class_name DomainGate
extends Node2D
## Genshin-style domain altar. Interact to begin a sealed guardian trial.

var world = null
var domain_name := "DOMAIN"
var element := Color(0.45, 1.0, 0.9)
var cleared := false
var active := false
var arena_radius := 900.0
var _time := 0.0


func _ready() -> void:
	z_index = 2
	_time = randf() * 8.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 1.6)
	var col := Color(0.45, 1.0, 0.65) if cleared else element
	# Outer arena ring.
	draw_arc(Vector2.ZERO, 120.0, 0, TAU, 48, Color(col.r, col.g, col.b, 0.10 + pulse * 0.06), 2.0, true)
	draw_arc(Vector2.ZERO, 150.0, _time * 0.3, _time * 0.3 + TAU * 0.75, 48, Color(col.r, col.g, col.b, 0.16), 1.5, true)
	# Rune ticks.
	for i in 12:
		var ang := _time * 0.18 + i * TAU / 12.0
		var p := Vector2(cos(ang), sin(ang)) * 135.0
		draw_line(p, p + Vector2(cos(ang), sin(ang)) * 10.0, Color(col.r, col.g, col.b, 0.35), 2.0)
	# Dais.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-52, 24), Vector2(-36, 4), Vector2(36, 4), Vector2(52, 24),
	]), Color(0.08, 0.12, 0.14))
	draw_line(Vector2(-52, 24), Vector2(52, 24), Color(col.r, col.g, col.b, 0.5), 2.0)
	# Obelisk.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-16, 4), Vector2(-9, -70), Vector2(0, -86), Vector2(9, -70), Vector2(16, 4),
	]), Color(0.12, 0.20, 0.22))
	draw_line(Vector2(0, -84), Vector2(0, 2), Color(col.r, col.g, col.b, 0.45 + pulse * 0.25), 2.0)
	# Hovering shard / seal.
	var hover := Vector2(0, -104 + sin(_time * 1.4) * 5.0)
	draw_circle(hover, 26.0 + pulse * 6.0, Color(col.r, col.g, col.b, 0.05 + pulse * 0.05))
	draw_colored_polygon(PackedVector2Array([
		hover + Vector2(0, -12), hover + Vector2(9, 0), hover + Vector2(0, 12), hover + Vector2(-9, 0),
	]), Color(col.r, col.g, col.b, 0.75))
	# Label.
	var label := "CLEARED" if cleared else domain_name
	draw_string(UI.BODY_BOLD, Vector2(-110, -138), label, HORIZONTAL_ALIGNMENT_CENTER, 220, 13, Color(0.82, 0.96, 0.96))
	if not cleared and not active:
		draw_string(UI.BODY_BOLD, Vector2(-110, -122), "E // ENTER DOMAIN", HORIZONTAL_ALIGNMENT_CENTER, 220, 10, Color(col.r, col.g, col.b, 0.85))
