extends SceneTree

const TileProvider = preload("res://scripts/world/procedural_tile_provider.gd")

func _initialize() -> void:
	_test_global_grid_bounds()
	_test_deterministic_tile_data()
	_test_archived_gameplay_batches()
	_test_batch_contiguity()
	print("PASS ZERO MERCY tile runtime: global bounds, deterministic descriptors, 256-tile batches.")
	quit()

func _test_global_grid_bounds() -> void:
	assert(TileProvider.GRID_COLUMNS == 3600)
	assert(TileProvider.GRID_ROWS == 1800)
	assert(TileProvider.TILE_COUNT == 6480000)
	assert(is_equal_approx(TileProvider.TILE_DEGREES, 0.1))
	var first: Dictionary = TileProvider.get_tile(0, 3)
	var last: Dictionary = TileProvider.get_tile(TileProvider.TILE_COUNT - 1, 3)
	var first_bounds: Array = first.get("bounds_wsen", [])
	var last_bounds: Array = last.get("bounds_wsen", [])
	assert(first_bounds.size() == 4 and is_equal_approx(first_bounds[0], -180.0) and is_equal_approx(first_bounds[1], -90.0) and is_equal_approx(first_bounds[2], -179.9) and is_equal_approx(first_bounds[3], -89.9))
	assert(last_bounds.size() == 4 and is_equal_approx(last_bounds[0], 179.9) and is_equal_approx(last_bounds[1], 89.9) and is_equal_approx(last_bounds[2], 180.0) and is_equal_approx(last_bounds[3], 90.0))
	assert(TileProvider.get_tile(-1).is_empty())
	assert(TileProvider.get_tile(TileProvider.TILE_COUNT).is_empty())

func _test_deterministic_tile_data() -> void:
	var a: Dictionary = TileProvider.get_tile(123456, 5)
	var b: Dictionary = TileProvider.get_tile(123456, 5)
	assert(a == b)
	assert(a.get("terrain", {}).get("samples", []).size() == 5)
	assert(a.get("roads", []) is Array)
	assert(a.get("building_seeds", []) is Array)
	assert(a.get("is_real_osm") == false)
	assert(a.get("is_measured_dem") == false)


func _test_archived_gameplay_batches() -> void:
	var first: Dictionary = TileProvider.get_tile(512000, 3)
	assert(first.get("tile_id") == 512000)
	assert(first.get("source") == "ZERO_MERCY_FICTIONAL_GAME_DATA")
	assert(first.get("is_real_osm") == false)
	assert(first.get("is_measured_dem") == false)
	assert(first.get("building_seeds", []).size() > 0)
	assert(first.get("roads", []).size() > 0)
	var last: Dictionary = TileProvider.get_tile(614399, 3)
	assert(last.get("tile_id") == 614399)
	assert(last.get("grid_x") == 2399)
	assert(last.get("grid_y") == 170)
	assert(last.get("building_seeds", []).size() > 0)

func _test_batch_contiguity() -> void:
	var batch: Array[Dictionary] = TileProvider.get_batch(1, 3)
	assert(batch.size() == 256)
	assert(batch[0].get("tile_id") == 256)
	assert(batch[255].get("tile_id") == 511)
	assert(TileProvider.get_batch(-1).is_empty())
