extends SceneTree

const RuntimeScript = preload("res://scripts/world/hybrid_earth_runtime.gd")

func _initialize() -> void:
	var world := Node3D.new()
	world.name = "World"
	var dara := Node3D.new()
	dara.name = "Dara"
	world.add_child(dara)
	var runtime := Node3D.new()
	runtime.name = "EarthWorldRuntime"
	runtime.set_script(RuntimeScript)
	world.add_child(runtime)
	root.add_child(world)
	await process_frame
	assert(runtime.procedural_layer != null)
	assert(is_instance_valid(runtime.procedural_layer))
	assert(runtime.procedural_layer.get_script() == preload("res://scripts/world/procedural_earth_streamer.gd"))
	assert(runtime.real_region_index_available == FileAccess.file_exists("res://data/world/region_tiles.json"))
	if runtime.real_region_index_available:
		assert(runtime.real_data_layer != null)
		assert(runtime.real_data_layer.get_script() == preload("res://scripts/world/region_streamer.gd"))
		assert(runtime.real_data_layer.indexed_tile_count > 0)
		assert(FileAccess.file_exists("res://data/osm/tiles/andijan/723_406.geojson"))
		assert(FileAccess.file_exists("res://data/terrain/tiles/global/723_406.json"))
		assert(FileAccess.file_exists("res://data/terrain/tiles/global/723_406.f32"))
	print("PASS ZERO MERCY hybrid Earth runtime: procedural fallback plus indexed OSM/DEM source coverage.")
	quit()
