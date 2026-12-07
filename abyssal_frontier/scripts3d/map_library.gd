class_name MapLibrary
extends RefCounted
## Loads authored trench maps from res://assets/maps/sector_XX.json.
##
## Maps are produced by tools/maps/build_maps.py, which validates
## connectivity and renders a plan view. A missing or malformed map is not an
## error: the sector falls back to procedural generation.

const DIR := "res://assets/maps"


static func path_for(index: int) -> String:
	return "%s/sector_%02d.json" % [DIR, index + 1]


static func load_sector(index: int) -> Dictionary:
	var path := path_for(index)
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_warning("MapLibrary: bad JSON in " + path)
	return {}


static func has_sector(index: int) -> bool:
	return FileAccess.file_exists(path_for(index))
