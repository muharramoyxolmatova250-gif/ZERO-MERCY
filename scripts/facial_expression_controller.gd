extends Node
class_name FacialExpressionController
## Lightweight facial performance driver for imported characters with blend shapes.
## Expected names are common ARKit-style channels; missing channels are safely ignored.

@export var face_mesh_path: NodePath = NodePath("../FaceMesh")
@export var blink_interval_min := 2.0
@export var blink_interval_max := 5.5
@export_range(0.0, 1.0, 0.01) var expression_blend_speed := 10.0
@export_range(0.0, 1.0, 0.01) var speech_intensity := 0.35

var _face_mesh: MeshInstance3D
var _shape_indices: Dictionary = {}
var _shape_values: Dictionary = {}
var _target_values: Dictionary = {}
var _blink_timer := 0.0
var _blink_phase := 0.0
var _speaking := false
var _speech_time := 0.0
var current_expression: StringName = &"neutral"

func _ready() -> void:
	_face_mesh = get_node_or_null(face_mesh_path) as MeshInstance3D
	_cache_blend_shapes()
	_schedule_blink()

func _process(delta: float) -> void:
	if _face_mesh == null or _shape_indices.is_empty():
		return
	_blink_timer -= delta
	if _blink_timer <= 0.0 and _blink_phase <= 0.0:
		_blink_phase = 1.0
	if _blink_phase > 0.0:
		_blink_phase = maxf(0.0, _blink_phase - delta * 8.0)
		var blink_weight := sin((1.0 - _blink_phase) * PI)
		_set_target("eyeBlinkLeft", blink_weight)
		_set_target("eyeBlinkRight", blink_weight)
		if _blink_phase <= 0.0:
			_schedule_blink()
	if _speaking:
		_speech_time += delta * 11.0
		_set_target("jawOpen", absf(sin(_speech_time)) * speech_intensity)
	else:
		_set_target("jawOpen", 0.0)
	var blend := clampf(delta * expression_blend_speed, 0.0, 1.0)
	for shape_name in _target_values:
		var target := float(_target_values[shape_name])
		var current := float(_shape_values.get(shape_name, 0.0))
		current = lerpf(current, target, blend)
		_shape_values[shape_name] = current
		_face_mesh.set_blend_shape_value(int(_shape_indices[shape_name]), current)

func set_expression(expression: StringName, intensity: float = 1.0) -> void:
	current_expression = expression
	var amount := clampf(intensity, 0.0, 1.0)
	for key in ["browDownLeft", "browDownRight", "mouthSmileLeft", "mouthSmileRight", "mouthFrownLeft", "mouthFrownRight", "eyeWideLeft", "eyeWideRight"]:
		_set_target(key, 0.0)
	match expression:
		&"focused", &"combat":
			_set_target("browDownLeft", amount * 0.65)
			_set_target("browDownRight", amount * 0.65)
			_set_target("eyeWideLeft", amount * 0.12)
			_set_target("eyeWideRight", amount * 0.12)
		&"fear", &"surprised":
			_set_target("eyeWideLeft", amount * 0.8)
			_set_target("eyeWideRight", amount * 0.8)
			_set_target("jawOpen", amount * 0.22)
		&"happy":
			_set_target("mouthSmileLeft", amount * 0.8)
			_set_target("mouthSmileRight", amount * 0.8)
		&"angry":
			_set_target("browDownLeft", amount)
			_set_target("browDownRight", amount)
			_set_target("mouthFrownLeft", amount * 0.45)
			_set_target("mouthFrownRight", amount * 0.45)
		&"sad":
			_set_target("mouthFrownLeft", amount * 0.65)
			_set_target("mouthFrownRight", amount * 0.65)

func set_speaking(enabled: bool) -> void:
	_speaking = enabled
	if not enabled:
		_set_target("jawOpen", 0.0)

func set_blink() -> void:
	_blink_phase = 1.0

func _cache_blend_shapes() -> void:
	_shape_indices.clear()
	if _face_mesh == null or not (_face_mesh.mesh is ArrayMesh):
		return
	var mesh := _face_mesh.mesh as ArrayMesh
	for index in range(mesh.get_blend_shape_count()):
		var shape_name := StringName(mesh.get_blend_shape_name(index))
		_shape_indices[shape_name] = index
		_shape_values[shape_name] = 0.0
		_target_values[shape_name] = 0.0

func _set_target(shape_name: String, value: float) -> void:
	var key := StringName(shape_name)
	if _shape_indices.has(key):
		_target_values[key] = clampf(value, 0.0, 1.0)

func _schedule_blink() -> void:
	_blink_timer = randf_range(minf(blink_interval_min, blink_interval_max), maxf(blink_interval_min, blink_interval_max))
