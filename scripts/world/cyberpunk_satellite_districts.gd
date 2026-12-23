extends Node3D
## Batched satellite megadistricts extending the playable city beyond its central core.
## Distant architecture is visual-only: it avoids hundreds of extra physics bodies.
@export var district_radius := 2180.0
@export var district_spacing := 185.0
@export_range(2, 8, 1) var blocks_per_axis := 5
@export var seed_value := 20261223

var _rng := RandomNumberGenerator.new()
var _tower_transforms: Array[Transform3D] = []
var _crown_transforms: Array[Transform3D] = []
var _cyan_fin_transforms: Array[Transform3D] = []
var _pink_fin_transforms: Array[Transform3D] = []
var _window_band_transforms: Array[Transform3D] = []

func _ready() -> void:
	_rng.seed = seed_value
	_build_district_roads()
	_build_city_connector_arterials()
	_build_satellite_towers()
	_add_batch("SatelliteMegatowerShells", _tower_transforms, _mat(Color(0.018, 0.032, 0.055), 0.82, 0.24))
	_add_batch("IlluminatedTowerCrowns", _crown_transforms, _emissive(Color(0.0, 0.62, 0.92)))
	_add_batch("CyanVerticalFacadeFins", _cyan_fin_transforms, _emissive(Color(0.0, 0.78, 1.0)))
	_add_batch("MagentaVerticalFacadeFins", _pink_fin_transforms, _emissive(Color(1.0, 0.035, 0.32)))
	_add_batch("HorizontalWindowBands", _window_band_transforms, _emissive(Color(0.08, 0.42, 0.58)))

func _build_district_roads() -> void:
	var centers := [
		Vector2(district_radius, 0.0),
		Vector2(-district_radius, 0.0),
		Vector2(0.0, district_radius),
		Vector2(0.0, -district_radius)
	]
	var road_material := _mat(Color(0.009, 0.018, 0.032), 0.55, 0.18)
	var rail_cyan := _emissive(Color(0.0, 0.55, 0.82))
	var rail_pink := _emissive(Color(0.8, 0.025, 0.24))
	var extent := float(blocks_per_axis) * district_spacing
	for index in range(centers.size()):
		var center: Vector2 = centers[index]
		var road_root := Node3D.new()
		road_root.name = "SatelliteRoadNetwork_%02d" % index
		add_child(road_root)
		for street in range(blocks_per_axis + 1):
			var offset := (float(street) - float(blocks_per_axis) * 0.5) * district_spacing
			_add_road(road_root, Vector3(center.x + offset, -0.12, center.y), Vector3(15.0, 0.3, extent + 15.0), road_material)
			_add_road(road_root, Vector3(center.x, -0.12, center.y + offset), Vector3(extent + 15.0, 0.3, 15.0), road_material)
			_add_road(road_root, Vector3(center.x + offset - 7.0, 0.08, center.y), Vector3(0.18, 0.08, extent + 15.0), rail_cyan)
			_add_road(road_root, Vector3(center.x, 0.08, center.y + offset + 7.0), Vector3(extent + 15.0, 0.08, 0.18), rail_pink)


func _build_city_connector_arterials() -> void:
	# Four continuous surface arterials physically join the central city to each
	# satellite megadistrict. Their ends overlap both road grids by design.
	var connector_root := Node3D.new()
	connector_root.name = "CentralCityConnectorArterials"
	add_child(connector_root)
	var asphalt := _mat(Color(0.008, 0.016, 0.028), 0.62, 0.16)
	var cyan := _emissive(Color(0.0, 0.62, 0.92))
	var pink := _emissive(Color(0.92, 0.025, 0.3))
	var length := district_radius + 260.0
	var midpoint := district_radius * 0.5
	var directions := [
		Vector2(1.0, 0.0),
		Vector2(-1.0, 0.0),
		Vector2(0.0, 1.0),
		Vector2(0.0, -1.0)
	]
	for index in range(directions.size()):
		var direction: Vector2 = directions[index]
		var center: Vector3 = Vector3(direction.x * midpoint, -0.04, direction.y * midpoint)
		var along_x := absf(direction.x) > 0.5
		var road_size := Vector3(length, 0.34, 38.0) if along_x else Vector3(38.0, 0.34, length)
		var rail_a := Vector3(center.x, 0.18, center.z)
		var rail_b := rail_a
		if along_x:
			rail_a.z -= 18.0
			rail_b.z += 18.0
		else:
			rail_a.x -= 18.0
			rail_b.x += 18.0
		_add_road(connector_root, center, road_size, asphalt)
		_add_road(connector_root, rail_a, Vector3(length, 0.10, 0.24) if along_x else Vector3(0.24, 0.10, length), cyan)
		_add_road(connector_root, rail_b, Vector3(length, 0.10, 0.24) if along_x else Vector3(0.24, 0.10, length), pink)
		var median_center := center
		median_center.y += 0.14
		_add_road(connector_root, median_center, Vector3(length, 0.12, 0.32) if along_x else Vector3(0.32, 0.12, length), _emissive(Color(0.08, 0.22, 0.32)))

func _build_satellite_towers() -> void:
	var centers := [
		Vector2(district_radius, 0.0),
		Vector2(-district_radius, 0.0),
		Vector2(0.0, district_radius),
		Vector2(0.0, -district_radius)
	]
	for district_index in range(centers.size()):
		var center: Vector2 = centers[district_index]
		for x in range(blocks_per_axis):
			for z in range(blocks_per_axis):
				var block_x: float = center.x + (float(x) - float(blocks_per_axis - 1) * 0.5) * district_spacing
				var block_z: float = center.y + (float(z) - float(blocks_per_axis - 1) * 0.5) * district_spacing
				var count := _rng.randi_range(2, 4)
				for tower_index in range(count):
					var width := _rng.randf_range(24.0, 48.0)
					var depth := _rng.randf_range(22.0, 44.0)
					var height := _rng.randf_range(48.0, 225.0)
					var px: float = block_x + _rng.randf_range(-48.0, 48.0)
					var pz: float = block_z + _rng.randf_range(-48.0, 48.0)
					var base := Vector3(px, height * 0.5, pz)
					_tower_transforms.append(_transform(base, Vector3(width, height, depth)))
					_crown_transforms.append(_transform(Vector3(px, height + 0.55, pz), Vector3(width * 0.78, 0.8, depth * 0.78)))
					var fin_x := -1.0 if (tower_index + x + district_index) % 2 == 0 else 1.0
					var fin_color_cyan := (tower_index + z) % 2 == 0
					var fin := _transform(Vector3(px + fin_x * width * 0.43, height * 0.5, pz - depth * 0.505), Vector3(0.65, height * 0.82, 0.22))
					if fin_color_cyan:
						_cyan_fin_transforms.append(fin)
					else:
						_pink_fin_transforms.append(fin)
					var bands := clampi(int(height / 14.0), 2, 14)
					for band in range(bands):
						var y := 5.0 + float(band) * (height - 10.0) / float(maxi(1, bands - 1))
						_window_band_transforms.append(_transform(Vector3(px, y, pz - depth * 0.512), Vector3(width * 0.76, 0.28, 0.16)))

func _transform(origin: Vector3, scale: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(scale), origin)

func _add_road(parent: Node3D, origin: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = origin
	parent.add_child(visual)

func _add_batch(label: String, transforms: Array[Transform3D], material: Material) -> void:
	if transforms.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multi
	instance.material_override = material
	add_child(instance)

func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _emissive(color: Color) -> StandardMaterial3D:
	var material := _mat(color, 0.12, 0.2)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.7
	return material
