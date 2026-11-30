extends Node3D
## Lightweight emergency responder dispatched from a reported city incident.
@export var case_id := ""
@export var incident_kind := "unknown"
@export var target_position := Vector3.ZERO
@export var response_speed := 4.5
@export var arrival_radius := 2.2
@export var search_position := Vector3.ZERO
@export var has_suspect_lead := false
var _arrived := false
var _hold_timer := 0.0
var _phase := "en_route"
var _search_timer := 0.0
var _search_index := 0
var _search_target := Vector3.ZERO
var _visual: MeshInstance3D
var _light: OmniLight3D

func _ready() -> void:
	add_to_group("city_response_unit")
	_build_visual()

func _build_visual() -> void:
	_visual = MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.75
	_visual.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.025, 0.08, 0.12)
	material.metallic = 0.72
	material.roughness = 0.28
	material.emission_enabled = true
	material.emission = Color(0.0, 0.65, 1.0)
	material.emission_energy_multiplier = 0.65
	_visual.material_override = material
	_visual.position.y = 0.9
	add_child(_visual)
	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.65, 0.0)
	_light.light_color = Color(0.0, 0.65, 1.0)
	_light.light_energy = 0.7
	_light.omni_range = 4.0
	add_child(_light)

func _process(delta: float) -> void:
	if _phase == "scene_review":
		_hold_timer += delta
		if _hold_timer >= 5.0:
			if has_suspect_lead:
				_phase = "search_last_seen"
				_hold_timer = 0.0
			else:
				queue_free()
		return
	if _phase == "search_last_seen":
		if _search_target == Vector3.ZERO or global_position.distance_to(_search_target) <= 1.0:
			_search_timer += delta
			if _search_timer >= 0.65:
				_search_timer = 0.0
				_search_index += 1
				var angle := float(_search_index) * 2.399963
				var radius := 3.0 + float(_search_index % 5) * 2.0
				_search_target = search_position + Vector3(cos(angle), 0.0, sin(angle)) * radius
				if _search_index >= 8:
					queue_free()
					return
		var search_destination := _search_target
		search_destination.y = global_position.y
		var search_offset := search_destination - global_position
		if search_offset.length() > 0.05:
			var search_direction := search_offset.normalized()
			global_position += search_direction * response_speed * delta
			look_at(global_position + search_direction, Vector3.UP)
		return
	var destination := target_position
	destination.y = global_position.y
	var offset := destination - global_position
	if offset.length() <= arrival_radius:
		_phase = "scene_review"
		_hold_timer = 0.0
		_arrived = true
		_visual.rotation_degrees.z = -8.0
		return
	var direction := offset.normalized()
	global_position += direction * response_speed * delta
	if direction.length_squared() > 0.001:
		look_at(global_position + direction, Vector3.UP)

func get_response_snapshot() -> Dictionary:
	return {"case_id": case_id, "incident_kind": incident_kind, "phase": _phase, "arrived": _arrived, "searching_last_seen": _phase == "search_last_seen", "target": target_position}
