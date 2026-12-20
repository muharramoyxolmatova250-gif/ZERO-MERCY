extends Node3D
## Seeded, instanced interior architecture with room themes for generated buildings.
## Geometry is intentionally batched with MultiMesh; floor collision remains per-level.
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
	var primary_transforms: Array[Transform3D] = []
	var secondary_transforms: Array[Transform3D] = []
	var seating_transforms: Array[Transform3D] = []
	var screen_transforms: Array[Transform3D] = []
	var storage_transforms: Array[Transform3D] = []
	var light_transforms: Array[Transform3D] = []
	var trim_transforms: Array[Transform3D] = []
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = _seed

	for floor_index in range(floors):
		var y := float(floor_index) * floor_height
		floor_transforms.append(Transform3D(Basis(), Vector3(0.0, y, 0.0)))
		# Room dividers are visual partitions with deliberately open passages.
		var divider_z := depth * 0.08
		var segment := maxf(1.0, (width - 1.25) * 0.5)
		wall_transforms.append(Transform3D(Basis(), Vector3(-(segment + 1.25) * 0.5, y + 1.45, divider_z)))
		wall_transforms.append(Transform3D(Basis(), Vector3((segment + 1.25) * 0.5, y + 1.45, divider_z)))
		var side_segment := maxf(1.0, (depth - 1.25) * 0.5)
		var wall_basis := Basis(Vector3.UP, PI * 0.5)
		wall_transforms.append(Transform3D(wall_basis, Vector3(0.0, y + 1.45, -(side_segment + 1.25) * 0.5)))
		wall_transforms.append(Transform3D(wall_basis, Vector3(0.0, y + 1.45, (side_segment + 1.25) * 0.5)))

		# Room contents vary by building purpose instead of repeating one generic set.
		match building_kind:
			"home", "family":
				primary_transforms.append(_at(Vector3(-width * 0.27, y + 0.34, depth * 0.27), local_rng.randf_range(-0.08, 0.08)))
				secondary_transforms.append(_at(Vector3(width * 0.23, y + 0.42, depth * 0.22), 0.0))
				seating_transforms.append(_at(Vector3(width * 0.23, y + 0.24, depth * 0.02), 0.0))
				storage_transforms.append(_at(Vector3(width * 0.29, y + 0.82, -depth * 0.27), 0.0))
				screen_transforms.append(_at(Vector3(-width * 0.02, y + 1.25, -depth * 0.39), 0.0))
			"work":
				primary_transforms.append(_at(Vector3(-width * 0.25, y + 0.5, -depth * 0.25), 0.0))
				primary_transforms.append(_at(Vector3(width * 0.25, y + 0.5, depth * 0.2), PI))
				secondary_transforms.append(_at(Vector3(0.0, y + 0.5, 0.0), 0.0))
				seating_transforms.append(_at(Vector3(-width * 0.25, y + 0.24, -depth * 0.08), 0.0))
				seating_transforms.append(_at(Vector3(width * 0.25, y + 0.24, depth * 0.36), PI))
				storage_transforms.append(_at(Vector3(width * 0.34, y + 0.9, -depth * 0.34), 0.0))
				screen_transforms.append(_at(Vector3(0.0, y + 1.5, -depth * 0.4), 0.0))
			"food":
				primary_transforms.append(_at(Vector3(0.0, y + 0.52, -depth * 0.3), 0.0))
				secondary_transforms.append(_at(Vector3(-width * 0.22, y + 0.4, depth * 0.16), 0.0))
				secondary_transforms.append(_at(Vector3(width * 0.22, y + 0.4, depth * 0.16), 0.0))
				for side in [-1.0, 1.0]:
					seating_transforms.append(_at(Vector3(side * width * 0.22, y + 0.24, depth * 0.34), 0.0))
				storage_transforms.append(_at(Vector3(width * 0.34, y + 0.8, -depth * 0.08), 0.0))
				screen_transforms.append(_at(Vector3(0.0, y + 1.55, -depth * 0.4), 0.0))
			"school":
				for row in range(2):
					for column in range(2):
						var px := (float(column) - 0.5) * width * 0.42
						var pz := (float(row) - 0.5) * depth * 0.42
						primary_transforms.append(_at(Vector3(px, y + 0.48, pz), 0.0))
						seating_transforms.append(_at(Vector3(px, y + 0.24, pz + 0.65), 0.0))
				secondary_transforms.append(_at(Vector3(0.0, y + 0.52, -depth * 0.34), 0.0))
				screen_transforms.append(_at(Vector3(0.0, y + 1.5, -depth * 0.42), 0.0))
				storage_transforms.append(_at(Vector3(width * 0.35, y + 0.9, depth * 0.28), 0.0))
			_:
				primary_transforms.append(_at(Vector3(-width * 0.25, y + 0.45, depth * 0.22), 0.0))
				secondary_transforms.append(_at(Vector3(width * 0.24, y + 0.45, -depth * 0.22), 0.0))
				seating_transforms.append(_at(Vector3(0.0, y + 0.24, depth * 0.34), 0.0))
				storage_transforms.append(_at(Vector3(width * 0.34, y + 0.82, -depth * 0.34), 0.0))
				screen_transforms.append(_at(Vector3(0.0, y + 1.45, -depth * 0.4), 0.0))

		light_transforms.append(_at(Vector3(0.0, y + 2.82, 0.0), 0.0))
		trim_transforms.append(_at(Vector3(0.0, y + 2.68, -depth * 0.42), 0.0))

	_add_multimesh("InteriorFloorPlates", Vector3(width, 0.16, depth), floor_transforms, _material(Color(0.025, 0.035, 0.052), 0.58, 0.32))
	_add_multimesh("InteriorRoomPartitions", Vector3(width * 0.5, 2.9, 0.12), wall_transforms, _material(Color(0.055, 0.075, 0.095), 0.35, 0.62))
	_add_multimesh("PurposeSpecificFixtures", _primary_size(), primary_transforms, _material(_primary_color(), 0.42, 0.38))
	_add_multimesh("SecondaryRoomFixtures", _secondary_size(), secondary_transforms, _material(_secondary_color(), 0.28, 0.52))
	_add_multimesh("SeatsAndChairs", Vector3(0.72, 0.48, 0.72), seating_transforms, _material(Color(0.045, 0.06, 0.08), 0.18, 0.7))
	_add_multimesh("WallDisplays", Vector3(1.45, 0.9, 0.09), screen_transforms, _emissive_material(accent_color))
	_add_multimesh("StorageAndCabinets", Vector3(0.8, 1.65, 0.55), storage_transforms, _material(Color(0.035, 0.05, 0.07), 0.48, 0.42))
	_add_multimesh("CeilingNeonLights", Vector3(2.4, 0.055, 0.12), light_transforms, _emissive_material(accent_color))
	_add_multimesh("RoomAccentStrips", Vector3(width * 0.72, 0.035, 0.055), trim_transforms, _emissive_material(accent_color))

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


func _at(point: Vector3, rotation_y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rotation_y), point)


func _primary_size() -> Vector3:
	match building_kind:
		"home", "family": return Vector3(2.0, 0.62, 1.25) # bed / sofa
		"work": return Vector3(1.8, 0.82, 0.82) # workstation
		"food": return Vector3(2.6, 1.0, 0.72) # service counter
		"school": return Vector3(1.35, 0.78, 0.82) # student desk
		_: return Vector3(1.8, 0.72, 1.0)


func _secondary_size() -> Vector3:
	match building_kind:
		"home", "family": return Vector3(1.2, 0.72, 0.9) # dining table
		"work": return Vector3(2.4, 0.72, 1.2) # meeting table
		"food": return Vector3(1.65, 0.72, 1.0) # dining table
		"school": return Vector3(2.8, 0.78, 0.5) # teaching desk
		_: return Vector3(1.5, 0.72, 1.0)


func _primary_color() -> Color:
	match building_kind:
		"home", "family": return Color(0.12, 0.075, 0.065)
		"work": return Color(0.035, 0.065, 0.09)
		"food": return Color(0.12, 0.065, 0.035)
		"school": return Color(0.045, 0.09, 0.12)
		_: return Color(0.07, 0.065, 0.095)


func _secondary_color() -> Color:
	match building_kind:
		"home", "family": return Color(0.16, 0.105, 0.07)
		"work": return Color(0.055, 0.075, 0.095)
		"food": return Color(0.095, 0.055, 0.04)
		"school": return Color(0.06, 0.11, 0.14)
		_: return Color(0.085, 0.075, 0.11)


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
