class_name CaveBaker
extends RefCounted
## Bakes the whole trench into one low-memory pixel-art texture.
##
## This is the core performance optimisation: the old renderer submitted tens of
## thousands of draw commands per frame. The baked map costs one draw call, and
## the pixel-art tile pack keeps it crisp when scaled.

const TILE := 48
const MARGIN := 8
const SCALE := 1.0
const CHUNK_CELLS := 16
const ATLAS_COLS := 16
# Decor art is still 32 px tiles; scale it with the tile size.
const DECOR_CELL := 96
const DECOR_SCALE := 1
# Field texels per cell. 1 blurs each wall over a whole cell; 4 keeps
# the boundary crisp enough to read as rock.
const FIELD_SCALE := 8

var rng := RandomNumberGenerator.new()

var _atlas: Image
var _decor: Image
var _patch_dark: Image
var _patch_light: Image


func bake(gen: LevelGenerator, info: Dictionary) -> Node2D:
	var t0 := Time.get_ticks_msec()
	var decor_tex: Texture2D = load("res://assets/textures/decor.png")
	var detail_tex: Texture2D = load("res://assets/textures/rock_detail.png")
	if decor_tex == null or detail_tex == null:
		push_error("Cave texture pack missing")
		return null
	_decor = decor_tex.get_image()
	_decor.convert(Image.FORMAT_RGBA8)
	_decor.resize(_decor.get_width() * DECOR_SCALE, _decor.get_height() * DECOR_SCALE,
		Image.INTERPOLATE_NEAREST)
	rng.seed = int(gen.sector) * 7919 + int(gen.width) * 31 + int(gen.height) * 17 + 991

	var fw := gen.width + MARGIN * 2
	var fh := gen.height + MARGIN * 2

	# Occupancy field: one texel per cell, 1 = rock, 0 = water. The shader
	# turns this into a curved boundary, which is what removes the staircase.
	var field_img := Image.create(fw, fh, false, Image.FORMAT_R8)
	field_img.fill(Color(1, 0, 0, 1))
	for y in gen.height:
		for x in gen.width:
			if gen.is_floor(x, y):
				field_img.set_pixel(x + MARGIN, y + MARGIN, Color(0, 0, 0, 1))
	# Upsample with bilinear filtering: the boundary becomes a narrow gradient
	# that the shader can threshold into a crisp, wavy edge.
	field_img.resize(fw * FIELD_SCALE, fh * FIELD_SCALE, Image.INTERPOLATE_BILINEAR)

	# Props layer: transparent, decor and lava only.
	var img := Image.create(fw * TILE, fh * TILE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_bake_flora(gen, info, img)
	_bake_lava(gen, img)

	var root := Node2D.new()
	root.name = "BakedTrench"
	root.z_index = -10
	root.add_child(_build_field_layer(field_img, fw, fh, _rock_tint(info)))
	if OS.is_debug_build() and "--fpslog" in OS.get_cmdline_user_args():
		print("field shaded in %d ms" % (Time.get_ticks_msec() - t0))
	root.add_child(_build_props_layer(img))

	if OS.is_debug_build() and "--fpslog" in OS.get_cmdline_user_args():
		print("Cave baked %d cells in %d ms (%d chunks)" % [
			gen.width * gen.height, Time.get_ticks_msec() - t0, root.get_child_count()])
	return root


## The rock itself.
##
## The shading is computed once into an RGBA image and drawn as a plain sprite.
## A per-pixel shader doing the same thing cost ~20 FPS on this GPU; baking it
## costs ~80 ms once per sector and nothing per frame.
func _build_field_layer(field_img: Image, fw: int, fh: int, rock_tint: Color) -> Node2D:
	var layer := Node2D.new()
	layer.name = "Field"
	var px_w := fw * FIELD_SCALE
	var px_h := fh * FIELD_SCALE

	var rock: Image = load("res://assets/textures/rock_detail.png").get_image()
	rock.convert(Image.FORMAT_RGBA8)
	var rw := rock.get_width()
	var rh := rock.get_height()
	var rdata := rock.get_data()

	var fdata := field_img.get_data()
	var out := PackedByteArray()
	out.resize(px_w * px_h * 4)

	for y in px_h:
		for x in px_w:
			var i := y * px_w + x
			var wall := float(fdata[i]) / 255.0

			# Rock albedo, sampled at a fixed world scale.
			var rx := int(float(x) * 0.45) % rw
			var ry := int(float(y) * 0.45) % rh
			var ri := (ry * rw + rx) * 4
			# Biome hue: crystal hollows should not be the same teal as the
			# shelf. The sector's water colour drives the rock.
			var rr := float(rdata[ri]) * rock_tint.r
			var rg := float(rdata[ri + 1]) * rock_tint.g
			var rb := float(rdata[ri + 2]) * rock_tint.b

			var m := smoothstep(0.465, 0.535, wall)
			var fr := 2.55
			var wr := 1.05
			var cr := lerpf(rr * fr, rr * wr, m)
			var cg := lerpf(rg * fr, rg * wr, m)
			var cb := lerpf(rb * fr, rb * wr, m)

			# Ledge on the wall side.
			var e := smoothstep(0.49, 0.57, wall) * (1.0 - smoothstep(0.59, 0.72, wall))
			cr += 0.22 * 255.0 * e
			cg += 0.40 * 255.0 * e
			cb += 0.44 * 255.0 * e

			# Shadow pooling on the floor side.
			var sh := smoothstep(0.33, 0.43, wall) * (1.0 - smoothstep(0.44, 0.495, wall))
			var k := 1.0 - 0.30 * sh
			k *= 0.86 + 0.22 * (rg / 255.0)

			var o := i * 4
			out[o] = int(clampf(cr * k, 0.0, 255.0))
			out[o + 1] = int(clampf(cg * k, 0.0, 255.0))
			out[o + 2] = int(clampf(cb * k, 0.0, 255.0))
			out[o + 3] = 255

	var shaded := Image.create_from_data(px_w, px_h, false, Image.FORMAT_RGBA8, out)

	var world_texel := float(TILE) * SCALE / float(FIELD_SCALE)
	var step := CHUNK_CELLS * FIELD_SCALE
	for cy in range(0, px_h, step):
		for cx in range(0, px_w, step):
			var cw := mini(step, px_w - cx)
			var ch := mini(step, px_h - cy)
			if cw <= 0 or ch <= 0:
				continue
			var tex := ImageTexture.create_from_image(shaded.get_region(Rect2i(cx, cy, cw, ch)))
			var sprite := Sprite2D.new()
			sprite.texture = tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			sprite.centered = false
			sprite.scale = Vector2(world_texel, world_texel)
			sprite.position = Vector2((cx - MARGIN * FIELD_SCALE) * world_texel,
				(cy - MARGIN * FIELD_SCALE) * world_texel)
			layer.add_child(sprite)
	return layer


## Rock hue for a biome, derived from its water colour and softened toward
## neutral so the stone still reads as stone.
func _rock_tint(info: Dictionary) -> Color:
	var water: Color = info.get("water", Color(0.02, 0.09, 0.13))
	var mx := maxf(water.r, maxf(water.g, water.b))
	if mx <= 0.0001:
		return Color.WHITE
	var hue := Color(water.r / mx, water.g / mx, water.b / mx)
	return Color(
		lerpf(1.0, hue.r, 0.55),
		lerpf(1.0, hue.g, 0.55),
		lerpf(1.0, hue.b, 0.55)
	)


## Decor and lava, baked at tile resolution and drawn above the field.
func _build_props_layer(img: Image) -> Node2D:
	var layer := Node2D.new()
	layer.name = "Props"
	var chunk := CHUNK_CELLS * TILE
	var offset := -MARGIN * TILE
	for cy in range(0, img.get_height(), chunk):
		for cx in range(0, img.get_width(), chunk):
			var cw := mini(chunk, img.get_width() - cx)
			var ch := mini(chunk, img.get_height() - cy)
			if cw <= 0 or ch <= 0:
				continue
			var tex := ImageTexture.create_from_image(img.get_region(Rect2i(cx, cy, cw, ch)))
			var sprite := Sprite2D.new()
			sprite.texture = tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.centered = false
			sprite.scale = Vector2(SCALE, SCALE)
			sprite.position = Vector2((cx + offset) * SCALE, (cy + offset) * SCALE)
			layer.add_child(sprite)
	return layer


func _bake_patches(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for i in 34:
		var dst := Vector2i(rng.randi_range(-60, w - 300), rng.randi_range(-40, h - 88))
		img.blend_rect(_patch_dark, Rect2i(0, 0, 384, 384), dst)
	for i in 18:
		var dst2 := Vector2i(rng.randi_range(-60, w - 300), rng.randi_range(-40, h - 88))
		img.blend_rect(_patch_light, Rect2i(0, 0, 384, 384), dst2)


func _bake_flora(gen: LevelGenerator, info: Dictionary, img: Image) -> void:
	var flora_density: float = float(info.get("flora", 1.0))
	for y in gen.height:
		for x in gen.width:
			if not gen.is_floor(x, y):
				continue
			if Vector2(x, y).distance_to(Vector2(gen.spawn)) < 5.5:
				continue
			var wall_neighbors := 0
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if gen.is_wall(x + d.x, y + d.y):
					wall_neighbors += 1
			var roll := rng.randf()
			var cell_px := (x + MARGIN) * TILE
			var cell_py := (y + MARGIN) * TILE

			# Wall-hugging growth — sparse, so the trench can breathe.
			if wall_neighbors > 0 and roll < 0.105 * flora_density:
				var kind := _pick_flora(String(gen.sector_data.get("biome", "trench")))
				_blit_decor(img, kind, cell_px + rng.randi_range(-15, 21), cell_py + rng.randi_range(-30, 12))
				_blit_glow(img, cell_px + 24, cell_py - 6, kind)
				continue
			# Sparse floor debris.
			if roll < 0.022 * flora_density:
				var debris: int = [10, 11, 14, 15][rng.randi_range(0, 3)]
				_blit_decor(img, debris, cell_px - 12, cell_py + 12)
			elif roll < 0.030 * flora_density:
				_blit_decor(img, 8, cell_px - 12, cell_py + 6)  # bones
			elif roll < 0.037 * flora_density:
				_blit_decor(img, 9, cell_px - 12, cell_py + 6)  # lava crack
			# A few clusters of eggs near vents.
			if gen.is_wall(x + 1, y) and gen.is_wall(x, y + 1) and rng.randf() < 0.010:
				_blit_decor(img, 15, cell_px - 9, cell_py + 6)


func _bake_lava(gen: LevelGenerator, img: Image) -> void:
	var biome := String(gen.sector_data.get("biome", "trench"))
	if biome != "rift" and biome != "core" and biome != "river":
		return
	var chance := 0.030 if biome == "core" else (0.014 if biome == "rift" else 0.006)
	for y in gen.height:
		for x in gen.width:
			if not gen.is_floor(x, y):
				continue
			if rng.randf() < chance:
				_blit_decor(img, 9, (x + MARGIN) * TILE - 12, (y + MARGIN) * TILE + 6)


func _pick_flora(biome: String) -> int:
	var roll := rng.randf()
	match biome:
		"shelf":
			return 0 if roll < 0.4 else (16 if roll < 0.58 else (17 if roll < 0.72 else (20 if roll < 0.86 else 22)))
		"kelp":
			return 0 if roll < 0.22 else (1 if roll < 0.38 else (19 if roll < 0.56 else (22 if roll < 0.74 else (16 if roll < 0.88 else 27))))
		"reef":
			return 4 if roll < 0.24 else (5 if roll < 0.42 else (17 if roll < 0.58 else (18 if roll < 0.72 else (23 if roll < 0.86 else 26))))
		"trench":
			return 2 if roll < 0.28 else (3 if roll < 0.46 else (7 if roll < 0.6 else (20 if roll < 0.74 else (24 if roll < 0.88 else 10))))
		"rift":
			return 7 if roll < 0.3 else (10 if roll < 0.48 else (23 if roll < 0.64 else (26 if roll < 0.8 else 2)))
		"river":
			return 11 if roll < 0.26 else (20 if roll < 0.44 else (21 if roll < 0.6 else (22 if roll < 0.76 else (24 if roll < 0.9 else 29))))
		"void":
			return 3 if roll < 0.3 else (6 if roll < 0.5 else (18 if roll < 0.66 else (27 if roll < 0.82 else 31)))
		"crystal":
			return 3 if roll < 0.26 else (6 if roll < 0.44 else (21 if roll < 0.6 else (26 if roll < 0.76 else (30 if roll < 0.9 else 5))))
		"core":
			return 6 if roll < 0.34 else (9 if roll < 0.5 else (23 if roll < 0.66 else (26 if roll < 0.82 else 3)))
		"open":
			var pool := [0, 1, 4, 5, 6, 11, 16, 17, 18, 19, 20, 21, 22, 23, 24, 26, 27, 29, 30, 31]
			return pool[rng.randi_range(0, pool.size() - 1)]
		_:
			return 0 if roll < 0.35 else (2 if roll < 0.6 else (5 if roll < 0.8 else 6))


func _blit_decor(img: Image, index: int, dx: int, dy: int) -> void:
	# Same prop, different face: random mirroring and a small size variation.
	var src := Rect2i((index % 8) * DECOR_CELL, (index / 8) * DECOR_CELL, DECOR_CELL, DECOR_CELL)
	var cell := _decor.get_region(src)
	if rng.randf() < 0.42:
		cell.flip_x()
	if rng.randf() < 0.38:
		var s := DECOR_CELL * 3 / 4 if rng.randf() < 0.5 else DECOR_CELL * 7 / 8
		cell.resize(s, s, Image.INTERPOLATE_NEAREST)
	var cw := cell.get_width()
	var ch := cell.get_height()
	var dst := Vector2i(
		clampi(dx + (DECOR_CELL - cw) / 2, 0, img.get_width() - cw),
		clampi(dy + 32 - ch, 0, img.get_height() - ch)
	)
	img.blend_rect(cell, Rect2i(0, 0, cw, ch), dst)


func _blit_glow(img: Image, cx: int, cy: int, flora_kind: int) -> void:
	var glow_index := 12
	if flora_kind in [4, 5, 6, 17, 21, 23, 26]:
		glow_index = 13
	if rng.randf() < 0.70:
		return
	var src := Rect2i((glow_index % 8) * DECOR_CELL, (glow_index / 8) * DECOR_CELL, DECOR_CELL, DECOR_CELL)
	var dst := Vector2i(
		clampi(cx - DECOR_CELL / 2, 0, img.get_width() - DECOR_CELL),
		clampi(cy - DECOR_CELL / 2, 0, img.get_height() - DECOR_CELL)
	)
	img.blend_rect(_decor, src, dst)
