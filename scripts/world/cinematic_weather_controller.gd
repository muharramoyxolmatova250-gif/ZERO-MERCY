extends Node3D
## Lightweight local weather presentation: GPU rain and cinematic fog states.
## This is a visual layer; it does not claim physical water simulation.
enum WeatherState { CLEAR, RAIN, FOG }

@export var target_path: NodePath = NodePath("../Dara")
@export_range(300, 6000, 100) var rain_particle_count := 2200
@export_range(45.0, 360.0, 15.0) var weather_cycle_seconds := 180.0

var _target: Node3D
var _rain: GPUParticles3D
var _environment: Environment
var _state := WeatherState.RAIN
var _cycle_elapsed := 0.0

func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	var world_env := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env != null:
		_environment = world_env.environment
	_build_rain()
	_apply_weather(_state)

func _build_rain() -> void:
	if not is_instance_valid(_target):
		return
	var particle_material := ParticleProcessMaterial.new()
	particle_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	particle_material.emission_box_extents = Vector3(34.0, 7.0, 34.0)
	particle_material.direction = Vector3(0.0, -1.0, 0.0)
	particle_material.spread = 4.0
	particle_material.initial_velocity_min = 24.0
	particle_material.initial_velocity_max = 34.0
	particle_material.gravity = Vector3(0.0, -9.8, 0.0)
	particle_material.scale_min = 0.75
	particle_material.scale_max = 1.15
	particle_material.color = Color(0.55, 0.72, 0.9, 0.42)

	var streak_mesh := BoxMesh.new()
	streak_mesh.size = Vector3(0.018, 0.9, 0.018)
	var streak_material := StandardMaterial3D.new()
	streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_material.albedo_color = Color(0.42, 0.62, 0.82, 0.45)
	streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_material.no_depth_test = false
	streak_mesh.material = streak_material

	_rain = GPUParticles3D.new()
	_rain.name = "CinematicRainParticles"
	_rain.amount = rain_particle_count
	_rain.lifetime = 1.7
	_rain.preprocess = 1.7
	_rain.explosiveness = 0.0
	_rain.randomness = 0.25
	_rain.local_coords = true
	_rain.visibility_aabb = AABB(Vector3(-40.0, -18.0, -40.0), Vector3(80.0, 42.0, 80.0))
	_rain.process_material = particle_material
	_rain.draw_pass_1 = streak_mesh
	_rain.position = Vector3(0.0, 17.0, 0.0)
	_target.add_child(_rain)

func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		_target = get_node_or_null(target_path) as Node3D
		if is_instance_valid(_target) and _rain == null:
			_build_rain()
	_cycle_elapsed += delta
	if _cycle_elapsed >= weather_cycle_seconds:
		_cycle_elapsed = 0.0
		_state = (_state + 1) % 3
		_apply_weather(_state)

func _apply_weather(next_state: int) -> void:
	if is_instance_valid(_rain):
		_rain.emitting = next_state == WeatherState.RAIN
	if _environment == null:
		return
	match next_state:
		WeatherState.CLEAR:
			_environment.volumetric_fog_density = 0.004
		WeatherState.RAIN:
			_environment.volumetric_fog_density = 0.009
		WeatherState.FOG:
			_environment.volumetric_fog_density = 0.018
