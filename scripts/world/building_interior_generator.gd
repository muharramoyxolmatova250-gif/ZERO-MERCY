extends Node3D
## Procedural, walkable interior stack shared by every generated building.
## Floors have collision; room partitions and furnishings are instanced to keep node counts bounded.
@export var building_size := Vector3(12.0, 24.0, 12.0)
@export var accent_color := Color(0.0, 0.82, 1.0)
@export var building_kind := "home"
@export_range(1, 32, 1) var maximum_floors := 32
@export var floor_height := 3.2

var _seed := 0

func _ready() -> void:
	_seed = int(abs(hash(str(get_parent().name) + str(position))))
	_build_floor_stack()


func _build_floor_stack() -> void:
	var width := maxf(5.0, building_size.x - 1.2)
	var depth := maxf(5.0, building_size.z - 1.2)
	var floors := clampi(int(floor(building_size.y / floor_height)), 1, maximum_floors)
	var floor_transforms: Array[Transform3D] = []
	var wall_transforms: Array[Transform3D] = []
	var furniture_transforms: Array[Transform3D] = []
	var desk_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = _seed
	for floor_index in range(floors):
		var y := float(floor_index) * floor_height
		floor_transforms.append(Transform3D(Basis(), Vector3(0.0, y, 0.0)))
		# Two intersecting room dividers, each split to leave a 1.25 m doorway.
		var divider_z := depth * 0.08
		var segment := maxf(1.0, (width - 1.25) * 0.5)
		wall_transforms.append(Transform3D(Basis(), Vector3(-(segment + 1.25) * 0.5, y + 1.45, divider_z)))
		wall_transforms.append(Transform3D(Basis(), Vector3((segment + 1.25) * 0.5, y + 1.45, divider_z)))
		var side_segment := maxf(1.0, (depth - 1.25) * 0.5)
		var wall_basis := Basis(Vector3.UP, PI * 0.5)
		wall_transforms.append(Transform3D(wall_basis, Vector3(0.0, y + 1.45, -(side_segment + 1.25) * 0.5)))
		wall_transforms.append(Transform3D(wall_basis, Vector3(0.0, y + 1.45, (side_segment + 1.25) * 0.5)))
		# A compact, deterministic furniture layout per floor and building type.
		var bed_or_sofa := Vector3(-width * 0.27, y + 0.42, depth * 0.27)
		var table := Vector3(width * 0.24, y + 0.42, depth * 0.24)
		var storage := Vector3(width * 0.28, y + 0.8, -depth * 0.27)
		furniture_transforms.append(Transform3D(Basis(), bed_or_sofa))
		furniture_transforms.append(Transform3D(Basis(), table))
		furniture_transforms.append(Transform3D(Basis(), storage))
		desk_transforms.append(Transform3D(Basis(), Vector3(-width * 0.25, y + 0.48, -depth * 0.25)))
		light_transforms.append(Transform3D(Basis(), Vector3(0.0, y + 2.82, 0.0)))
	_add_multimesh("InteriorFloorPlates", Vector3(width, 0.16, depth), floor_transforms, _material(Color(0.025, 0.035, 0.052), 0.58, 0.32))
	_add_multimesh("InteriorRoomPartitions", Vector3(width * 0.5, 2.9, 0.12), wall_transforms, _material(Color(0.055, 0.075, 0.095), 0.35, 0.62))
	_add_multimesh("InteriorFurniture", Vector3(2.0, 0.72, 1.25), furniture_transforms, _material(_furniture_color(), 0.12, 0.72))
	_add_multimesh("InteriorWorkstations", Vector3(1.7, 0.95, 0.72), desk_transforms, _material(Color(0.035, 0.055, 0.075), 0.72, 0.28))
	_add_multimesh("InteriorCeilingLights", Vector3(2.4, 0.055, 0.12), light_transforms, _emissive_material(accent_color))
	for floor_index in range(floors):
		var floor_body := StaticBody3D.new()
		floor_body.name = "WalkableFloor_%02d" % floor_index
		floor_body.position = Vector3(0.0, float(floor_index) * floor_height, 0.0)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, 0.16, depth)
		collision.shape = shape
		collision.position.y = -0.08
		floor_body.add_child(collision)
		add_child(floor_body)


func _furniture_color() -> Color:
	match building_kind:
		"home": return Color(0.12, 0.075, 0.065)
		"food": return Color(0.11, 0.095, 0.055)
		"school": return Color(0.045, 0.09, 0.12)
		"work": return Color(0.045, 0.065, 0.09)
		_: return Color(0.07, 0.065, 0.095)


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


func _emissive_material(color: Color) -> StandardMaterial3D:
	var material := _material(color, 0.1, 0.2)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.6
	return material


func _add_multimesh(label: String, mesh_size: Vector3, transforms: Array[Transform3D], material: Material) -> void:
	if transforms.is_empty():
		return
	var box := BoxMesh.new()
	box.size = mesh_size
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = box
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multi
	instance.material_override = material
	add_child(instance)
