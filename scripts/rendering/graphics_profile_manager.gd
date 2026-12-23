extends Node
class_name ZeroMercyGraphicsProfile
## Runtime quality profiles for ZERO MERCY.
## The 9K profile is a target configuration, not a promise of native 9K output.

enum Preset {
	PERFORMANCE,
	HIGH,
	ULTRA,
	CINEMATIC_9K,
}

const PROFILES := {
	Preset.PERFORMANCE: {
		"msaa_3d": 0,
		"screen_space_aa": 0,
		"use_taa": false,
		"scaling_3d_scale": 0.75,
	},
	Preset.HIGH: {
		"msaa_3d": 1,
		"screen_space_aa": 1,
		"use_taa": false,
		"scaling_3d_scale": 1.0,
	},
	Preset.ULTRA: {
		"msaa_3d": 2,
		"screen_space_aa": 1,
		"use_taa": true,
		# Godot built-in FSR 1 upscaler balances image quality and frame time.
		"scaling_3d_mode": 1,
		"scaling_3d_scale": 0.85,
	},
	Preset.CINEMATIC_9K: {
		"msaa_3d": 3,
		"screen_space_aa": 1,
		"use_taa": true,
		"scaling_3d_mode": 1,
		"scaling_3d_scale": 0.77,
	},
}

var active_preset: int = Preset.HIGH
var unsupported_settings: Array[String] = []

func apply_preset(preset: int, target_viewport: Viewport = null) -> bool:
	if not PROFILES.has(preset):
		push_warning("ZERO MERCY: unknown graphics preset.")
		return false

	var viewport_to_configure := target_viewport
	if viewport_to_configure == null:
		viewport_to_configure = get_viewport()
	if viewport_to_configure == null:
		push_warning("ZERO MERCY: no Viewport available for graphics setup.")
		return false

	unsupported_settings.clear()
	var profile: Dictionary = PROFILES[preset]
	for property_name in profile:
		if _has_property(viewport_to_configure, property_name):
			viewport_to_configure.set(property_name, profile[property_name])
		else:
			unsupported_settings.append(property_name)

	active_preset = preset
	if not unsupported_settings.is_empty():
		push_warning(
			"ZERO MERCY: renderer does not expose these quality settings: "
			+ ", ".join(unsupported_settings)
		)
	return unsupported_settings.is_empty()

func get_preset_name(preset: int = -1) -> String:
	var selected := active_preset if preset < 0 else preset
	match selected:
		Preset.PERFORMANCE:
			return "Performance"
		Preset.HIGH:
			return "High"
		Preset.ULTRA:
			return "Ultra"
		Preset.CINEMATIC_9K:
			return "Cinematic 9K target"
		_:
			return "Unknown"

func get_9k_target_resolution() -> Vector2i:
	# 9K-class target (9216 x 5120); do not force this on the player's display.
	return Vector2i(9216, 5120)

func _has_property(object: Object, property_name: String) -> bool:
	for property_info in object.get_property_list():
		if String(property_info.name) == property_name:
			return true
	return false


func get_active_profile_report() -> Dictionary:
	var report: Dictionary = PROFILES.get(active_preset, {}).duplicate(true)
	report["name"] = get_preset_name()
	report["target_resolution_9k"] = get_9k_target_resolution()
	report["is_native_9k"] = false
	report["renderer"] = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "unknown"))
	return report


func configure_cinematic_camera(camera: Camera3D) -> bool:
	if not is_instance_valid(camera):
		return false
	# Long cinematic draw distance for the skyline, with a tight near plane
	# to reduce depth-buffer artefacts on close-up vehicle and street detail.
	var settings := {
		"near": 0.05,
		"far": 12000.0,
		"fov": 75.0
	}
	var all_supported := true
	for property_name in settings:
		if _has_property(camera, property_name):
			camera.set(property_name, settings[property_name])
		else:
			all_supported = false
	return all_supported
