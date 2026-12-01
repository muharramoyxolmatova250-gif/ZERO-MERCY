extends Node3D
## Streams globally aligned OSM tiles around the player in the shared world grid.
@export var target_path: NodePath
@export_file("*.json") var tile_index_path := "res://data/world/region_tiles.json"
@export var region_scene: PackedScene
@export var terrain_scene: PackedScene = preload("res://scenes/world/dem_terrain_tile.tscn")
@export var cyberpunk_district_scene: PackedScene = preload("res://scenes/world/cyberpunk_district.tscn")
@export_range(100.0,100000.0,100.0) var tile_size_m := 11132.0
@export_range(0,8,1) var load_radius := 2
@export_range(1,12,1) var unload_radius := 3
@export_range(1,32,1) var max_operations_per_frame := 4
@export_range(1,256,1) var max_loaded_tiles := 64
@export_range(1,64,1) var max_load_attempts_per_frame := 16
@export_range(1,512,1) var max_queued_tiles := 256
@export_range(0,8,1) var predictive_prefetch_tiles := 3
@export_range(0.0,1000.0,10.0) var prediction_min_speed_mps := 8.0
var _target: Node3D
var _root: Node3D
var _tiles: Dictionary = {}
var _loaded: Dictionary = {}
var _anchor_lon := 72.3
var _anchor_lat := 40.7
var _settlement_catalog_cache: Dictionary = {}
var _queue: Array[Vector2i] = []
var _last := Vector2i(2147483647, 2147483647)
var _last_target_position := Vector3.ZERO
var _travel_direction := Vector2.ZERO
var _target_speed_mps := 0.0
var indexed_tile_count := 0
var loaded_tile_count: int:
    get:
        return _loaded.size()

func _ready() -> void:
    if target_path != NodePath():
        _target = get_node_or_null(target_path) as Node3D
    if _target != null:
        _last_target_position = _target.global_position
    _root = Node3D.new()
    _root.name = "LoadedRegions"
    add_child(_root)
    if not FileAccess.file_exists(tile_index_path):
        push_warning("Region index missing: " + tile_index_path)
        return
    var f := FileAccess.open(tile_index_path, FileAccess.READ)
    if f == null:
        return
    var data: Variant = JSON.parse_string(f.get_as_text())
    if typeof(data) != TYPE_DICTIONARY:
        push_error("Region index must be a JSON object.")
        return
    _anchor_lon = float(data.get("_anchor_lon", _anchor_lon))
    _anchor_lat = float(data.get("_anchor_lat", _anchor_lat))
    if data.has("_tile_size_m"):
        tile_size_m = maxf(100.0, float(data["_tile_size_m"]))
    for key in data:
        if str(key).begins_with("_"):
            continue
        var parts := str(key).split(",")
        if parts.size() == 2 and typeof(data[key]) == TYPE_DICTIONARY:
            _tiles[Vector2i(int(parts[0]), int(parts[1]))] = data[key]
    indexed_tile_count = _tiles.size()
    print("ZERO MERCY: indexed ", _tiles.size(), " global world tiles.")

func _process(delta: float) -> void:
    if _target == null or region_scene == null:
        return
    var target_position := _target.global_position
    var movement := target_position - _last_target_position
    movement.y = 0.0
    _target_speed_mps = movement.length() / maxf(delta, 0.0001)
    if movement.length_squared() > 0.01:
        _travel_direction = Vector2(movement.x, movement.z).normalized()
    _last_target_position = target_position
    var center := Vector2i(floori(target_position.x / tile_size_m), floori(target_position.z / tile_size_m))
    if center != _last:
        _last = center
        _refresh(center)
    _load_queue()

func _refresh(center: Vector2i) -> void:
    var candidates: Array[Vector2i] = []
    var extra_ahead := predictive_prefetch_tiles if _target_speed_mps >= prediction_min_speed_mps else 0
    var search_radius := load_radius + extra_ahead
    for x in range(center.x - search_radius, center.x + search_radius + 1):
        for z in range(center.y - search_radius, center.y + search_radius + 1):
            var candidate := Vector2i(x, z)
            if not _tiles.has(candidate) or _loaded.has(_key(candidate)) or _queue.has(candidate):
                continue
            var offset := Vector2(float(candidate.x - center.x), float(candidate.y - center.y))
            var ahead := extra_ahead > 0 and offset.length() > float(load_radius) and offset.normalized().dot(_travel_direction) > 0.35
            if maxi(abs(candidate.x - center.x), abs(candidate.y - center.y)) <= load_radius or ahead:
                candidates.append(candidate)
    candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
        var da := Vector2(float(a.x - center.x), float(a.y - center.y))
        var db := Vector2(float(b.x - center.x), float(b.y - center.y))
        var pa := da.length_squared() - maxf(0.0, da.normalized().dot(_travel_direction)) * float(extra_ahead * extra_ahead)
        var pb := db.length_squared() - maxf(0.0, db.normalized().dot(_travel_direction)) * float(extra_ahead * extra_ahead)
        return pa < pb
    )
    for candidate in candidates:
        _queue.append(candidate)
    _queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
        var da := Vector2(float(a.x - center.x), float(a.y - center.y))
        var db := Vector2(float(b.x - center.x), float(b.y - center.y))
        var pa := da.length_squared() - maxf(0.0, da.normalized().dot(_travel_direction)) * float(extra_ahead * extra_ahead)
        var pb := db.length_squared() - maxf(0.0, db.normalized().dot(_travel_direction)) * float(extra_ahead * extra_ahead)
        return pa < pb
    )
    if _queue.size() > max_queued_tiles:
        _queue.resize(max_queued_tiles)
    for key in _loaded.keys():
        var coord: Vector2i = _loaded[key]["coord"]
        if maxi(abs(coord.x - center.x), abs(coord.y - center.y)) > unload_radius:
            for node in _loaded[key]["nodes"]:
                if is_instance_valid(node):
                    node.queue_free()
            _loaded.erase(key)
    var keep: Array[Vector2i] = []
    for coord in _queue:
        if maxi(abs(coord.x - center.x), abs(coord.y - center.y)) <= load_radius and _tiles.has(coord):
            keep.append(coord)
    _queue = keep

func _load_queue() -> void:
    var done := 0
    var attempts := 0
    while not _queue.is_empty() and done < max_operations_per_frame and attempts < max_load_attempts_per_frame:
        if _loaded.size() >= max_loaded_tiles:
            break
        var coord: Vector2i = _queue.pop_front()
        attempts += 1
        var key := _key(coord)
        if _loaded.has(key) or not _tiles.has(coord):
            continue
        var entry: Dictionary = _tiles[coord]
        var scene: PackedScene = region_scene
        var scene_path := str(entry.get("scene_path", ""))
        if scene_path != "":
            var resource: Resource = load(scene_path)
            if resource is PackedScene:
                scene = resource as PackedScene
        if scene == null:
            push_warning("ZERO MERCY: no PackedScene configured for tile " + key)
            continue
        var paths: Array = entry.get("geojson_paths", [])
        if paths.is_empty():
            var single := str(entry.get("geojson_path", ""))
            if single != "":
                paths.append(single)
        var nodes: Array[Node3D] = []
        for path_value in paths:
            var instance := scene.instantiate() as Node3D
            if instance == null:
                continue
            if instance.has_method("configure_region"):
                instance.configure_region(
                    str(path_value),
                    float(entry.get("center_lat", 0.0)),
                    float(entry.get("center_lon", 0.0)),
                    str(entry.get("projection", "")) == "global_equirectangular",
                    str(entry.get("dem_metadata_path", "")),
                    str(entry.get("dem_height_path", ""))
                )
            if entry.has("region_size_m"):
                instance.set("region_size_m", float(entry["region_size_m"]))
            _root.add_child(instance)
            instance.position = Vector3(
                float(entry.get("origin_x", coord.x * tile_size_m)),
                0.0,
                float(entry.get("origin_z", coord.y * tile_size_m))
            )
            nodes.append(instance)
        var terrain_for_cell: Node3D = null
        var dem_metadata := str(entry.get("dem_metadata_path", ""))
        var dem_height := str(entry.get("dem_height_path", ""))
        if terrain_scene != null and not dem_metadata.is_empty() and not dem_height.is_empty():
            if FileAccess.file_exists(dem_metadata) and FileAccess.file_exists(dem_height):
                terrain_for_cell = terrain_scene.instantiate() as Node3D
                terrain_for_cell.set("metadata_path", dem_metadata)
                terrain_for_cell.set("height_path", dem_height)
                _root.add_child(terrain_for_cell)
                nodes.append(terrain_for_cell)
                _place_target_on_terrain(terrain_for_cell)
        _load_cyberpunk_districts(entry, nodes, terrain_for_cell)
        if not nodes.is_empty():
            _loaded[key] = {"coord": coord, "nodes": nodes}
            done += 1



func _load_cyberpunk_districts(entry: Dictionary, nodes: Array[Node3D], terrain: Node3D) -> void:
    if cyberpunk_district_scene == null:
        return
    var tile_id := str(entry.get("tile_id", ""))
    if tile_id.is_empty():
        return
    var spawned_in_cell: Dictionary = {}
    var source_regions: Array = entry.get("source_regions", [])
    for source_region in source_regions:
        var catalog := _get_settlement_catalog(str(source_region))
        for settlement in catalog.get("settlements", []):
            if typeof(settlement) != TYPE_DICTIONARY:
                continue
            var settlement_id := str(settlement.get("id", ""))
            if settlement_id.is_empty() or spawned_in_cell.has(settlement_id):
                continue
            if str(settlement.get("home_tile_id", "")) != tile_id:
                continue
            var place := str(settlement.get("place", ""))
            var population := int(settlement.get("population", 0))
            # Register every mapped settlement with the persistent world-life system,
            # even when its visual district is below the procedural rendering threshold.
            var life_sim := get_tree().get_first_node_in_group("world_life_sim")
            if life_sim != null and life_sim.has_method("register_settlement_hub"):
                var settlement_name := str(settlement.get("name", place.capitalize()))
                var global_settlement_id := str(source_region) + ":" + settlement_id
                life_sim.call("register_settlement_hub", global_settlement_id, settlement_name, maxi(1, population), float(settlement.get("lat", 0.0)), float(settlement.get("lon", 0.0)))
            # Every mapped village gets a small lived-in district. Towns and cities
            # scale up by population; only larger hamlets receive a built-up cluster.
            if not should_spawn_settlement_district(place, population):
                continue
            # Bound procedural geometry per loaded cell. The catalogue is sorted
            # city -> town -> village -> hamlet, largest first within each class.
            if spawned_in_cell.size() >= 8:
                break
            var latitude := float(settlement.get("lat", 0.0))
            var longitude := float(settlement.get("lon", 0.0))
            var elevation := 0.0
            if terrain != null and terrain.has_method("sample_elevation"):
                var sampled := float(terrain.call("sample_elevation", latitude, longitude))
                if is_finite(sampled):
                    elevation = sampled
            var district := cyberpunk_district_scene.instantiate() as Node3D
            if place == "city":
                district.set("blocks_per_side", 7 if population >= 1000000 else 5)
                district.set("block_spacing", 68.0 if population >= 1000000 else 58.0)
                district.set("min_building_height", 32.0 if population >= 1000000 else 22.0)
                district.set("max_building_height", 210.0 if population >= 1000000 else 150.0)
                district.set("population_density", 0.4 if population >= 1000000 else 0.32)
                district.set("traffic_density", 0.22 if population >= 1000000 else 0.18)
            elif place == "town":
                district.set("blocks_per_side", 3)
                district.set("block_spacing", 44.0)
                district.set("min_building_height", 10.0)
                district.set("max_building_height", 70.0)
                district.set("population_density", 0.16)
                district.set("traffic_density", 0.08)
            elif place == "village":
                district.set("blocks_per_side", 2)
                district.set("block_spacing", 34.0)
                district.set("min_building_height", 6.0)
                district.set("max_building_height", 32.0)
                district.set("population_density", 0.08)
                district.set("traffic_density", 0.04)
            else: # hamlet
                district.set("blocks_per_side", 2)
                district.set("block_spacing", 28.0)
                district.set("min_building_height", 4.0)
                district.set("max_building_height", 18.0)
                district.set("population_density", 0.05)
                district.set("traffic_density", 0.02)
            district.set("settlement_population", maxi(1, population))
            district.set("settlement_id", str(source_region) + ":" + settlement_id)
            district.set("settlement_display_name", str(settlement.get("name", place.capitalize())))
            district.set("seed_value", int(abs(hash(settlement_id))))
            district.name = ("Cyberpunk_" + str(settlement.get("name", place))).validate_node_name()
            district.position = Vector3(
                (longitude - _anchor_lon) * 111320.0,
                elevation,
                -(latitude - _anchor_lat) * 111320.0
            )
            _root.add_child(district)
            nodes.append(district)
            spawned_in_cell[settlement_id] = true



func should_spawn_settlement_district(place: String, population: int) -> bool:
    match place:
        "city", "village":
            return true
        "town":
            return population >= 10000
        "hamlet":
            return population >= 1000
        _:
            return false

func _get_settlement_catalog(region_id: String) -> Dictionary:
    if _settlement_catalog_cache.has(region_id):
        return _settlement_catalog_cache[region_id]
    var path := "res://data/world/tile_jobs/urban_bboxes/" + region_id + ".json"
    if not FileAccess.file_exists(path):
        _settlement_catalog_cache[region_id] = {}
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        _settlement_catalog_cache[region_id] = {}
        return {}
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_DICTIONARY:
        _settlement_catalog_cache[region_id] = {}
        return {}
    _settlement_catalog_cache[region_id] = parsed
    return parsed

func _place_target_on_terrain(terrain: Node3D) -> void:
    if _target == null or not terrain.has_method("sample_elevation"):
        return
    var latitude := _anchor_lat - (_target.global_position.z / 111320.0)
    var longitude := _anchor_lon + (_target.global_position.x / 111320.0)
    var elevation := float(terrain.call("sample_elevation", latitude, longitude))
    if is_finite(elevation):
        var position := _target.global_position
        position.y = maxf(position.y, elevation + 1.5)
        _target.global_position = position

func get_streaming_stats() -> Dictionary:
    return {
        "indexed_tiles": indexed_tile_count,
        "loaded_tiles": _loaded.size(),
        "queued_tiles": _queue.size(),
        "queue_budget": max_queued_tiles,
        "tile_budget": max_loaded_tiles,
        "load_attempt_budget_per_frame": max_load_attempts_per_frame,
        "load_radius": load_radius,
        "predictive_prefetch_tiles": predictive_prefetch_tiles,
        "target_speed_mps": _target_speed_mps,
        "unload_radius": unload_radius
    }

func _key(coord: Vector2i) -> String:
    return str(coord.x) + "," + str(coord.y)
