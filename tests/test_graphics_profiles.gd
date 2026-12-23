extends SceneTree

const GraphicsProfile = preload("res://scripts/rendering/graphics_profile_manager.gd")

func _initialize() -> void:
	var manager := Node.new()
	manager.name = "GraphicsProfileTest"
	manager.set_script(GraphicsProfile)
	root.add_child(manager)
	await process_frame
	var applied: bool = manager.call("apply_preset", 2)
	assert(applied, "Ultra profile should apply without unsupported viewport properties.")
	var viewport := manager.get_viewport()
	assert(int(viewport.get("scaling_3d_mode")) == 1, "Ultra profile must enable Godot FSR upscaling.")
	assert(is_equal_approx(float(viewport.get("scaling_3d_scale")), 0.85), "Ultra profile render scale should be 0.85.")
	assert(bool(viewport.get("use_taa")), "Ultra profile should enable temporal anti-aliasing.")
	var cinematic_applied: bool = manager.call("apply_preset", 3)
	assert(cinematic_applied, "Cinematic target profile should apply.")
	assert(is_equal_approx(float(viewport.get("scaling_3d_scale")), 0.77), "Cinematic profile render scale should be 0.77.")
	print("PASS ZERO MERCY graphics profiles: FSR upscaling, TAA and cinematic render scales.")
	manager.queue_free()
	await process_frame
	quit()
