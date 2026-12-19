extends Node3D
## Runtime procedural Earth-tile streamer for ZERO MERCY.
## Converts deterministic tile descriptors into lightweight playable 3D blockout.
## Synthetic terrain is explicitly not measured DEM; roads/buildings are fictional.

const PROVIDER = preload("res://scripts/world/procedural_tile_provider.gd")
const GRID_COLUMNS := 3600
const GRID_ROWS := 1800
const TILE_METERS := 4000.0
const ANCHOR_LON := 72.3
const ANCHOR_LAT := 40.7
const LOAD_RADIUS := 1
const UNLOAD_RADIUS := 2
const MAX_NEW_PER_FRAME := 1

var target: Node3D
var loaded: Dictionary = {}
var last_center := Vector2i(999999, 999999)
var road_material: StandardMaterial3D
var ground_material: StandardMaterial3D
var building_materials: Array[StandardMaterial3D] = []

func _ready() -> void:
    road_material = _mat(Color(0.018, 0.026, 0.045), Color(0.0, 0.20, 0.34), 0.7)
    ground_material = _mat(Color(0.012, 0.018, 0.03), Color(0.0, 0.035, 0.07), 0.2)
    for c in [Color(0.035,0.055,0.09), Color(0.07,0.035,0.095), Color(0.035,0.075,0.09)]:
        building_materials.append(_mat(c, c * 0.35, 0.35))
    target = get_node_or_null("../Dara") as Node3D

func _process(_delta: float) -> void:
    if not is_instance_valid(target):
        target = get_node_or_null("../Dara") as Node3D
        if target == null:
            return
    var center := Vector2i(floori(target.global_position.x / TILE_METERS), floori(target.global_position.z / TILE_METERS))
    if center != last_center:
        last_center = center
        _refresh(center)
    _load_one()

func _refresh(center: Vector2i) -> void:
    for dz in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
        for dx in range(-LOAD_RADIUS, LOAD_RADIUS + 1):
            var key := Vector2i(center.x + dx, center.y + dz)
            if not loaded.has(key):
                loaded[key] = {"state":"queued"}
    for key in loaded.keys():
        if maxi(abs(key.x-center.x), abs(key.y-center.y)) > UNLOAD_RADIUS:
            var node: Node3D = loaded[key].get("node")
            if is_instance_valid(node):
                node.queue_free()
            loaded.erase(key)

func _load_one() -> void:
    var center := last_center
    var candidates: Array[Vector2i] = []
    for key in loaded.keys():
        if loaded[key].get("state") == "queued":
            candidates.append(key)
    candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
        return Vector2(a-center).length_squared() < Vector2(b-center).length_squared()
    )
    if candidates.is_empty():
        return
    var key := candidates[0]
    var tile_id := _tile_id_for_chunk(key)
    if tile_id < 0 or tile_id >= PROVIDER.TILE_COUNT:
        loaded[key] = {"state":"done"}
        return
    var data: Dictionary = PROVIDER.get_tile(tile_id, 5)
    var chunk := _build_chunk(data, key)
    add_child(chunk)
    loaded[key] = {"state":"loaded", "node":chunk, "tile_id":tile_id}

func _tile_id_for_chunk(chunk: Vector2i) -> int:
    var anchor_x := clampi(floori((ANCHOR_LON + 180.0) / 0.1), 0, GRID_COLUMNS-1)
    var anchor_y := clampi(floori((ANCHOR_LAT + 90.0) / 0.1), 0, GRID_ROWS-1)
    var gx := anchor_x + chunk.x
    var gy := anchor_y - chunk.y
    if gx < 0 or gx >= GRID_COLUMNS or gy < 0 or gy >= GRID_ROWS:
        return -1
    return gy * GRID_COLUMNS + gx

func _build_chunk(data: Dictionary, coord: Vector2i) -> Node3D:
    var root := Node3D.new()
    root.name = "CyberTile_%d" % int(data.get("tile_id", -1))
    root.position = Vector3(coord.x * TILE_METERS, 0.0, coord.y * TILE_METERS)
    _add_box(root, "Ground", Vector3.ZERO, Vector3(TILE_METERS, 1.0, TILE_METERS), ground_material, true)
    # Two broad avenues form a navigable street grid and connect at tile borders.
    _add_box(root, "NorthSouthAvenue", Vector3(0,0.56,0), Vector3(30,0.12,TILE_METERS), road_material, false)
    _add_box(root, "EastWestAvenue", Vector3(0,0.58,0), Vector3(TILE_METERS,0.12,30), road_material, false)
    _add_neon_line(root, Vector3(-14,0.66,-TILE_METERS*0.5), Vector3(-14,0.66,TILE_METERS*0.5), Color(0.0,0.8,1.0))
    _add_neon_line(root, Vector3(-TILE_METERS*0.5,0.68,14), Vector3(TILE_METERS*0.5,0.68,14), Color(1.0,0.05,0.42))
    var buildings: Array = data.get("building_seeds", [])
    for i in range(buildings.size()):
        var b: Dictionary = buildings[i]
        var floors := int(b.get("floors", 8))
        var height := maxf(8.0, float(floors) * 3.6)
        var width := 34.0 + float(int(b.get("seed", i)) % 48)
        var depth := 34.0 + float((int(b.get("seed", i)) >> 4) % 48)
        var px := (float(b.get("u",0.5))-0.5) * (TILE_METERS-180.0)
        var pz := (float(b.get("v",0.5))-0.5) * (TILE_METERS-180.0)
        if absf(px) < 65.0 or absf(pz) < 65.0:
            continue
        var material := building_materials[i % building_materials.size()]
        _add_box(root, "Tower_%02d" % i, Vector3(px,height*0.5+1.0,pz), Vector3(width,height,depth), material, true)
        _add_box(root, "RoofGlow_%02d" % i, Vector3(px,height+1.6,pz), Vector3(width*0.82,1.2,depth*0.82), _neon_material(i), false)
    return root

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
    var length := a.distance_to(b)
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.7,0.25,length)
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = _mat(color, color * 2.0, 0.2)
    visual.position = (a+b)*0.5
    visual.rotation.y = atan2((b-a).x, (b-a).z)
    parent.add_child(visual)

func _neon_material(index: int) -> StandardMaterial3D:
    return _mat(Color(0.015,0.045,0.07), Color(0.0,0.45,0.8) if index % 2 == 0 else Color(0.75,0.02,0.25), 0.25)

func _mat(albedo: Color, emission: Color, rough: float) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = albedo
    m.emission_enabled = true
    m.emission = emission
    m.emission_energy_multiplier = 1.2
    m.roughness = rough
    return m
