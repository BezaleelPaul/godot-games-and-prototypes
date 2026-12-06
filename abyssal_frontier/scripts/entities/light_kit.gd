class_name LightKit
extends RefCounted
## Texture generation for the 2D lighting rig.
##
## Lights sample a texture for their shape, so these are generated once at
## runtime instead of shipping gradient PNGs that must be kept in sync with the
## lamp tuning. Both are white with an alpha falloff; PointLight2D tints them.

static var _radial_cache: Texture2D
static var _cone_cache: Texture2D


## Soft circular falloff: headlamp spill around the hull.
static func radial(size := 256) -> Texture2D:
	if _radial_cache != null:
		return _radial_cache
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	for y in size:
		for x in size:
			var u := (x + 0.5 - c) / c
			var v := (y + 0.5 - c) / c
			var r := sqrt(u * u + v * v)
			var a := pow(clampf(1.0 - r, 0.0, 1.0), 1.7)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_radial_cache = ImageTexture.create_from_image(img)
	return _radial_cache


## Lamp cone opening toward +X. Rotating the light node aims it.
static func cone(size := 256, half_angle_deg := 33.0, feather_deg := 15.0) -> Texture2D:
	if _cone_cache != null:
		return _cone_cache
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := size * 0.5
	var half := deg_to_rad(half_angle_deg)
	var feather := deg_to_rad(feather_deg)
	for y in size:
		for x in size:
			var u := (x + 0.5 - c) / c
			var v := (y + 0.5 - c) / c
			var r := sqrt(u * u + v * v)
			var a := 0.0
			if r > 0.0001 and r <= 1.0:
				var ang := absf(atan2(v, u))
				var edge := clampf((half + feather - ang) / feather, 0.0, 1.0)
				edge = edge * edge * (3.0 - 2.0 * edge)
				# Hot near the lens, falling off toward the end of the beam.
				var fall := pow(clampf(1.0 - r, 0.0, 1.0), 1.35)
				a = edge * fall
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_cone_cache = ImageTexture.create_from_image(img)
	return _cone_cache
