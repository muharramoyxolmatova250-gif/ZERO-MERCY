extends Node3D
## Automatic proximity door: NPCs and the player can pass through every generated entrance.
@export var building_size := Vector3(12.0, 24.0, 12.0)
@export var door_width := 2.2
@export var door_height := 3.0
@export var open_angle_degrees := 92.0
@export var open_speed := 5.0

var _occupants := 0
var _door_body: StaticBody3D
var _hinge: Node3D
var _target_angle := 0.0
var _area: Area3D

func _ready() -> void:
	_create_door()
	_create_sensor()


var _scan_elapsed := 0.0

func _process(delta: float) -> void:
	_scan_elapsed += delta
	if _scan_elapsed >= 0.2:
		_scan_elapsed = 0.0
		var doorway := to_global(Vector3(0.0, 1.4, -building_size.z * 0.5 - 1.1))
		var actor_nearby := false
		for group_name in ["city_citizen", "player"]:
			for actor in get_tree().get_nodes_in_group(group_name):
				if actor is Node3D and actor != self and actor.global_position.distance_to(doorway) < 2.8:
					actor_nearby = true
					break
			if actor_nearby:
				break
		if actor_nearby or _occupants > 0:
			_target_angle = open_angle_degrees
		else:
			_target_angle = 0.0
	if _hinge == null:
		return
	var target := deg_to_rad(_target_angle)
	_hinge.rotation.y = lerp_angle(_hinge.rotation.y, target, clampf(delta * open_speed, 0.0, 1.0))


func _create_door() -> void:
	var front_z := -building_size.z * 0.5 - 0.13
	_hinge = Node3D.new()
	_hinge.name = "AutomaticDoorHinge"
	_hinge.position = Vector3(-door_width * 0.5, 0.0, front_z)
	add_child(_hinge)
	_door_body = StaticBody3D.new()
	_door_body.name = "DoorLeaf"
	_door_body.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	_hinge.add_child(_door_body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(door_width, door_height, 0.12)
	shape.shape = box
	_door_body.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.018, 0.11, 0.16, 0.82)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.metallic = 0.72
	material.roughness = 0.12
	material.emission_enabled = true
	material.emission = Color(0.0, 0.42, 0.62)
	material.emission_energy_multiplier = 0.45
	visual.material_override = material
	_door_body.add_child(visual)


func _create_sensor() -> void:
	_area = Area3D.new()
	_area.name = "DoorProximitySensor"
	_area.position = Vector3(0.0, 1.5, -building_size.z * 0.5 - 1.25)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(door_width + 2.2, 3.0, 2.8)
	shape.shape = box
	_area.add_child(shape)
	_area.body_entered.connect(_on_body_entered)
	_area.body_exited.connect(_on_body_exited)
	add_child(_area)


func _on_body_entered(_body: Node3D) -> void:
	_occupants += 1
	_target_angle = open_angle_degrees


func _on_body_exited(_body: Node3D) -> void:
	_occupants = maxi(0, _occupants - 1)
	if _occupants == 0:
		_target_angle = 0.0
