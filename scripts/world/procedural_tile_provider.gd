class_name ProceduralTileProvider
extends RefCounted
## ZERO MERCY deterministic runtime tile provider.
## Generates compact gameplay placeholders on demand; it does NOT contain real
## OpenStreetMap roads/buildings or measured DEM elevation data.
##
## Global grid: 3600 x 1800 cells at 0.1 degrees; row-major tile IDs.
## A tile is generated from its ID, so it is stable without storing millions
## of JSON files in the repository.

const GRID_COLUMNS: int = 3600
const GRID_ROWS: int = 1800
const TILE_COUNT: int = GRID_COLUMNS * GRID_ROWS
const TILE_DEGREES: float = 0.1
const BATCH_SIZE: int = 256


static func get_tile(tile_id: int, height_samples: int = 5) -> Dictionary:
	if tile_id < 0 or tile_id >= TILE_COUNT:
		push_error("Tile ID outside global grid: %d" % tile_id)
		return {}
	if height_samples < 2 or height_samples > 17:
		push_error("height_samples must be between 2 and 17")
		return {}

	var x: int = tile_id % GRID_COLUMNS
	var y: int = int(tile_id / GRID_COLUMNS)
	var west: float = -180.0 + float(x) * TILE_DEGREES
	var south: float = -90.0 + float(y) * TILE_DEGREES
	var rng := RandomNumberGenerator.new()
	rng.seed = _tile_seed(tile_id)

	var heights: Array = []
	for row in range(height_samples):
		var lat: float = south + (float(row) + 0.5) * TILE_DEGREES / float(height_samples)
		var line: Array = []
		for col in range(height_samples):
			var lon: float = west + (float(col) + 0.5) * TILE_DEGREES / float(height_samples)
			line.append(_synthetic_height(lat, lon))
		heights.append(line)

	var roads: Array = []
	var road_count: int = rng.randi_range(0, 5)
	var road_types: Array[String] = ["avenue", "street", "service"]
	var axes: Array[String] = ["north_south", "east_west", "diagonal"]
	for _i in range(road_count):
		roads.append({
			"seed": rng.randi(),
			"type": road_types[rng.randi_range(0, road_types.size() - 1)],
			"axis": axes[rng.randi_range(0, axes.size() - 1)]
		})

	var buildings: Array = []
	var building_count: int = rng.randi_range(0, 18)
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
		"source": "ZERO_MERCY_PROCEDURAL_PLACEHOLDER",
		"is_real_osm": false,
		"is_measured_dem": false,
		"terrain": {"units": "metres_synthetic", "samples": heights},
		"roads": roads,
		"building_seeds": buildings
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
