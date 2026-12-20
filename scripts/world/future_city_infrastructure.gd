extends Node3D
## Visible corporate, advertising and surveillance infrastructure plus city-wide public events.
@export var district_extent := 260.0
@export var district_id := "district"
@export var district_seed := 2026
@export var event_interval_min := 65.0
@export var event_interval_max := 115.0

var _rng := RandomNumberGenerator.new()
var _event_timer := 0.0
var _public_mood := 0.58
var _corporate_influence := 0.62
var _surveillance_level := 0.72
var _housing_pressure := 0.48
var _event_history: Array[Dictionary] = []
var _event_count := 0

func _ready() -> void:
	_rng.seed = district_seed + int(abs(hash(district_id)))
	_event_timer = _rng.randf_range(event_interval_min, event_interval_max)
	_build_corporate_hub()
	_build_surveillance_network()
	_build_holographic_advertising()
	_build_public_kiosks()

func _process(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = _rng.randf_range(event_interval_min, event_interval_max)
		_simulate_public_event()

func _material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.metallic = 0.72
	result.roughness = 0.24
	if glow:
		result.emission_enabled = true
		result.emission = color
		result.emission_energy_multiplier = 2.1
	return result

func _box(parent: Node3D, label: String, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position = at
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node

func _build_corporate_hub() -> void:
	var extent := district_extent * 0.5
	var tower := Node3D.new()
	tower.name = "CorporateControlTower"
	tower.position = Vector3(-extent * 0.72, 0.0, -extent * 0.72)
	add_child(tower)
	var dark := _material(Color(0.012, 0.022, 0.045))
	var glass := _material(Color(0.015, 0.12, 0.17))
	var cyan := _material(Color(0.0, 0.78, 1.0), true)
	var magenta := _material(Color(1.0, 0.035, 0.28), true)
	_box(tower, "CorporateTowerCore", Vector3(0, 34, 0), Vector3(19, 68, 19), dark)
	_box(tower, "CorporateGlassFacade", Vector3(0, 34, -9.65), Vector3(17, 63, 0.25), glass)
	for floor_index in range(1, 18):
		var y := float(floor_index) * 3.6
		_box(tower, "CorporateFloorBand_%02d" % floor_index, Vector3(0, y, -9.82), Vector3(17, 0.07, 0.12), cyan if floor_index % 3 == 0 else magenta)
	_box(tower, "CorporateMonogram", Vector3(0, 52, -10.0), Vector3(7.0, 2.2, 0.2), cyan)
	var beacon := OmniLight3D.new()
	beacon.position = Vector3(0, 70, 0)
	beacon.light_color = Color(0.0, 0.72, 1.0)
	beacon.light_energy = 2.0
	beacon.omni_range = 32.0
	beacon.shadow_enabled = false
	tower.add_child(beacon)

func _build_surveillance_network() -> void:
	var extent := district_extent * 0.5 - 8.0
	var dark := _material(Color(0.018, 0.028, 0.045))
	var red := _material(Color(1.0, 0.08, 0.18), true)
	var positions := [Vector3(-extent, 0, -extent), Vector3(extent, 0, -extent), Vector3(extent, 0, extent), Vector3(-extent, 0, extent)]
	for index in range(positions.size()):
		var pole := Node3D.new()
		pole.name = "SurveillancePole_%02d" % index
		pole.position = positions[index]
		add_child(pole)
		_box(pole, "CameraMast", Vector3(0, 5.2, 0), Vector3(0.22, 10.4, 0.22), dark)
		_box(pole, "CameraHousing", Vector3(0, 10.0, -0.45), Vector3(0.8, 0.42, 1.0), dark)
		_box(pole, "CameraLens", Vector3(0, 10.0, -0.98), Vector3(0.18, 0.18, 0.08), red)
		_box(pole, "StatusBeacon", Vector3(0, 10.38, -0.45), Vector3(0.14, 0.08, 0.14), red)

func _build_holographic_advertising() -> void:
	var extent := district_extent * 0.5 - 18.0
	var frame := _material(Color(0.012, 0.025, 0.045))
	var ads := [
		[Vector3(-extent, 5.5, 0), Color(0.0, 0.8, 1.0)],
		[Vector3(extent, 5.5, 0), Color(1.0, 0.05, 0.36)],
		[Vector3(0, 5.5, -extent), Color(0.98, 0.58, 0.12)],
		[Vector3(0, 5.5, extent), Color(0.35, 1.0, 0.72)]
	]
	for index in range(ads.size()):
		var entry: Array = ads[index]
		var panel := Node3D.new()
		panel.name = "HoloAdvertisement_%02d" % index
		panel.position = entry[0]
		add_child(panel)
		_box(panel, "DisplayFrame", Vector3.ZERO, Vector3(8.0, 4.2, 0.3), frame)
		_box(panel, "AnimatedAdSurface", Vector3(0, 0, -0.19), Vector3(7.4, 3.6, 0.08), _material(entry[1], true))
		_box(panel, "BrandStrip", Vector3(0, -1.45, -0.25), Vector3(5.8, 0.12, 0.06), _material(Color(0.9, 0.95, 1.0), true))

func _build_public_kiosks() -> void:
	var extent := district_extent * 0.22
	var kiosk_mat := _material(Color(0.025, 0.06, 0.085))
	var screen_mat := _material(Color(0.0, 0.72, 0.88), true)
	for index in range(3):
		var kiosk := Node3D.new()
		kiosk.name = "PublicServiceKiosk_%02d" % index
		kiosk.position = Vector3((float(index) - 1.0) * extent, 0.0, extent * 0.5)
		add_child(kiosk)
		_box(kiosk, "KioskBody", Vector3(0, 1.1, 0), Vector3(1.1, 2.2, 0.72), kiosk_mat)
		_box(kiosk, "PublicServiceScreen", Vector3(0, 1.45, -0.38), Vector3(0.82, 0.9, 0.06), screen_mat)
		_box(kiosk, "PrivacyNoticeLight", Vector3(0, 0.45, -0.39), Vector3(0.5, 0.08, 0.04), _material(Color(1.0, 0.2, 0.12), true))

func _simulate_public_event() -> void:
	var topics := ["surveillance", "data_leak", "corporate_abuse", "layoffs", "price_spike", "housing_crisis", "community_help", "public_service"]
	var weights := [0.14, 0.08, 0.10, 0.13, 0.16, 0.13, 0.14, 0.12]
	var roll := _rng.randf()
	var cumulative := 0.0
	var topic := "public_service"
	for index in range(topics.size()):
		cumulative += float(weights[index])
		if roll <= cumulative:
			topic = topics[index]
			break
	var severity := _rng.randf_range(0.25, 0.82)
	_apply_event(topic, severity)

func _apply_event(topic: String, severity: float) -> void:
	_event_count += 1
	match topic:
		"surveillance", "data_leak", "corporate_abuse":
			_public_mood = clampf(_public_mood - severity * 0.045, 0.0, 1.0)
			_corporate_influence = clampf(_corporate_influence + severity * 0.018, 0.0, 1.0)
			_surveillance_level = clampf(_surveillance_level + severity * 0.012, 0.0, 1.0)
		"layoffs", "price_spike", "housing_crisis":
			_public_mood = clampf(_public_mood - severity * 0.06, 0.0, 1.0)
			_housing_pressure = clampf(_housing_pressure + severity * 0.035, 0.0, 1.0) if topic == "housing_crisis" else _housing_pressure
		"community_help", "public_service":
			_public_mood = clampf(_public_mood + severity * 0.055, 0.0, 1.0)
			_corporate_influence = clampf(_corporate_influence - severity * 0.008, 0.0, 1.0)
	var event := {"id": _event_count, "topic": topic, "severity": severity, "public_mood": _public_mood, "day": Time.get_ticks_msec()}
	_event_history.append(event)
	if _event_history.size() > 24:
		_event_history.pop_front()
	for citizen in get_tree().get_nodes_in_group("city_citizen"):
		if is_instance_valid(citizen) and citizen.has_method("receive_city_event"):
			citizen.call("receive_city_event", topic, severity)
	print("ZERO MERCY city event [", district_id, "]: ", topic, " severity=", snappedf(severity, 0.01))

func get_city_society_snapshot() -> Dictionary:
	return {
		"district_id": district_id,
		"public_mood": _public_mood,
		"corporate_influence": _corporate_influence,
		"surveillance_level": _surveillance_level,
		"housing_pressure": _housing_pressure,
		"event_count": _event_count,
		"recent_events": _event_history.duplicate(true)
	}
