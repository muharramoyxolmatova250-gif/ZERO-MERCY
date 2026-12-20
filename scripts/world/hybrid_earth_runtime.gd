extends Node3D
## Hybrid Earth runtime: procedural cyberpunk coverage plus verified OSM/DEM overlays.
## The procedural layer is a fallback, never mislabeled as measured geography.
const PROCEDURAL_STREAMER = preload("res://scripts/world/procedural_earth_streamer.gd")
const REGION_STREAMER = preload("res://scripts/world/region_streamer.gd")
const OSM_REGION_SCENE = preload("res://scenes/world/osm_region.tscn")
const DEM_TERRAIN_SCENE = preload("res://scenes/world/dem_terrain_tile.tscn")
const REGION_INDEX := "res://data/world/region_tiles.json"

var procedural_layer: Node3D
var real_data_layer: Node3D
var real_region_index_available := false

func _ready() -> void:
	_start_procedural_fallback()
	_start_verified_source_overlay()
	print("ZERO MERCY Earth runtime: procedural fallback active; verified OSM/DEM overlay=", real_region_index_available)

func _start_procedural_fallback() -> void:
	procedural_layer = Node3D.new()
	procedural_layer.name = "ProceduralCyberpunkFallback"
	procedural_layer.set_script(PROCEDURAL_STREAMER)
	procedural_layer.set("target_path", NodePath("../../Dara"))
	add_child(procedural_layer)

func _start_verified_source_overlay() -> void:
	if not FileAccess.file_exists(REGION_INDEX):
		push_warning("ZERO MERCY: no verified OSM region index. Procedural fallback remains active; run the global OSM/DEM data pipeline to add real geography.")
		return
	real_region_index_available = true
	real_data_layer = Node3D.new()
	real_data_layer.name = "VerifiedOSM_DEM_Overlay"
	real_data_layer.set_script(REGION_STREAMER)
	real_data_layer.set("target_path", NodePath("../../Dara"))
	real_data_layer.set("region_scene", OSM_REGION_SCENE)
	real_data_layer.set("terrain_scene", DEM_TERRAIN_SCENE)
	real_data_layer.set("load_radius", 1)
	real_data_layer.set("unload_radius", 2)
	real_data_layer.set("max_operations_per_frame", 2)
	real_data_layer.set("max_loaded_tiles", 36)
	real_data_layer.set("max_load_attempts_per_frame", 8)
	real_data_layer.set("max_queued_tiles", 96)
	add_child(real_data_layer)
