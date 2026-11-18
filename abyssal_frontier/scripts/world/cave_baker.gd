class_name CaveBaker
extends RefCounted
## Bakes the whole trench into one low-memory pixel-art texture.
##
## This is the core performance optimisation: the old renderer submitted tens of
## thousands of draw commands per frame. The baked map costs one draw call, and
## the pixel-art tile pack keeps it crisp when scaled.

const TILE := 16
const MARGIN := 8
const SCALE := 3.0
const CHUNK_CELLS := 16
const ATLAS_COLS := 16

var rng := RandomNumberGenerator.new()

var _atlas: Image
var _decor: Image
var _patch_dark: Image
var _patch_light: Image


func bake(gen: LevelGenerator, info: Dictionary) -> Node2D:
	var t0 := Time.get_ticks_msec()
	var atlas_tex: Texture2D = load("res://assets/textures/cave_tiles.png")
	var decor_tex: Texture2D = load("res://assets/textures/decor.png")
	var patch_dark_tex: Texture2D = load("res://assets/textures/patch_dark.png")
	var patch_light_tex: Texture2D = load("res://assets/textures/patch_light.png")
	if atlas_tex == null or decor_tex == null or patch_dark_tex == null or patch_light_tex == null:
		push_error("Cave texture pack missing")
		return null
	_atlas = atlas_tex.get_image()
	_decor = decor_tex.get_image()
	_patch_dark = patch_dark_tex.get_image()
	_patch_light = patch_light_tex.get_image()
	_atlas.convert(Image.FORMAT_RGBA8)
	_decor.convert(Image.FORMAT_RGBA8)
	_patch_dark.convert(Image.FORMAT_RGBA8)
	_patch_light.convert(Image.FORMAT_RGBA8)
	rng.seed = int(gen.sector) * 7919 + int(gen.width) * 31 + int(gen.height) * 17 + 991

	var img_w := (gen.width + MARGIN * 2) * TILE
	var img_h := (gen.height + MARGIN * 2) * TILE
	var img := Image.create(img_w, img_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.026, 0.066, 0.082, 1.0))

	# Paint every grid cell from the tile atlas.
	for y in gen.height:
		for x in gen.width:
			var px := (x + MARGIN) * TILE
			var py := (y + MARGIN) * TILE
			var variant := (x * 7 + y * 13 + gen.sector * 3) % 8
			if gen.is_wall(x, y):
				var mask := 0
				if gen.is_floor(x, y - 1): mask |= 1
				if gen.is_floor(x + 1, y): mask |= 2
				if gen.is_floor(x, y + 1): mask |= 4
				if gen.is_floor(x - 1, y): mask |= 8
				img.blit_rect(_atlas, Rect2i(mask * TILE, variant * TILE, TILE, TILE), Vector2i(px, py))
			else:
				var fmask := 0
				if gen.is_wall(x, y - 1): fmask |= 1
				if gen.is_wall(x + 1, y): fmask |= 2
				if gen.is_wall(x, y + 1): fmask |= 4
				if gen.is_wall(x - 1, y): fmask |= 8
				img.blit_rect(_atlas, Rect2i(fmask * TILE, (8 + variant) * TILE, TILE, TILE), Vector2i(px, py))

	_bake_patches(img)
	_bake_flora(gen, info, img)
	_bake_lava(gen, img)

	# Split into small chunks so 2D lights only shade what is on screen.
	# A single map-sized sprite forces the GL compatibility light pass to
	# process the entire texture, which tanks integrated GPUs.
	var root := Node2D.new()
	root.name = "BakedTrench"
	root.z_index = -10
	var chunk := CHUNK_CELLS * TILE
	var offset := -MARGIN * TILE
	for cy in range(0, img_h, chunk):
		for cx in range(0, img_w, chunk):
			var cw := mini(chunk, img_w - cx)
			var ch := mini(chunk, img_h - cy)
			if cw <= 0 or ch <= 0:
				continue
			var tex := ImageTexture.create_from_image(img.get_region(Rect2i(cx, cy, cw, ch)))
			var sprite := Sprite2D.new()
			sprite.texture = tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.centered = false
			sprite.scale = Vector2(SCALE, SCALE)
			sprite.position = Vector2((cx + offset) * SCALE, (cy + offset) * SCALE)
			root.add_child(sprite)
	if OS.is_debug_build() and "--fpslog" in OS.get_cmdline_user_args():
		print("Cave baked %d cells in %d ms (%d chunks)" % [gen.width * gen.height, Time.get_ticks_msec() - t0, root.get_child_count()])
	return root


func _bake_patches(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for i in 34:
		var dst := Vector2i(rng.randi_range(-40, w - 88), rng.randi_range(-40, h - 88))
		img.blend_rect(_patch_dark, Rect2i(0, 0, 128, 128), dst)
	for i in 18:
		var dst2 := Vector2i(rng.randi_range(-40, w - 88), rng.randi_range(-40, h - 88))
		img.blend_rect(_patch_light, Rect2i(0, 0, 128, 128), dst2)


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
				_blit_decor(img, kind, cell_px + rng.randi_range(-5, 7), cell_py + rng.randi_range(-10, 4))
				_blit_glow(img, cell_px + 8, cell_py - 2, kind)
				continue
			# Sparse floor debris.
			if roll < 0.022 * flora_density:
				var debris: int = [10, 11, 14, 15][rng.randi_range(0, 3)]
				_blit_decor(img, debris, cell_px - 4, cell_py + 4)
			elif roll < 0.030 * flora_density:
				_blit_decor(img, 8, cell_px - 4, cell_py + 2)  # bones
			elif roll < 0.037 * flora_density:
				_blit_decor(img, 9, cell_px - 4, cell_py + 2)  # lava crack
			# A few clusters of eggs near vents.
			if gen.is_wall(x + 1, y) and gen.is_wall(x, y + 1) and rng.randf() < 0.010:
				_blit_decor(img, 15, cell_px - 3, cell_py + 2)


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
				_blit_decor(img, 9, (x + MARGIN) * TILE - 4, (y + MARGIN) * TILE + 2)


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
	var src := Rect2i((index % 8) * 32, (index / 8) * 32, 32, 32)
	var cell := _decor.get_region(src)
	if rng.randf() < 0.42:
		cell.flip_x()
	if rng.randf() < 0.38:
		var s := 24 if rng.randf() < 0.5 else 28
		cell.resize(s, s, Image.INTERPOLATE_NEAREST)
	var cw := cell.get_width()
	var ch := cell.get_height()
	var dst := Vector2i(
		clampi(dx + (32 - cw) / 2, 0, img.get_width() - cw),
		clampi(dy + 32 - ch, 0, img.get_height() - ch)
	)
	img.blend_rect(cell, Rect2i(0, 0, cw, ch), dst)


func _blit_glow(img: Image, cx: int, cy: int, flora_kind: int) -> void:
	var glow_index := 12
	if flora_kind in [4, 5, 6, 17, 21, 23, 26]:
		glow_index = 13
	if rng.randf() < 0.70:
		return
	var src := Rect2i((glow_index % 8) * 32, (glow_index / 8) * 32, 32, 32)
	var dst := Vector2i(
		clampi(cx - 16, 0, img.get_width() - 32),
		clampi(cy - 16, 0, img.get_height() - 32)
	)
	img.blend_rect(_decor, src, dst)
