class_name DoomSprite
extends Sprite2D
## Doom-style directional sprite.
##
## The sheet is a grid: one row per facing angle, one column per animation
## frame. The node never rotates. The row is picked from the world facing
## direction, exactly like the pre-rendered monsters in Doom, so a flat side
## view stops spinning like a cardboard cutout.
##
## Row 0 faces +X (screen right) and rows advance clockwise, which makes the
## row index simply the facing angle divided by TAU / rows.

var columns := 4
var rows := 8

var _row := 0
var _clock := 0.0
var _facing := Vector2.RIGHT


func setup(p_columns: int, p_rows: int = 8) -> void:
	columns = maxi(1, p_columns)
	rows = maxi(1, p_rows)
	hframes = columns
	vframes = rows
	frame = 0


## Pick the row for a world-space facing direction.
func face(direction: Vector2) -> void:
	if direction.length_squared() < 0.000001:
		return
	_facing = direction.normalized()
	var step := TAU / float(rows)
	var angle := _facing.angle()
	var target := int(fposmod(roundf(angle / step), float(rows)))
	if target == _row:
		return
	# Hysteresis: only switch once the facing is clearly inside the new sector.
	# Without it a diagonal drift flickers between two rows every frame.
	if absf(wrapf(angle - float(_row) * step, -PI, PI)) > step * 0.60:
		_row = target


## Advance the swim cycle. Called every frame by the owning entity.
func tick(delta: float, fps: float = 6.0) -> void:
	_clock += delta
	var col := int(_clock * fps) % columns
	frame = _row * columns + col


func current_row() -> int:
	return _row
