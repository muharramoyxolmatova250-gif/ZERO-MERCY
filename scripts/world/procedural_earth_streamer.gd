extends Node3D
## Streams a small playable window of deterministic 0.1-degree Earth tiles.
## Geometry is procedural gameplay blockout; it is NOT measured DEM or real OSM.
const PROVIDER = preload("res://scripts/world/procedural_tile_provider.gd")
const GRID_COLUMNS := 3600
const GRID_ROWS := 1800
const TILE_DEGREES := 0.1
const METERS_PER_DEGREE := 11132.0
const TILE_WIDTH := METERS_PER_DEGREE * cos(deg_to_rad(40.7))
const TILE_DEPTH := METERS_PER_DEGREE
const ANCHOR_LON := 72.3
const ANCHOR_LAT := 40.7
const LOAD_RADIUS := 1
const UNLOAD_RADIUS := 2
const MAX_NEW_PER_FRAME := 2
const TERRAIN_VERTICAL_SCALE := 0.025

var target: Node3D
@export var target_path: NodePath = NodePath("../Dara")
var loaded: Dictionary = {}
var last_center := Vector2i(999999, 999999)
var road_material: Material
var ground_material: StandardMaterial3D
var water_material: StandardMaterial3D
var building_materials: Array[StandardMaterial3D] = []
var _load_queue: Array[Vector2i] = []

func _ready() -> void:
	var wet_asphalt_shader: Shader = load("res://shaders/wet_asphalt.gdshader") as Shader
	if wet_asphalt_shader != null:
		var wet_asphalt := ShaderMaterial.new()
		wet_asphalt.shader = wet_asphalt_shader
		wet_asphalt.set_shader_parameter("asphalt_tint", Color(0.012, 0.022, 0.038))
		wet_asphalt.set_shader_parameter("wetness", 0.78)
		wet_asphalt.set_shader_parameter("grain_scale", 54.0)
		wet_asphalt.set_shader_parameter("puddle_scale", 8.0)
		wet_asphalt.set_shader_parameter("puddle_strength", 0.36)
		road_material = wet_asphalt
	else:
		road_material = _mat(Color(0.018, 0.026, 0.045), Color(0.0, 0.20, 0.34), 0.7)
	ground_material = _mat(Color(0.012, 0.018, 0.03), Color(0.0, 0.035, 0.07), 0.2)
	water_material = _mat(Color(0.004, 0.035, 0.075), Color(0.0, 0.12, 0.28), 0.16)
	var ground_noise := FastNoiseLite.new()
	ground_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ground_noise.frequency = 0.035
	var ground_texture := NoiseTexture2D.new()
	ground_texture.width = 256
	ground_texture.height = 256
	ground_texture.seamless = true
	ground_texture.noise = ground_noise
	ground_material.albedo_texture = ground_texture
	ground_material.uv1_scale = Vector3(80.0, 80.0, 1.0)
	for c in [Color(0.035, 0.055, 0.09), Color(0.07, 0.035, 0.095), Color(0.035, 0.075, 0.09)]:
		building_materials.append(_mat(c, c * 0.35, 0.35))
	target = get_node_or_null(target_path) as Node3D

func _process(_delta: float) -> void:
	if not is_instance_valid(target):
		target = get_node_or_null("../Dara") as Node3D
		if target == null:
			target = get_node_or_null(target_path) as Node3D
			if target == null:
				return
	var center := Vector2i(floori(target.global_position.x / TILE_WIDTH), floori(target.global_position.z / TILE_DEPTH))
	if center != last_center:
		last_center = center
		_refresh(center)
	for _i in range(MAX_NEW_PER_FRAME):
		if not _load_queue.is_empty():
			_load_one()

func _refresh(center: Vector2i) -> void:
	for dz in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
		for dx in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
			var key := Vector2i(center.x + dx, center.y + dz)
			if not loaded.has(key) and not _load_queue.has(key):
				_load_queue.append(key)
	_load_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a - center).length_squared() < Vector2(b - center).length_squared()
	)
	for key in loaded.keys():
		if maxi(abs(key.x - center.x), abs(key.y - center.y)) > UNLOAD_RADIUS:
			var node: Node3D = loaded[key].get("node")
			if is_instance_valid(node):
				node.queue_free()
			loaded.erase(key)
	var keep: Array[Vector2i] = []
	for key in _load_queue:
		if maxi(abs(key.x - center.x), abs(key.y - center.y)) <= LOAD_RADIUS:
			keep.append(key)
	_load_queue = keep

func _load_one() -> void:
	var key: Vector2i = _load_queue.pop_front()
	if loaded.has(key):
		return
	var tile_id := _tile_id_for_chunk(key)
	if tile_id < 0 or tile_id >= PROVIDER.TILE_COUNT:
		loaded[key] = {"state": "outside_world"}
		return
	var data: Dictionary = PROVIDER.get_tile(tile_id, 5)
	if data.is_empty():
		return
	var chunk := _build_chunk(data, key)
	add_child(chunk)
	loaded[key] = {"state": "loaded", "node": chunk, "tile_id": tile_id}

func _tile_id_for_chunk(chunk: Vector2i) -> int:
	var anchor_x := clampi(floori((ANCHOR_LON + 180.0) / TILE_DEGREES + 0.00001), 0, GRID_COLUMNS - 1)
	var anchor_y := clampi(floori((ANCHOR_LAT + 90.0) / TILE_DEGREES + 0.00001), 0, GRID_ROWS - 1)
	var gx := anchor_x + chunk.x
	var gy := anchor_y - chunk.y
	if gx < 0 or gx >= GRID_COLUMNS or gy < 0 or gy >= GRID_ROWS:
		return -1
	return gy * GRID_COLUMNS + gx

func _build_chunk(data: Dictionary, coord: Vector2i) -> Node3D:
	var root := Node3D.new()
	root.name = "EarthTile_%d" % int(data.get("tile_id", -1))
	root.position = Vector3(coord.x * TILE_WIDTH, 0.0, coord.y * TILE_DEPTH)
	if not bool(data.get("is_land", true)):
		_add_water_surface(root)
		return root
	_add_terrain(root, data.get("terrain", {}).get("samples", []))

	var roads: Array = data.get("roads", [])
	if roads.is_empty():
		_add_road(root, "FallbackAvenueNS", "north_south", 0.0, 30.0, 0.5, Color(0.0, 0.8, 1.0))
		_add_road(root, "FallbackAvenueEW", "east_west", 0.0, 30.0, 0.52, Color(1.0, 0.05, 0.42))
	else:
		for i in range(mini(roads.size(), 10)):
			var road: Dictionary = roads[i]
			var axis := str(road.get("axis", "north_south"))
			var seed_value := int(road.get("seed", i))
			var offset := float(abs(seed_value) % 7 - 3) * 95.0
			var lanes := int(road.get("lanes", 2))
			var width := clampf(float(maxi(lanes, 1)) * 3.4, 4.0, 26.0)
			var road_y := 8.0 if bool(road.get("elevated", false)) else 0.5
			var neon := Color(0.0, 0.8, 1.0) if i % 2 == 0 else Color(1.0, 0.05, 0.42)
			_add_road(root, "Road_%02d_%s" % [i, str(road.get("type", "street"))], axis, offset, width, road_y, neon)

	var buildings: Array = data.get("building_seeds", [])
	for i in range(mini(buildings.size(), 32)):
		var b: Dictionary = buildings[i]
		var floors := int(b.get("floors", 8))
		var height := maxf(8.0, float(b.get("height_m", float(floors) * 3.6)))
		var width := clampf(float(b.get("width_m", 34.0 + float(int(b.get("seed", i)) % 48))), 14.0, 110.0)
		var depth := clampf(float(b.get("depth_m", 34.0 + float((int(b.get("seed", i)) >> 4) % 48))), 14.0, 110.0)
		var px := (float(b.get("u", 0.5)) - 0.5) * (TILE_WIDTH - 180.0)
		var pz := (float(b.get("v", 0.5)) - 0.5) * (TILE_DEPTH - 180.0)
		if absf(px) < 65.0 or absf(pz) < 65.0:
			continue
		var material := building_materials[i % building_materials.size()]
		_add_box(root, "Tower_%02d_%s" % [i, str(b.get("style", "arcology"))], Vector3(px, height * 0.5 + 1.0, pz), Vector3(width, height, depth), material, true)
		_add_box(root, "RoofGlow_%02d" % i, Vector3(px, height + 1.6, pz), Vector3(width * 0.82, 1.2, depth * 0.82), _neon_material(i), false)

	_add_archived_street_props(root, data.get("street_props", []))
	return root


func _add_road(parent: Node3D, label: String, axis: String, offset: float, width: float, road_y: float, neon: Color) -> void:
	var pos := Vector3(offset, road_y, 0.0) if axis == "north_south" else Vector3(0.0, road_y, offset)
	var size := Vector3(width, 0.16, TILE_DEPTH) if axis == "north_south" else Vector3(TILE_WIDTH, 0.16, width)
	if axis == "diagonal":
		size = Vector3(width, 0.16, minf(TILE_WIDTH, TILE_DEPTH))
		pos = Vector3(offset, road_y, 0.0)
	_add_box(parent, label, pos, size, road_material, false)
	if axis == "north_south":
		_add_neon_line(parent, Vector3(offset, road_y + 0.13, -TILE_DEPTH * 0.5), Vector3(offset, road_y + 0.13, TILE_DEPTH * 0.5), neon)
	else:
		_add_neon_line(parent, Vector3(-TILE_WIDTH * 0.5, road_y + 0.13, offset), Vector3(TILE_WIDTH * 0.5, road_y + 0.13, offset), neon)


func _add_archived_street_props(parent: Node3D, props: Array) -> void:
	for i in range(mini(props.size(), 12)):
		var prop: Dictionary = props[i]
		var px := (float(prop.get("u", 0.5)) - 0.5) * (TILE_WIDTH - 160.0)
		var pz := (float(prop.get("v", 0.5)) - 0.5) * (TILE_DEPTH - 160.0)
		var kind := str(prop.get("kind", "street_light"))
		var size := Vector3(3.0, 9.0, 3.0) if kind in ["street_light", "camera", "charging_pylon"] else Vector3(8.0, 4.0, 3.0)
		_add_box(parent, "Prop_%02d_%s" % [i, kind], Vector3(px, size.y * 0.5, pz), size, _neon_material(i), false)

func _add_water_surface(parent: Node3D) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(TILE_WIDTH, TILE_DEPTH)
	var visual := MeshInstance3D.new()
	visual.name = "CyberpunkOceanSurface"
	visual.mesh = mesh
	visual.material_override = water_material
	visual.position.y = 0.0
	parent.add_child(visual)
	var body := StaticBody3D.new()
	body.name = "OceanCollision"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(TILE_WIDTH, 1.0, TILE_DEPTH)
	collision.shape = shape
	body.position.y = -0.5
	body.add_child(collision)
	parent.add_child(body)


func _add_terrain(parent: Node3D, samples: Array) -> void:
	var rows := samples.size()
	if rows < 2 or typeof(samples[0]) != TYPE_ARRAY or samples[0].size() < 2:
		_add_box(parent, "GroundFallback", Vector3(0, -0.1, 0), Vector3(TILE_WIDTH, 1.0, TILE_DEPTH), ground_material, true)
		return
	var cols: int = samples[0].size()
	var center_height := float(samples[rows / 2][cols / 2])
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for z in range(rows):
		if typeof(samples[z]) != TYPE_ARRAY or samples[z].size() != cols:
			return
		for x in range(cols):
			var elevation := clampf((float(samples[z][x]) - center_height) * TERRAIN_VERTICAL_SCALE, -35.0, 35.0)
			vertices.append(Vector3((float(x) / float(cols - 1) - 0.5) * TILE_WIDTH, elevation, (float(z) / float(rows - 1) - 0.5) * TILE_DEPTH))
			normals.append(Vector3.UP)
			uvs.append(Vector2(float(x) / float(cols - 1), float(z) / float(rows - 1)))
	var indices := PackedInt32Array()
	for z in range(rows - 1):
		for x in range(cols - 1):
			var a := z * cols + x
			var b := a + 1
			var c := a + cols
			var d := c + 1
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var terrain_mesh := ArrayMesh.new()
	terrain_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual := MeshInstance3D.new()
	visual.name = "SyntheticTerrainMesh"
	visual.mesh = terrain_mesh
	visual.material_override = ground_material
	parent.add_child(visual)
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "TerrainCollision"
	var terrain_shape := CollisionShape3D.new()
	terrain_shape.shape = visual.mesh.create_trimesh_shape()
	terrain_body.add_child(terrain_shape)
	parent.add_child(terrain_body)

func _add_box(parent: Node3D, label: String, pos: Vector3, size: Vector3, material: Material, collision: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = mesh
	visual.material_override = material
	visual.position = pos
	parent.add_child(visual)
	if collision:
		var body := StaticBody3D.new()
		body.name = label + "_Collision"
		body.position = pos
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)

func _add_neon_line(parent: Node3D, a: Vector3, b: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.7, 0.25, a.distance_to(b))
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = _mat(color, color * 2.0, 0.2)
	visual.position = (a + b) * 0.5
	visual.rotation.y = atan2((b - a).x, (b - a).z)
	parent.add_child(visual)

func _neon_material(index: int) -> StandardMaterial3D:
	return _mat(Color(0.015, 0.045, 0.07), Color(0.0, 0.45, 0.8) if index % 2 == 0 else Color(0.75, 0.02, 0.25), 0.25)

func _mat(albedo: Color, emission: Color, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.emission_enabled = true
	material.emission = emission
	material.emission_energy_multiplier = 1.2
	material.roughness = rough
	return material
