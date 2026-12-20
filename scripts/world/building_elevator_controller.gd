extends Node3D
## Working multi-floor elevator interaction. Press E while inside an elevator lobby.
@export var building_size := Vector3(12.0, 24.0, 12.0)
@export var floor_height := 3.2
@export_range(1, 32, 1) var floor_count := 1

var _nearby_body: Node3D
var _nearby_floor := -1
var _areas: Array[Area3D] = []
var _prompt: Label3D

func _ready() -> void:
	_create_floor_sensors()


func _unhandled_input(event: InputEvent) -> void:
	if _nearby_body == null or not is_instance_valid(_nearby_body):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		var next_floor := (_nearby_floor + 1) % maxi(1, floor_count)
		var room_width := minf(building_size.x * 0.72, 9.0)
		var room_depth := minf(building_size.z * 0.72, 8.0)
		var lobby_center_z := -building_size.z * 0.5 + room_depth * 0.5 + 0.55
		var x := room_width * 0.31
		var z := lobby_center_z + room_depth * 0.5 - 1.5
		_nearby_body.global_position = to_global(Vector3(x, float(next_floor) * floor_height + 1.0, z))
		_nearby_floor = next_floor
		_update_prompt()
		get_viewport().set_input_as_handled()


func _create_floor_sensors() -> void:
	floor_count = clampi(floor_count, 1, 32)
	for floor_index in range(floor_count):
		var area := Area3D.new()
		area.name = "ElevatorSensor_%02d" % floor_index
		var room_width := minf(building_size.x * 0.72, 9.0)
		var room_depth := minf(building_size.z * 0.72, 8.0)
		var lobby_center_z := -building_size.z * 0.5 + room_depth * 0.5 + 0.55
		var elevator_z := lobby_center_z + room_depth * 0.5 - 1.5
		area.position = Vector3(room_width * 0.31, float(floor_index) * floor_height + 1.1, elevator_z)
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.4, 2.4, 2.8)
		collision.shape = shape
		area.add_child(collision)
		area.body_entered.connect(_on_body_entered.bind(floor_index))
		area.body_exited.connect(_on_body_exited.bind(floor_index))
		add_child(area)
		_areas.append(area)
	_prompt = Label3D.new()
	_prompt.name = "ElevatorPrompt"
	_prompt.text = "E  |  NEXT FLOOR"
	_prompt.font_size = 32
	_prompt.pixel_size = 0.006
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.modulate = Color(0.0, 0.9, 1.0)
	var room_width := minf(building_size.x * 0.72, 9.0)
	var room_depth := minf(building_size.z * 0.72, 8.0)
	var lobby_center_z := -building_size.z * 0.5 + room_depth * 0.5 + 0.55
	_prompt.position = Vector3(room_width * 0.31, 2.8, lobby_center_z + room_depth * 0.5 - 1.5)
	_prompt.visible = false
	add_child(_prompt)


func _on_body_entered(body: Node3D, floor_index: int) -> void:
	if not body.is_in_group("player") and body.name != "Dara":
		return
	_nearby_body = body
	_nearby_floor = floor_index
	_update_prompt()


func _on_body_exited(body: Node3D, floor_index: int) -> void:
	if body == _nearby_body and floor_index == _nearby_floor:
		_nearby_body = null
		_nearby_floor = -1
		_prompt.visible = false


func _update_prompt() -> void:
	if _prompt == null:
		return
	_prompt.visible = _nearby_body != null
	if _nearby_floor >= 0:
		_prompt.text = "E  |  FLOOR %d → %d" % [_nearby_floor + 1, (_nearby_floor + 1) % floor_count + 1]
		_prompt.position.y = float(_nearby_floor) * floor_height + 2.8
