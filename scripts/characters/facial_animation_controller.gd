extends Node
class_name ZeroMercyFacialAnimationController
## Blend-shape driver for imported character face meshes.
## Requires a facial mesh with blend shapes authored by the character asset.

@export var face_mesh_path: NodePath
@export var automatic_blink := true
@export_range(1.5, 12.0, 0.1) var blink_interval_seconds := 4.2
@export_range(0.04, 0.2, 0.01) var blink_duration_seconds := 0.09

const EXPRESSIONS := {
	"neutral": {},
	"happy": {"mouth_smile": 0.72, "brow_inner_up": 0.18},
	"angry": {"brow_down": 0.78, "mouth_frown": 0.22},
	"sad": {"brow_inner_up": 0.62, "mouth_frown": 0.58},
	"surprised": {"jaw_open": 0.72, "brow_inner_up": 0.82, "eye_wide": 0.55},
	"fear": {"brow_inner_up": 0.72, "eye_wide": 0.82, "jaw_open": 0.28}
}

var _face: MeshInstance3D
var _shape_indices: Dictionary = {}
var _expression_values: Dictionary = {}
var _expression_time_left := 0.0
var _blink_phase := -1.0
var _blink_timer := 2.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_face = get_node_or_null(face_mesh_path) as MeshInstance3D
	_cache_blend_shapes()
	_blink_timer = _next_blink_delay()

func _process(delta: float) -> void:
	if _face == null or _shape_indices.is_empty():
		return
	if _expression_time_left > 0.0:
		_expression_time_left = maxf(0.0, _expression_time_left - delta)
		if _expression_time_left == 0.0:
			_expression_values.clear()
	if automatic_blink:
		_update_blink(delta)
	_apply_face_weights(delta)

func play_expression(expression_name: String, duration_seconds := 1.4, intensity := 1.0) -> bool:
	var key := expression_name.to_lower()
	if not EXPRESSIONS.has(key):
		return false
	_expression_values.clear()
	var expression: Dictionary = EXPRESSIONS[key]
	for shape_name in expression:
		_expression_values[shape_name] = clampf(float(expression[shape_name]) * intensity, 0.0, 1.0)
	_expression_time_left = maxf(0.0, duration_seconds)
	return true

func set_talking(amount: float) -> void:
	_expression_values["jaw_open"] = clampf(amount, 0.0, 1.0)

func _cache_blend_shapes() -> void:
	if _face == null or _face.mesh == null:
		return
	for index in range(_face.mesh.get_blend_shape_count()):
		var shape_name := String(_face.mesh.get_blend_shape_name(index)).to_lower()
		_shape_indices[shape_name] = index

func _next_blink_delay() -> float:
	return _rng.randf_range(blink_interval_seconds * 0.65, blink_interval_seconds * 1.45)

func _update_blink(delta: float) -> void:
	if _blink_phase < 0.0:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_phase = 0.0
	else:
		_blink_phase += delta / maxf(blink_duration_seconds, 0.01)
		if _blink_phase >= 1.0:
			_blink_phase = -1.0
			_blink_timer = _next_blink_delay()

func _apply_face_weights(delta: float) -> void:
	var blink_weight := 0.0
	if _blink_phase >= 0.0:
		blink_weight = sin(_blink_phase * PI)
	for shape_name in _shape_indices:
		var target := float(_expression_values.get(shape_name, 0.0))
		if shape_name in ["blink", "blink_left", "blink_right", "eye_blink_left", "eye_blink_right"]:
			target = maxf(target, blink_weight)
		var index := int(_shape_indices[shape_name])
		var current := _face.get_blend_shape_value(index)
		_face.set_blend_shape_value(index, lerpf(current, target, clampf(delta * 18.0, 0.0, 1.0)))
