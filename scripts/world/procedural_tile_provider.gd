class_name ProceduralTileProvider
extends RefCounted
## ZERO MERCY deterministic runtime tile provider.
## Loads committed fictional cyberpunk descriptors where available and generates
## deterministic procedural fallback data for all other global grid cells.
## Real OSM/DEM is supplied separately by RegionStreamer.
##
## Global grid: 3600 x 1800 cells at 0.1 degrees; row-major tile IDs.

const GRID_COLUMNS: int = 3600
const GRID_ROWS: int = 1800
const TILE_COUNT: int = GRID_COLUMNS * GRID_ROWS
const TILE_DEGREES: float = 0.1
const BATCH_SIZE: int = 256
const ARCHIVE_OUTPUT_LIMIT := 67108864
const JSONL_SOURCE_DIRS := ["res://data/procedural_tiles", "res://data/generated_batches_restart_000_099", "res://data/generated_batches_restart_100_299", "res://data/generated_batches_100_299", "res://data/generated_batches_300_399", "res://data/generated_batches_400_499", "res://data/generated_batches_500_599", "res://data/generated_batches_600_699", "res://data/generated_batches_700_799", "res://data/generated_batches_800_999", "res://data/generated_batches_1000_1199"]
static var _cached_batch_index: int = -1
static var _cached_batch_tiles: Dictionary = {}
static var _cached_jsonl_path := ""
static var _cached_jsonl_tiles: Dictionary = {}
static var _jsonl_shards: Array[Dictionary] = []
static var _jsonl_catalog_built := false
static var _land_mask := PackedByteArray()
static var _land_mask_loaded := false


static func get_tile(tile_id: int, height_samples: int = 5) -> Dictionary:
	if tile_id < 0 or tile_id >= TILE_COUNT:
		push_error("Tile ID outside global grid: %d" % tile_id)
		return {}
	if height_samples < 2 or height_samples > 17:
		push_error("height_samples must be between 2 and 17")
		return {}

	var archived: Dictionary = _load_archived_tile(tile_id)
	if not archived.is_empty():
		return _normalise_archived_tile(archived, height_samples)

	var x: int = tile_id % GRID_COLUMNS
	var y: int = int(tile_id / GRID_COLUMNS)
	var west: float = -180.0 + float(x) * TILE_DEGREES
	var south: float = -90.0 + float(y) * TILE_DEGREES
	var rng := RandomNumberGenerator.new()
	rng.seed = _tile_seed(tile_id)
	var is_land := _is_land(tile_id)

	var heights: Array = []
	for row in range(height_samples):
		var lat: float = south + (float(row) + 0.5) * TILE_DEGREES / float(height_samples)
		var line: Array = []
		for col in range(height_samples):
			var lon: float = west + (float(col) + 0.5) * TILE_DEGREES / float(height_samples)
			var elevation := _synthetic_height(lat, lon)
			if not is_land:
				elevation = -int(900.0 + absf(sin(deg_to_rad(lon * 2.1 + lat * 1.3))) * 3600.0)
			line.append(elevation)
		heights.append(line)

	var roads: Array = []
	var road_count: int = rng.randi_range(2, 7) if is_land else 0
	var road_types: Array[String] = ["avenue", "street", "service"]
	var axes: Array[String] = ["north_south", "east_west", "diagonal"]
	for _i in range(road_count):
		roads.append({
			"seed": rng.randi(),
			"type": road_types[rng.randi_range(0, road_types.size() - 1)],
			"axis": axes[rng.randi_range(0, axes.size() - 1)]
		})

	var buildings: Array = []
	var building_count: int = rng.randi_range(14, 32) if is_land else 0
	var styles: Array[String] = ["industrial", "residential", "neon_tower", "market", "arcology"]
	var floor_choices: Array[int] = [1, 2, 4, 8, 16, 30, 55]
	var floor_weights: Array[int] = [8, 12, 20, 24, 20, 12, 4]
	for _j in range(building_count):
		buildings.append({
			"seed": rng.randi(),
			"u": snappedf(rng.randf(), 0.00001),
			"v": snappedf(rng.randf(), 0.00001),
			"floors": _weighted_floor_choice(rng, floor_choices, floor_weights),
			"style": styles[rng.randi_range(0, styles.size() - 1)]
		})

	return {
		"tile_id": tile_id,
		"grid_x": x,
		"grid_y": y,
		"bounds_wsen": [west, south, west + TILE_DEGREES, south + TILE_DEGREES],
		"source": "ZERO_MERCY_PROCEDURAL_CYBERPUNK_RUNTIME",
		"is_real_osm": false,
		"is_measured_dem": false,
		"is_land": is_land,
		"biome": "cyberpunk_urban" if is_land else "ocean",
		"density": rng.randf_range(0.62, 0.98) if is_land else 0.0,
		"terrain": {"units": "synthetic_gameplay_metres", "samples": heights},
		"roads": roads,
		"building_seeds": buildings
	}


static func _load_archived_tile(tile_id: int) -> Dictionary:
	var jsonl_tile := _load_jsonl_tile(tile_id)
	if not jsonl_tile.is_empty():
		return jsonl_tile
	var batch_index := int(tile_id / BATCH_SIZE)
	if batch_index < 1200 or batch_index > 2399:
		return {}
	if batch_index != _cached_batch_index:
		_cached_batch_tiles.clear()
		var folder := "generated_batches_1200_1599" if batch_index < 1600 else ("generated_batches_1600_1999" if batch_index < 2000 else "generated_batches_2000_2399")
		var path := "res://data/%s/batch_%05d.json.gz" % [folder, batch_index]
		if not FileAccess.file_exists(path):
			_cached_batch_index = -1
			return {}
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			_cached_batch_index = -1
			return {}
		var compressed := file.get_buffer(file.get_length())
		var decoded := compressed.decompress_dynamic(ARCHIVE_OUTPUT_LIMIT, FileAccess.COMPRESSION_GZIP)
		if decoded.is_empty():
			push_warning("ZERO MERCY: unable to decompress tile archive " + path)
			_cached_batch_index = -1
			return {}
		var payload: Variant = JSON.parse_string(decoded.get_string_from_utf8())
		if typeof(payload) != TYPE_DICTIONARY or not payload.has("tiles"):
			push_warning("ZERO MERCY: invalid tile archive " + path)
			_cached_batch_index = -1
			return {}
		for item in payload["tiles"]:
			if typeof(item) == TYPE_DICTIONARY:
				_cached_batch_tiles[int(item.get("tile_id", -1))] = item
		_cached_batch_index = batch_index
	return _cached_batch_tiles.get(tile_id, {})


static func _load_jsonl_tile(tile_id: int) -> Dictionary:
	_build_jsonl_catalog()
	for shard in _jsonl_shards:
		if tile_id < int(shard["start"]) or tile_id > int(shard["end"]):
			continue
		var start_id := int(shard["start"])
		var shard_path := str(shard["path"])
		if _cached_jsonl_path != shard_path:
			_cached_jsonl_tiles.clear()
			var file := FileAccess.open(shard_path, FileAccess.READ)
			if file == null:
				continue
			while not file.eof_reached():
				var line := file.get_line()
				if line.strip_edges().is_empty():
					continue
				var parsed: Variant = JSON.parse_string(line)
				if typeof(parsed) == TYPE_DICTIONARY:
					var parsed_id := int(parsed.get("tile_id", -1))
					if parsed_id >= start_id and parsed_id <= int(shard["end"]):
						_cached_jsonl_tiles[parsed_id] = parsed
			_cached_jsonl_path = shard_path
		if _cached_jsonl_tiles.has(tile_id):
			return _cached_jsonl_tiles[tile_id]
	return {}


static func _build_jsonl_catalog() -> void:
	if _jsonl_catalog_built:
		return
	_jsonl_catalog_built = true
	for folder in JSONL_SOURCE_DIRS:
		var directory := DirAccess.open(folder)
		if directory == null:
			continue
		for filename in directory.get_files():
			if not filename.begins_with("tiles_") or not filename.ends_with(".jsonl"):
				continue
			var parts := filename.trim_suffix(".jsonl").split("_")
			if parts.size() != 3:
				continue
			_jsonl_shards.append({"start": int(parts[1]), "end": int(parts[2]), "path": folder.path_join(filename)})
	_jsonl_shards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["start"]) == int(b["start"]):
			return int(a["end"]) < int(b["end"])
		return int(a["start"]) < int(b["start"])
	)


static func _is_land(tile_id: int) -> bool:
	if not _land_mask_loaded:
		_land_mask_loaded = true
		var mask_path := "res://data/world/fast_global_land_mask.bin"
		if FileAccess.file_exists(mask_path):
			var file := FileAccess.open(mask_path, FileAccess.READ)
			if file != null:
				_land_mask = file.get_buffer(file.get_length())
	if _land_mask.size() < 810000:
		return true
	var byte_index := int(tile_id / 8)
	return (_land_mask[byte_index] & (1 << (tile_id % 8))) != 0

static func _normalise_archived_tile(source: Dictionary, height_samples: int) -> Dictionary:
	var tile_id := int(source.get("tile_id", -1))
	var x := tile_id % GRID_COLUMNS
	var y := int(tile_id / GRID_COLUMNS)
	var west := -180.0 + float(x) * TILE_DEGREES
	var south := -90.0 + float(y) * TILE_DEGREES
	var bounds: Array = [west, south, west + TILE_DEGREES, south + TILE_DEGREES]
	var is_land := _is_land(tile_id)
	var heights: Array = []
	for row in range(height_samples):
		var line: Array = []
		var lat := south + (float(row) + 0.5) * TILE_DEGREES / float(height_samples)
		for col in range(height_samples):
			var lon := west + (float(col) + 0.5) * TILE_DEGREES / float(height_samples)
			var elevation := _synthetic_height(lat, lon)
			if not is_land:
				elevation = -int(900.0 + absf(sin(deg_to_rad(lon * 2.1 + lat * 1.3))) * 3600.0)
			line.append(elevation)
		heights.append(line)
	var roads: Array = []
	var source_roads: Array = source.get("roads", [])
	for road in source_roads:
		roads.append({
			"seed": int(source.get("seed", tile_id)) + int(road.get("id", roads.size())),
			"type": str(road.get("kind", road.get("type", "street"))),
			"axis": str(road.get("axis", "north_south")),
			"lanes": int(road.get("lanes", 2)),
			"elevated": bool(road.get("elevated", false))
		})
	var buildings: Array = []
	var source_buildings: Array = source.get("buildings", source.get("building_seeds", []))
	for building in source_buildings:
		var footprint: Array = building.get("footprint_m", [building.get("width_m", 36.0), building.get("depth_m", 36.0)])
		buildings.append({
			"seed": int(building.get("seed", int(source.get("seed", tile_id)) + buildings.size() * 7919)),
			"u": float(building.get("u", 0.5)),
			"v": float(building.get("v", 0.5)),
			"floors": int(building.get("floors", 8)),
			"height_m": float(building.get("height_m", float(building.get("floors", 8)) * 3.6)),
			"width_m": float(footprint[0]) if footprint.size() > 0 else 36.0,
			"depth_m": float(footprint[1]) if footprint.size() > 1 else 36.0,
			"style": str(building.get("style", "arcology"))
		})
	return {
		"tile_id": tile_id,
		"grid_x": x,
		"grid_y": y,
		"bounds_wsen": bounds,
		"source": str(source.get("source", "ZERO_MERCY_FICTIONAL_GAME_DATA")),
		"is_real_osm": false,
		"is_measured_dem": false,
		"is_land": is_land,
		"biome": str(source.get("biome", "cyberpunk_urban" if is_land else "ocean")),
		"district": str(source.get("district", "high_density" if is_land else "open_water")),
		"density": float(source.get("density", 0.78 if is_land else 0.0)),
		"terrain": {"units": "synthetic_gameplay_heightfield", "samples": heights},
		"roads": roads if is_land else [],
		"building_seeds": buildings if is_land else [],
		"trees": source.get("trees", []),
		"street_props": source.get("street_props", [])
	}

static func get_batch(batch_index: int, height_samples: int = 5) -> Array[Dictionary]:
	if batch_index < 0 or batch_index >= ceili(float(TILE_COUNT) / float(BATCH_SIZE)):
		push_error("Batch index outside global grid: %d" % batch_index)
		return []
	var start_id: int = batch_index * BATCH_SIZE
	var end_id: int = mini(start_id + BATCH_SIZE, TILE_COUNT)
	var result: Array[Dictionary] = []
	for tile_id in range(start_id, end_id):
		result.append(get_tile(tile_id, height_samples))
	return result


static func _tile_seed(tile_id: int) -> int:
	# Keep seed positive and deterministic across game sessions.
	return int((tile_id + 1) * 2654435761) & 0x7fffffff


static func _synthetic_height(lat: float, lon: float) -> int:
	var a: float = sin(deg_to_rad(lon * 1.7 + lat * 0.6))
	var b: float = cos(deg_to_rad(lat * 2.3 - lon * 0.35))
	var c: float = sin(deg_to_rad((lon + lat) * 4.1))
	var broad: float = 900.0 * a * b + 420.0 * c
	var ridge: float = 650.0 * absf(sin(deg_to_rad(lon * 3.0 - lat * 1.4)))
	var polar: float = maxf(0.0, (absf(lat) - 72.0) * 18.0)
	return int(clampf(broad + ridge - polar - 150.0, -3500.0, 6200.0))


static func _weighted_floor_choice(rng: RandomNumberGenerator, choices: Array[int], weights: Array[int]) -> int:
	var total: int = 0
	for weight in weights:
		total += weight
	var roll: int = rng.randi_range(1, total)
	for index in range(choices.size()):
		roll -= weights[index]
		if roll <= 0:
			return choices[index]
	return choices.back()
