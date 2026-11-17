class_name Reticle
extends Control
## Custom torpedo reticle for mouse and gamepad aiming.

var world = null


func _ready() -> void:
	UI.anchor_full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null or world.player == null or not world.player.alive:
		return
	var player: Player = world.player
	var xform := get_viewport().get_canvas_transform()
	var sp := xform * player.aim_world
	var ready := player.fire_cooldown <= 0.0 and player.battery >= 4.0
	var col := Color(0.55, 1.0, 0.95, 0.8) if ready else Color(0.55, 0.68, 0.70, 0.45)
	draw_circle(sp, 9.0, Color(col.r, col.g, col.b, 0.08))
	draw_arc(sp, 9.0, 0.0, TAU, 24, col, 1.2, true)
	draw_circle(sp, 1.6, Color(col.r, col.g, col.b, 0.9))
	for i in 4:
		var ang := i * TAU / 4.0
		var a := sp + Vector2(cos(ang), sin(ang)) * 11.0
		var b := sp + Vector2(cos(ang), sin(ang)) * 16.0
		draw_line(a, b, col, 1.2)
	# Cooldown arc.
	if player.fire_cooldown > 0.0:
		var f := 1.0 - player.fire_cooldown / 0.44
		draw_arc(sp, 14.0, -PI * 0.5, -PI * 0.5 + TAU * f, 24, Color(1.0, 0.7, 0.3, 0.65), 2.0, true)
	if player.battery < 4.0:
		draw_string(UI.BODY_BOLD, sp + Vector2(-28, 30), "NO POWER", HORIZONTAL_ALIGNMENT_CENTER, 56, 11, UI.AMBER)
