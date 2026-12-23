extends SceneTree

const TileProvider = preload("res://scripts/world/procedural_tile_provider.gd")
const StreamerScript = preload("res://scripts/world/procedural_earth_streamer.gd")

func _initialize() -> void:
	_test_global_grid_and_generated_tiles()
	await _test_live_streamer()
	print("PASS ZERO MERCY playable map: global tile addressing, saved data loading, land/water generation and live streaming.")
	quit()

func _test_global_grid_and_generated_tiles() -> void:
	assert(TileProvider.GRID_COLUMNS == 3600)
	assert(TileProvider.GRID_ROWS == 1800)
	assert(TileProvider.TILE_COUNT == 6480000)
	assert(is_equal_approx(TileProvider.TILE_DEGREES, 0.1))
	var first: Dictionary = TileProvider.get_tile(0, 5)
	var archived_gap: Dictionary = TileProvider.get_tile(307200, 3)
	var archived_start: Dictionary = TileProvider.get_tile(409600, 3)
	var archived_latest: Dictionary = TileProvider.get_tile(614399, 3)
	var last: Dictionary = TileProvider.get_tile(TileProvider.TILE_COUNT - 1, 5)
	_assert_bounds(first.get("bounds_wsen", []), [-180.0, -90.0, -179.9, -89.9])
	_assert_bounds(last.get("bounds_wsen", []), [179.9, 89.9, 180.0, 90.0])
	assert(first.get("terrain", {}).get("samples", []).size() == 5)
	assert(archived_gap.get("tile_id") == 307200)
	assert(archived_gap.get("source") == "ZERO_MERCY_FICTIONAL_GAME_DATA")
	_assert_bounds(archived_gap.get("bounds_wsen", []), [-60.0, -81.5, -59.9, -81.4])
	assert(archived_start.get("tile_id") == 409600)
	assert(archived_latest.get("tile_id") == 614399)
	_assert_bounds(archived_latest.get("bounds_wsen", []), [59.9, -73.0, 60.0, -72.9])
	assert(last.get("terrain", {}).get("samples", []).size() == 5)
	assert(first.get("is_real_osm") == false)
	assert(first.get("is_measured_dem") == false)
	assert(TileProvider.get_tile(-1).is_empty())
	assert(TileProvider.get_tile(TileProvider.TILE_COUNT).is_empty())

	# Andijan/Tashkent-region anchor cell: 72.3E, 40.7N.
	var anchor_id := 1307 * TileProvider.GRID_COLUMNS + 2523
	var anchor: Dictionary = TileProvider.get_tile(anchor_id, 5)
	assert(anchor.get("tile_id") == anchor_id)
	assert(anchor.get("is_land") == true)
	assert(anchor.get("building_seeds", []).size() > 0)
	assert(anchor.get("roads", []).size() > 0)
	_assert_bounds(anchor.get("bounds_wsen", []), [72.3, 40.7, 72.4, 40.8])

func _test_live_streamer() -> void:
	var world := Node3D.new()
	world.name = "World"
	var dara := Node3D.new()
	dara.name = "Dara"
	dara.position = Vector3(0.0, 1.2, 12.0)
	world.add_child(dara)
	var streamer := Node3D.new()
	streamer.name = "ProceduralEarthStreamer"
	streamer.set_script(StreamerScript)
	streamer.set("target_path", NodePath("../Dara"))
	world.add_child(streamer)
	root.add_child(world)
	await process_frame
	var road_material = streamer.get("road_material")
	assert(road_material is ShaderMaterial, "Streamed roads should use the wet asphalt shader.")
	assert(road_material.shader != null, "Wet asphalt shader resource should load.")
	assert(is_equal_approx(float(road_material.get_shader_parameter("wetness")), 0.78))
	for _frame in range(8):
		await process_frame
	assert(streamer.get("loaded").size() > 0)
	var loaded: Dictionary = streamer.get("loaded")
	var has_rendered_tile := false
	for entry in loaded.values():
		if entry.get("state") == "loaded" and is_instance_valid(entry.get("node")):
			has_rendered_tile = true
			break
	assert(has_rendered_tile)
	world.queue_free()
	await process_frame

func _assert_bounds(actual: Array, expected: Array) -> void:
	assert(actual.size() == 4)
	for index in range(4):
		assert(is_equal_approx(float(actual[index]), float(expected[index])))
