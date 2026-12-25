extends CharacterBody3D
## Core third-person controller for ZERO MERCY.
## Input actions are configured in project.godot; gameplay systems can listen to the signals below.

signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal ammo_changed(magazine: int, reserve: int)
signal player_died

@export_group("Movement")
@export var walk_speed := 5.5
@export var sprint_speed := 9.0
@export var jump_velocity := 5.0
@export var mouse_sensitivity := 0.0025
@export var stamina_max := 100.0
@export var stamina_drain_per_second := 24.0
@export var stamina_regen_per_second := 18.0
@export var stamina_regen_delay := 0.8

@export_group("Combat")
@export var max_health := 100.0
@export var weapon_damage := 34.0
@export var weapon_range := 100.0
@export var magazine_size := 12
@export var reserve_ammo := 60
@export var shot_interval := 0.18
@export var melee_damage := 42.0
@export var melee_range := 2.4
@export var melee_cooldown := 0.55

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera_pitch := 0.0
var health: float
var stamina: float
var ammo_in_magazine: int
var shot_cooldown := 0.0
var melee_cooldown_timer := 0.0
var _melee_animation := 0.0
var stamina_regen_timer := 0.0
var is_dead := false
var _held_item: Node3D
var _carried_mass_kg := 0.0
var _carried_item_fragile := false
var _carry_dynamics: Node
var _hand_anchor: Marker3D
var _cybernetic_hands: Node3D
var _pickup_tween: Tween
var _pickup_in_progress := false
var _weapon_visual: Node3D
var _muzzle_flash: MeshInstance3D
var _muzzle_light: OmniLight3D
var _muzzle_flash_timer := 0.0
var _spawn_transform: Transform3D
var _dara_animation_time := 0.0
var _dara_visual_nodes: Dictionary = {}
var _dara_was_airborne := false
var _landing_compression := 0.0
var _damage_reaction_timer := 0.0
var _damage_reaction_strength := 0.0
var _aiming := false
var _weapon_tween: Tween
var _camera_recoil := Vector2.ZERO
var _hand_anchor_home := Vector3(0.48, -0.38, -1.15)


func _ready() -> void:
	add_to_group("player")
	if Engine.has_singleton("GameSession") or get_node_or_null("/root/GameSession") != null:
		GameSession.register_player(self)
	_spawn_transform = global_transform
	_cybernetic_hands = get_node_or_null("CyberneticHands") as Node3D
	_carry_dynamics = preload("res://scripts/player/carry_dynamics.gd").new()
	_carry_dynamics.name = "CarryDynamics"
	add_child(_carry_dynamics)
	_carry_dynamics.call("bind_actor", self)
	_hand_anchor = Marker3D.new()
	_hand_anchor.name = "HeldItemAnchor"
	camera.add_child(_hand_anchor)
	_hand_anchor.position = _hand_anchor_home
	_build_dara_visual()
	_build_weapon_visual()
	health = max_health
	stamina = stamina_max
	ammo_in_magazine = magazine_size
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, stamina_max)
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)


func _exit_tree() -> void:
	if get_node_or_null("/root/GameSession") != null:
		GameSession.unregister_player(self)


func _build_dara_visual() -> void:
	# Original ZERO MERCY hero identity: all-white raised hood, shadowed face,
	# and a distinctive frost-silver swept-back cut. No borrowed character marks.
	var old_body := get_node_or_null("BodyMesh") as MeshInstance3D
	if old_body != null:
		old_body.visible = false
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.62, 0.48, 0.39)
	skin.roughness = 0.9
	var hair := StandardMaterial3D.new()
	hair.albedo_color = Color(0.78, 0.82, 0.86)
	hair.metallic = 0.12
	hair.roughness = 0.58
	var white_fabric := StandardMaterial3D.new()
	white_fabric.albedo_color = Color(0.91, 0.93, 0.95)
	white_fabric.roughness = 0.72
	white_fabric.clearcoat_enabled = true
	white_fabric.clearcoat = 0.18
	var white_hard := StandardMaterial3D.new()
	white_hard.albedo_color = Color(0.76, 0.80, 0.84)
	white_hard.metallic = 0.28
	white_hard.roughness = 0.32
	var black_trouser := StandardMaterial3D.new()
	black_trouser.albedo_color = Color(0.018, 0.022, 0.03)
	black_trouser.roughness = 0.86
	var hood_shadow := StandardMaterial3D.new()
	hood_shadow.albedo_color = Color(0.075, 0.09, 0.12)
	hood_shadow.roughness = 0.95
	var seam := StandardMaterial3D.new()
	seam.albedo_color = Color(0.48, 0.54, 0.60)
	seam.roughness = 0.6
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.10, 0.16, 0.20)
	eye_mat.roughness = 0.3
	# Oversized raised hood: rear shell, cheek-side panels and deep front brim.
	_add_dara_sphere("HoodBack", Vector3(0.0, 1.78, 0.105), Vector3(0.34, 0.39, 0.25), white_hard)
	_add_dara_box("HoodSide_L", Vector3(-0.235, 1.79, -0.015), Vector3(0.105, 0.43, 0.29), white_fabric)
	_add_dara_box("HoodSide_R", Vector3(0.235, 1.79, -0.015), Vector3(0.105, 0.43, 0.29), white_fabric)
	_add_dara_box("HoodFrontBrim", Vector3(0.0, 2.005, -0.115), Vector3(0.47, 0.105, 0.27), white_hard)
	_add_dara_box("HoodOpeningShadow", Vector3(0.0, 1.835, -0.145), Vector3(0.34, 0.235, 0.025), hood_shadow)
	_add_dara_capsule("TorsoArmor", Vector3(0.0, 1.05, 0.0), 0.35, 0.80, white_fabric)
	_add_dara_capsule("HoodieInner", Vector3(0.0, 1.49, 0.0), 0.20, 0.30, white_fabric)
	_add_dara_box("JacketFront", Vector3(0.0, 1.16, -0.285), Vector3(0.49, 0.57, 0.075), white_fabric)
	_add_dara_box("JacketZip", Vector3(0.0, 1.15, -0.326), Vector3(0.012, 0.52, 0.012), seam)
	_add_dara_box("HoodDrawstring_L", Vector3(-0.085, 1.48, -0.255), Vector3(0.012, 0.20, 0.012), white_hard)
	_add_dara_box("HoodDrawstring_R", Vector3(0.085, 1.48, -0.255), Vector3(0.012, 0.20, 0.012), white_hard)
	_add_dara_capsule("Neck", Vector3(0.0, 1.55, 0.035), 0.105, 0.20, skin)
	_add_dara_sphere("Head", Vector3(0.0, 1.78, 0.045), Vector3(0.215, 0.275, 0.19), skin)
	# Only a little frost-silver hair escapes the hood; asymmetric swept-back tufts.
	_add_dara_sphere("HairCap", Vector3(0.0, 1.995, 0.09), Vector3(0.205, 0.105, 0.18), hair)
	for i in range(5):
		var x := -0.12 + float(i) * 0.06
		_add_dara_capsule("HairFringe_%02d" % i, Vector3(x, 1.94 - absf(x) * 0.07, -0.095), 0.027, 0.13, hair)
	for i in range(4):
		var x := -0.11 + float(i) * 0.075
		_add_dara_capsule("HairSweep_%02d" % i, Vector3(x, 2.015, 0.20 + float(i % 2) * 0.035), 0.03, 0.16, hair)
	for side in [-1.0, 1.0]:
		_add_dara_sphere("Eye_%s" % side, Vector3(side * 0.078, 1.805, -0.147), Vector3(0.022, 0.012, 0.008), eye_mat)
		_add_dara_box("Brow_%s" % side, Vector3(side * 0.078, 1.832, -0.148), Vector3(0.064, 0.009, 0.008), hair)
	_add_dara_box("FaceLowerShadow", Vector3(0.0, 1.72, -0.145), Vector3(0.22, 0.105, 0.018), hood_shadow)
	# White techwear jacket and hood contrast with matte-black trousers; boots stay white.
	for side in [-1.0, 1.0]:
		_add_dara_capsule("Shoulder_%s" % side, Vector3(side * 0.39, 1.42, 0.0), 0.18, 0.34, white_fabric)
		_add_dara_capsule("UpperArm_%s" % side, Vector3(side * 0.43, 1.12, 0.0), 0.125, 0.49, white_fabric)
		_add_dara_capsule("Forearm_%s" % side, Vector3(side * 0.46, 0.78, -0.025), 0.115, 0.39, white_fabric)
		_add_dara_box("Cuff_%s" % side, Vector3(side * 0.46, 0.63, -0.025), Vector3(0.22, 0.10, 0.20), white_hard)
		_add_dara_capsule("Thigh_%s" % side, Vector3(side * 0.17, 0.48, 0.0), 0.16, 0.52, black_trouser)
		_add_dara_capsule("Shin_%s" % side, Vector3(side * 0.17, 0.16, -0.025), 0.115, 0.38, black_trouser)
		_add_dara_box("Boot_%s" % side, Vector3(side * 0.17, 0.055, -0.09), Vector3(0.25, 0.13, 0.38), white_hard)
	_dara_visual_nodes["TorsoArmor"] = get_node_or_null("TorsoArmor")
	_dara_visual_nodes["Head"] = _create_visual_joint("Head", Vector3(0.0, 1.78, 0.045))
	var head_pivot := _dara_visual_nodes["Head"] as Node3D
	if head_pivot != null:
		for face_part in ["HairCap", "HairFringe_00", "HairFringe_01", "HairFringe_02", "HairFringe_03", "HairFringe_04", "HairSweep_0", "HairSweep_1", "HairSweep_2", "HairSweep_3", "Eye_-1.0", "Eye_1.0", "Brow_-1.0", "Brow_1.0", "FaceLowerShadow"]:
			var feature := get_node_or_null(face_part) as Node3D
			if feature != null:
				feature.reparent(head_pivot, true)
	for side in [-1.0, 1.0]:
		var suffix := "-1.0" if side < 0.0 else "1.0"
		_dara_visual_nodes["Shoulder_%s" % suffix] = _create_visual_joint("Shoulder_%s" % suffix, Vector3(side * 0.39, 1.42, 0.0))
		_dara_visual_nodes["UpperArm_%s" % suffix] = _create_visual_joint("UpperArm_%s" % suffix, Vector3(side * 0.39, 1.36, 0.0))
		_dara_visual_nodes["Forearm_%s" % suffix] = _create_visual_joint("Forearm_%s" % suffix, Vector3(side * 0.46, 0.97, -0.025))
		_dara_visual_nodes["Thigh_%s" % suffix] = _create_visual_joint("Thigh_%s" % suffix, Vector3(side * 0.17, 0.74, 0.0))
		_dara_visual_nodes["Shin_%s" % suffix] = _create_visual_joint("Shin_%s" % suffix, Vector3(side * 0.17, 0.35, -0.025))
		_dara_visual_nodes["Boot_%s" % suffix] = _create_visual_joint("Boot_%s" % suffix, Vector3(side * 0.17, 0.12, -0.09))


func _create_visual_joint(part_name: String, joint_position: Vector3) -> Node3D:
	var part := get_node_or_null(part_name) as Node3D
	if part == null:
		return null
	var joint := Node3D.new()
	joint.name = "%s_Pivot" % part_name
	joint.position = joint_position
	add_child(joint)
	part.reparent(joint, true)
	return joint


func _add_dara_capsule(part_name: String, part_position: Vector3, radius: float, height: float, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 8
	part.mesh = mesh
	part.position = part_position
	part.material_override = material
	add_child(part)


func _add_dara_sphere(part_name: String, part_position: Vector3, part_scale: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := SphereMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 12
	part.mesh = mesh
	part.position = part_position
	part.scale = part_scale
	part.material_override = material
	add_child(part)


func _add_dara_box(part_name: String, part_position: Vector3, part_size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = part_size
	part.mesh = mesh
	part.position = part_position
	part.material_override = material
	add_child(part)


func _build_weapon_visual() -> void:
	var weapon := Node3D.new()
	_weapon_visual = weapon
	weapon.name = "SovereignSidearm"
	_hand_anchor.add_child(weapon)
	var armor := StandardMaterial3D.new()
	armor.albedo_color = Color(0.018, 0.028, 0.045)
	armor.metallic = 0.88
	armor.roughness = 0.22
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color(0.12, 0.17, 0.22)
	edge.metallic = 0.95
	edge.roughness = 0.18
	var cyan := StandardMaterial3D.new()
	cyan.albedo_color = Color(0.0, 0.72, 1.0)
	cyan.emission_enabled = true
	cyan.emission = Color(0.0, 0.58, 1.0)
	cyan.emission_energy_multiplier = 1.8
	_add_weapon_box(weapon, "Slide", Vector3(0.0, 0.035, -0.22), Vector3(0.16, 0.14, 0.48), armor)
	_add_weapon_box(weapon, "UpperRail", Vector3(0.0, 0.115, -0.23), Vector3(0.11, 0.035, 0.36), edge)
	_add_weapon_box(weapon, "Grip", Vector3(0.0, -0.13, -0.02), Vector3(0.13, 0.29, 0.17), armor)
	_add_weapon_box(weapon, "GripCore", Vector3(0.0, -0.13, -0.11), Vector3(0.075, 0.17, 0.025), cyan)
	_add_weapon_box(weapon, "Barrel", Vector3(0.0, 0.035, -0.49), Vector3(0.085, 0.075, 0.16), edge)
	_add_weapon_box(weapon, "Muzzle", Vector3(0.0, 0.035, -0.58), Vector3(0.105, 0.09, 0.045), armor)
	_add_weapon_box(weapon, "SideDisplay", Vector3(0.086, 0.04, -0.24), Vector3(0.012, 0.055, 0.2), cyan)
	_add_weapon_box(weapon, "TriggerGuard", Vector3(0.0, -0.07, -0.16), Vector3(0.1, 0.025, 0.11), edge)
	_muzzle_flash = MeshInstance3D.new()
	_muzzle_flash.name = "MuzzleFlash"
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.075
	flash_mesh.height = 0.15
	_muzzle_flash.mesh = flash_mesh
	_muzzle_flash.position = Vector3(0.0, 0.035, -0.66)
	_muzzle_flash.material_override = cyan
	_muzzle_flash.visible = false
	weapon.add_child(_muzzle_flash)
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.name = "MuzzleLight"
	_muzzle_light.position = _muzzle_flash.position
	_muzzle_light.light_color = Color(0.0, 0.72, 1.0)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 5.0
	_muzzle_light.visible = false
	weapon.add_child(_muzzle_light)


func _add_weapon_box(parent: Node3D, part_name: String, part_position: Vector3, part_size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = part_size
	part.mesh = mesh
	part.position = part_position
	part.material_override = material
	parent.add_child(part)


func _set_aiming(enabled: bool) -> void:
	if _aiming == enabled:
		return
	_aiming = enabled
	if _weapon_tween != null and _weapon_tween.is_running():
		_weapon_tween.kill()
	_weapon_tween = create_tween()
	_weapon_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var target_position := Vector3(0.22, -0.29, -0.92) if _aiming else _hand_anchor_home
	_weapon_tween.tween_property(_hand_anchor, "position", target_position, 0.18)
	_weapon_tween.parallel().tween_property(camera, "fov",  get_aim_camera_fov(), 0.18)


func get_aim_camera_fov() -> float:
	return 55.0 if _aiming else 75.0


func _play_weapon_recoil() -> void:
	# Layered first-person camera impulse: a sharp kick followed by smooth recovery.
	# Smaller vertical impulse while aiming keeps controlled semi-auto fire readable.
	_camera_recoil.x = maxf(_camera_recoil.x - (0.022 if _aiming else 0.038), -0.16)
	_camera_recoil.y = clampf(_camera_recoil.y + randf_range(-0.009, 0.009), -0.035, 0.035)
	if _weapon_tween != null and _weapon_tween.is_running():
		_weapon_tween.kill()
	var home := Vector3(0.22, -0.29, -0.92) if _aiming else _hand_anchor_home
	_weapon_tween = create_tween()
	_weapon_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_weapon_tween.tween_property(_hand_anchor, "position", home + Vector3(0.0, 0.025, 0.16), 0.045)
	_weapon_tween.parallel().tween_property(_hand_anchor, "rotation", Vector3(-0.11, 0.0, 0.0), 0.045)
	_weapon_tween.tween_property(_hand_anchor, "position", home, 0.13)
	_weapon_tween.parallel().tween_property(_hand_anchor, "rotation", Vector3.ZERO, 0.13)


func _play_reload_animation() -> void:
	if _weapon_tween != null and _weapon_tween.is_running():
		_weapon_tween.kill()
	var home := Vector3(0.22, -0.29, -0.92) if _aiming else _hand_anchor_home
	_weapon_tween = create_tween()
	_weapon_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_weapon_tween.tween_property(_hand_anchor, "position", home + Vector3(0.0, -0.19, 0.08), 0.24)
	_weapon_tween.parallel().tween_property(_hand_anchor, "rotation", Vector3(0.18, 0.0, 0.12), 0.24)
	_weapon_tween.tween_interval(0.18)
	_weapon_tween.tween_property(_hand_anchor, "position", home, 0.32)
	_weapon_tween.parallel().tween_property(_hand_anchor, "rotation", Vector3.ZERO, 0.32)


func _trigger_muzzle_flash() -> void:
	if _muzzle_flash == null or _muzzle_light == null:
		return
	_muzzle_flash.visible = true
	_muzzle_light.visible = true
	_muzzle_light.light_energy = 3.5
	_muzzle_flash_timer = 0.075



func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera_pitch = clampf(camera_pitch - event.relative.y * mouse_sensitivity, -1.0, 0.65)
		camera_pivot.rotation.x = camera_pitch
	if event.is_action_pressed("interact"):
		_interact_with_world()
	if event is InputEventKey and event.pressed and not event.echo:
		var bridge := _get_gameplay_bridge()
		if bridge != null:
			if event.keycode == KEY_1:
				bridge.call("use_inventory_item", "food_ration")
			elif event.keycode == KEY_2:
				bridge.call("use_inventory_item", "water_bottle")
			elif event.keycode == KEY_H:
				bridge.call("use_inventory_item", "medkit")
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		_melee_attack()
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_set_aiming(event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_fire_weapon()
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_reload_weapon()


func _process(delta: float) -> void:
	_animate_dara_visual(delta)
	_camera_recoil = _camera_recoil.lerp(Vector2.ZERO, clampf(delta * 9.5, 0.0, 1.0))
	camera.rotation = Vector3(_camera_recoil.x, _camera_recoil.y, 0.0)
	if _muzzle_flash_timer <= 0.0:
		return
	_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)
	if _muzzle_flash_timer <= 0.0:
		if _muzzle_flash != null:
			_muzzle_flash.visible = false
		if _muzzle_light != null:
			_muzzle_light.light_energy = 0.0
			_muzzle_light.visible = false


func _animate_dara_visual(delta: float) -> void:
	# Layered procedural locomotion: gait, upper-body counter-motion,
	# foot clearance, sprint posture and landing absorption.
	var horizontal_velocity := Vector2(velocity.x, velocity.z)
	var horizontal_speed := horizontal_velocity.length()
	var movement_weight := clampf(horizontal_speed / maxf(sprint_speed, 0.01), 0.0, 1.0)
	var sprint_weight := clampf((horizontal_speed - walk_speed) / maxf(sprint_speed - walk_speed, 0.01), 0.0, 1.0)
	var airborne := not is_on_floor()
	if _dara_was_airborne and not airborne and velocity.y < -1.0:
		_landing_compression = clampf(absf(velocity.y) * 0.018, 0.0, 0.22)
	_dara_was_airborne = airborne
	_landing_compression = move_toward(_landing_compression, 0.0, delta * 1.7)
	_damage_reaction_timer = maxf(_damage_reaction_timer - delta, 0.0)
	_damage_reaction_strength = move_toward(_damage_reaction_strength, 0.0, delta * 2.8)

	if is_dead:
		movement_weight = 0.0
		sprint_weight = 0.0
	_dara_animation_time += delta * lerpf(1.0, 1.65, sprint_weight)
	var phase := _dara_animation_time * lerpf(7.2, 10.2, sprint_weight)
	var left_phase := sin(phase)
	var right_phase := sin(phase + PI)
	var left_lift := maxf(0.0, cos(phase)) * movement_weight
	var right_lift := maxf(0.0, cos(phase + PI)) * movement_weight
	var breath := sin(_dara_animation_time * 2.0) * 0.012
	var air_pose := 1.0 if airborne else 0.0
	var strafe := 0.0
	if horizontal_speed > 0.15:
		var local_velocity := global_transform.basis.inverse() * Vector3(velocity.x, 0.0, velocity.z)
		strafe = clampf(local_velocity.x / sprint_speed, -1.0, 1.0)

	var targets := {
		"TorsoArmor": Vector3(-0.10 * sprint_weight + breath + _landing_compression, 0.0, -strafe * 0.10),
		"Head": Vector3(0.035 * movement_weight - breath * 0.5 - air_pose * 0.06 + _damage_reaction_strength * 0.16, 0.0, strafe * 0.045 + _damage_reaction_strength * 0.12),
		"Shoulder_-1.0": Vector3(-left_phase * 0.22 * movement_weight, 0.0, 0.0),
		"Shoulder_1.0": Vector3(-right_phase * 0.22 * movement_weight, 0.0, 0.0),
		"UpperArm_-1.0": Vector3(-left_phase * 0.48 * movement_weight - 0.12 - (0.52 if _aiming else 0.0) - _melee_animation * 0.9, 0.0, -strafe * 0.08 - _melee_animation * 0.22),
		"UpperArm_1.0": Vector3(-right_phase * 0.48 * movement_weight - 0.12 - (0.52 if _aiming else 0.0), 0.0, -strafe * 0.08),
		"Forearm_-1.0": Vector3(-0.18 - maxf(0.0, left_phase) * 0.16 * movement_weight - (0.62 if _aiming else 0.0) - _melee_animation * 0.55, 0.0, 0.0),
		"Forearm_1.0": Vector3(-0.18 - maxf(0.0, right_phase) * 0.16 * movement_weight - (0.62 if _aiming else 0.0), 0.0, 0.0),
		"Thigh_-1.0": Vector3(left_phase * lerpf(0.42, 0.68, sprint_weight) * movement_weight - air_pose * 0.28, 0.0, 0.0),
		"Thigh_1.0": Vector3(right_phase * lerpf(0.42, 0.68, sprint_weight) * movement_weight - air_pose * 0.28, 0.0, 0.0),
		"Shin_-1.0": Vector3(maxf(0.0, -left_phase) * 0.72 * movement_weight + left_lift * 0.16, 0.0, 0.0),
		"Shin_1.0": Vector3(maxf(0.0, -right_phase) * 0.72 * movement_weight + right_lift * 0.16, 0.0, 0.0),
		"Boot_-1.0": Vector3(-left_lift * 0.28 + _landing_compression * 0.45, 0.0, 0.0),
		"Boot_1.0": Vector3(-right_lift * 0.28 + _landing_compression * 0.45, 0.0, 0.0)
	}
	for part_name in targets:
		var part: Node3D = _dara_visual_nodes.get(part_name) as Node3D
		if part != null:
			var blend := clampf(delta * (14.0 if movement_weight > 0.05 else 7.0), 0.0, 1.0)
			part.rotation = part.rotation.lerp(targets[part_name], blend)


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector3.ZERO
		return
	shot_cooldown = maxf(shot_cooldown - delta, 0.0)
	melee_cooldown_timer = maxf(melee_cooldown_timer - delta, 0.0)
	_melee_animation = move_toward(_melee_animation, 0.0, delta * 3.6)
	if not is_on_floor():
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity * float(_carry_dynamics.call("get_jump_factor"))

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var moving := input_vector.length_squared() > 0.01
	var sprinting := moving and Input.is_action_pressed("sprint") and stamina > 0.0 and bool(_carry_dynamics.call("can_sprint"))
	if sprinting:
		var carry_drain := float(_carry_dynamics.call("get_stamina_drain_factor"))
		stamina = maxf(stamina - stamina_drain_per_second * carry_drain * delta, 0.0)
		stamina_regen_timer = stamina_regen_delay
	else:
		stamina_regen_timer = maxf(stamina_regen_timer - delta, 0.0)
		if stamina_regen_timer <= 0.0:
			stamina = minf(stamina + stamina_regen_per_second * delta, stamina_max)
	var performance := _get_gameplay_performance()
	var carry_speed_factor := float(_carry_dynamics.call("get_speed_factor"))
	var speed := (sprint_speed if sprinting else walk_speed) * performance * carry_speed_factor
	var turn_factor := float(_carry_dynamics.call("get_turn_sensitivity"))
	var adjusted_input := Vector2(input_vector.x * turn_factor, input_vector.y)
	var direction := (transform.basis * Vector3(adjusted_input.x, 0.0, adjusted_input.y)).normalized()
	var movement_response := float(_carry_dynamics.call("get_movement_response"))
	movement_response *= float(_carry_dynamics.call("get_acceleration_response"))
	_carry_dynamics.call("update_dynamics", delta)
	var target_x := direction.x * speed if direction.length_squared() > 0.0 else 0.0
	var target_z := direction.z * speed if direction.length_squared() > 0.0 else 0.0
	velocity.x = move_toward(velocity.x, target_x, movement_response * delta * maxf(speed, 1.0))
	velocity.z = move_toward(velocity.z, target_z, movement_response * delta * maxf(speed, 1.0))
	move_and_slide()
	stamina_changed.emit(stamina, stamina_max)


func take_damage(amount: float, _source: Node = null) -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	_damage_reaction_timer = 0.22
	_damage_reaction_strength = minf(_damage_reaction_strength + 0.65, 1.0)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		is_dead = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		player_died.emit()


func heal(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	health = minf(health + amount, max_health)
	health_changed.emit(health, max_health)


func respawn() -> void:
	is_dead = false
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	health = max_health
	stamina = stamina_max
	ammo_in_magazine = magazine_size
	shot_cooldown = 0.0
	stamina_regen_timer = 0.0
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, stamina_max)
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _melee_attack() -> void:
	if is_dead or melee_cooldown_timer > 0.0:
		return
	melee_cooldown_timer = melee_cooldown
	_melee_animation = 1.0
	_aiming = false
	var origin := camera.global_position
	var end := origin + (-camera.global_transform.basis.z * melee_range)
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider is Node and collider.is_in_group("damageable") and collider.has_method("take_damage"):
		collider.call("take_damage", melee_damage, self)
		_award_gameplay_xp("combat", 12.0)


func _fire_weapon() -> void:
	if is_dead or shot_cooldown > 0.0:
		return
	if ammo_in_magazine <= 0:
		return
	shot_cooldown = shot_interval
	if get_node_or_null("/root/GameSession") != null:
		GameSession.report_crime("weapon_discharge", global_position, 1)
	else:
		set_meta("wanted_until", Time.get_ticks_msec() + 45000)
		set_meta("wanted_level", maxi(1, int(get_meta("wanted_level", 0))))
	_play_weapon_recoil()
	_trigger_muzzle_flash()
	ammo_in_magazine -= 1
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)
	var origin := camera.global_position
	var end := origin + (-camera.global_transform.basis.z * weapon_range)
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit.get("collider")
		if collider is Node and collider.is_in_group("damageable") and collider.has_method("take_damage"):
			collider.call("take_damage", weapon_damage, self)
			_award_gameplay_xp("combat", 10.0)


func _reload_weapon() -> void:
	if is_dead or ammo_in_magazine >= magazine_size or reserve_ammo <= 0:
		return
	var needed := magazine_size - ammo_in_magazine
	var loaded := mini(needed, reserve_ammo)
	_play_reload_animation()
	ammo_in_magazine += loaded
	reserve_ammo -= loaded
	ammo_changed.emit(ammo_in_magazine, reserve_ammo)

func _interact_with_world() -> void:
	if is_instance_valid(_held_item):
		_drop_held_item()
		return
	# Mission markers are placed ahead of Dara while the third-person camera
	# sits behind her. Use a longer ray for objective interaction only.
	var origin := camera.global_position
	var objective_end := origin + (-camera.global_transform.basis.z * 12.0)
	var objective_query := PhysicsRayQueryParameters3D.create(origin, objective_end)
	objective_query.exclude = [get_rid()]
	objective_query.collide_with_areas = false
	var objective_hit := get_world_3d().direct_space_state.intersect_ray(objective_query)
	if not objective_hit.is_empty():
		var objective_collider: Object = objective_hit.get("collider")
		if objective_collider is StaticBody3D and objective_collider.is_in_group("mission_objective") and objective_collider.has_method("interact"):
			objective_collider.call("interact")
			return
		if objective_collider is Node3D and objective_collider.is_in_group("drivable_vehicle") and objective_collider.has_method("interact"):
			objective_collider.call("interact")
			return
	# Keep ordinary pickups close to the player.
	var pickup_end := origin + (-camera.global_transform.basis.z * 3.5)
	var pickup_query := PhysicsRayQueryParameters3D.create(origin, pickup_end)
	pickup_query.exclude = [get_rid()]
	pickup_query.collide_with_areas = false
	var pickup_hit := get_world_3d().direct_space_state.intersect_ray(pickup_query)
	if pickup_hit.is_empty():
		return
	var pickup_collider: Object = pickup_hit.get("collider")
	if pickup_collider is StaticBody3D and pickup_collider.is_in_group("world_pickup"):
		_pick_up_item(pickup_collider as Node3D, pickup_hit.get("position", (pickup_collider as Node3D).global_position))

func _pick_up_item(item: Node3D, contact_point: Vector3 = Vector3.ZERO) -> void:
	if not is_instance_valid(item) or _held_item != null:
		return
	if _pickup_in_progress:
		return
	if not is_instance_valid(_cybernetic_hands) or not _cybernetic_hands.has_method("get_grip_anchor"):
		return
	_pickup_in_progress = true
	if _cybernetic_hands.has_method("begin_pickup"):
		_cybernetic_hands.call("begin_pickup", contact_point if contact_point != Vector3.ZERO else item.global_position)
	if str(item.get_meta("pickup_mode", "")) == "collect":
		var item_id := str(item.get_meta("item_id", ""))
		var amount := maxi(1, int(item.get_meta("item_amount", 1)))
		var bridge := _get_gameplay_bridge()
		if item_id.is_empty() or bridge == null or not bridge.has_method("give_item"):
			_pickup_in_progress = false
			_cybernetic_hands.call("release_object")
			return
		if _pickup_tween != null and _pickup_tween.is_running():
			_pickup_tween.kill()
		_pickup_tween = create_tween()
		_pickup_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_pickup_tween.tween_interval(0.24)
		_pickup_tween.tween_callback(Callable(self, "_attach_collectible_item").bind(item, item_id, amount, bridge))
		return
	if _pickup_tween != null and _pickup_tween.is_running():
		_pickup_tween.kill()
	_pickup_tween = create_tween()
	_pickup_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pickup_tween.tween_interval(0.24)
	_pickup_tween.tween_callback(Callable(self, "_attach_pickup_item").bind(item))


func _attach_collectible_item(item: Node3D, item_id: String, amount: int, bridge: Node) -> void:
	if not is_instance_valid(item) or not is_instance_valid(bridge):
		_pickup_in_progress = false
		_cybernetic_hands.call("release_object")
		return
	var grip := _cybernetic_hands.call("get_grip_anchor") as Node3D
	if not is_instance_valid(grip):
		_pickup_in_progress = false
		return
	var original_transform := item.global_transform
	item.set_meta("pickup_original_transform", original_transform)
	if item is CollisionObject3D:
		item.set_meta("original_collision_layer", item.collision_layer)
		item.set_meta("original_collision_mask", item.collision_mask)
		item.collision_layer = 0
		item.collision_mask = 0
	item.reparent(grip, true)
	var offset: Vector3 = item.get_meta("grip_offset", Vector3(0.0, -0.06, -0.13))
	var rotation: Vector3 = item.get_meta("grip_rotation", Vector3.ZERO)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(item, "position", offset, 0.18)
	tween.parallel().tween_property(item, "rotation", rotation, 0.18)
	tween.tween_callback(Callable(self, "_complete_collectible_pickup").bind(item, item_id, amount, bridge))

func _complete_collectible_pickup(item: Node3D, item_id: String, amount: int, bridge: Node) -> void:
	if not is_instance_valid(item) or not is_instance_valid(bridge):
		_pickup_in_progress = false
		_cybernetic_hands.call("release_object")
		return
	_cybernetic_hands.call("close_grip")
	var remaining := int(bridge.call("give_item", item_id, amount))
	var collected := amount - remaining
	if collected <= 0:
		item.reparent(get_tree().current_scene, true)
		item.global_transform = item.get_meta("pickup_original_transform", item.global_transform)
		_restore_pickup_collision(item)
	elif remaining > 0:
		item.set_meta("item_amount", remaining)
		item.reparent(get_tree().current_scene, true)
		item.global_transform = item.get_meta("pickup_original_transform", item.global_transform)
		_restore_pickup_collision(item)
	else:
		item.queue_free()
	if is_instance_valid(item) and item.has_method("set_being_held"):
		item.call("set_being_held", false)
	_cybernetic_hands.call("release_object")
	_pickup_in_progress = false
	if collected > 0:
		_award_gameplay_xp("crafting", 1.0)


func _attach_pickup_item(item: Node3D) -> void:
	if not is_instance_valid(item) or not _pickup_in_progress:
		_pickup_in_progress = false
		if is_instance_valid(_cybernetic_hands) and _cybernetic_hands.has_method("release_object"):
			_cybernetic_hands.call("release_object")
		return
	var grip := _cybernetic_hands.call("get_grip_anchor") as Node3D
	if not is_instance_valid(grip):
		_pickup_in_progress = false
		return
	_held_item = item
	if item is CollisionObject3D:
		item.set_meta("original_collision_layer", item.collision_layer)
		item.set_meta("original_collision_mask", item.collision_mask)
		item.collision_layer = 0
		item.collision_mask = 0
	item.reparent(grip, true)
	var grip_offset: Vector3 = item.get_meta("grip_offset", Vector3(0.0, -0.06, -0.13))
	var grip_rotation: Vector3 = item.get_meta("grip_rotation", Vector3.ZERO)
	var attach_tween := create_tween()
	attach_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	attach_tween.tween_property(item, "position", grip_offset, 0.18)
	attach_tween.parallel().tween_property(item, "rotation", grip_rotation, 0.18)
	attach_tween.tween_callback(Callable(self, "_finish_pickup"))

func _finish_pickup() -> void:
	if is_instance_valid(_cybernetic_hands) and _cybernetic_hands.has_method("close_grip"):
		_cybernetic_hands.call("close_grip")
	if is_instance_valid(_held_item):
		_carried_mass_kg = maxf(0.1, float(_held_item.get_meta("carry_mass_kg", 2.0)))
		_carried_item_fragile = bool(_held_item.get_meta("is_fragile", false)) or bool(_held_item.get_meta("requires_careful_carry", false))
		if _held_item.has_method("set_being_held"):
			_held_item.call("set_being_held", true)
	if is_instance_valid(_cybernetic_hands) and _cybernetic_hands.has_method("set_carry_profile"):
		_cybernetic_hands.call("set_carry_profile", _carried_mass_kg, _carried_item_fragile)
	if is_instance_valid(_cybernetic_hands) and _cybernetic_hands.has_method("set_carry_object"):
		_cybernetic_hands.call("set_carry_object", _held_item)
	if is_instance_valid(_carry_dynamics):
		_carry_dynamics.call("set_profile", _held_item, _carried_mass_kg, bool(_held_item.get_meta("is_fragile", false)), bool(_held_item.get_meta("requires_careful_carry", false)))
	if is_instance_valid(_weapon_visual):
		_weapon_visual.visible = false
	_pickup_in_progress = false

func _restore_pickup_collision(item: Node3D) -> void:
	if not is_instance_valid(item) or not item is CollisionObject3D:
		return
	item.collision_layer = int(item.get_meta("original_collision_layer", 1))
	item.collision_mask = int(item.get_meta("original_collision_mask", 1))


func _drop_held_item() -> void:
	if not is_instance_valid(_held_item):
		_held_item = null
		return
	var item := _held_item
	_held_item = null
	_carried_mass_kg = 0.0
	_carried_item_fragile = false
	if is_instance_valid(_carry_dynamics):
		_carry_dynamics.call("clear_profile")
	if is_instance_valid(_weapon_visual):
		_weapon_visual.visible = true
	_pickup_in_progress = false
	if is_instance_valid(_cybernetic_hands) and _cybernetic_hands.has_method("release_object"):
		_cybernetic_hands.call("release_object")
	var origin := camera.global_position
	var end := origin + (-camera.global_transform.basis.z * 2.2)
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var destination := end
	if not hit.is_empty():
		destination = hit.position + Vector3.UP * 0.45
	var world_parent := get_tree().current_scene
	item.reparent(world_parent, true)
	if item is CollisionObject3D:
		item.collision_layer = 0
		item.collision_mask = 0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(item, "global_position", destination, 0.32)
	tween.tween_callback(Callable(self, "_restore_pickup_collision").bind(item))
	if item.has_method("set_being_held"):
		item.call("set_being_held", false)


func _get_gameplay_bridge() -> Node:
	var parent := get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("GameplaySystemBridge")


func _get_gameplay_performance() -> float:
	var bridge := _get_gameplay_bridge()
	if bridge != null and bridge.has_method("get_player_performance"):
		return clampf(float(bridge.call("get_player_performance")), 0.35, 1.0)
	return 1.0


func _award_gameplay_xp(skill_id: String, amount: float) -> void:
	var bridge := _get_gameplay_bridge()
	if bridge != null and bridge.has_method("award_skill_xp"):
		bridge.call("award_skill_xp", skill_id, amount)
