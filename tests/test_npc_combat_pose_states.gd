extends SceneTree

const AnimationController = preload("res://scripts/world/npc_procedural_animation.gd")

func _initialize() -> void:
	var controller = AnimationController.new()
	var body := Node3D.new()
	var head := Node3D.new()
	var left_arm := Node3D.new()
	var right_arm := Node3D.new()
	var left_leg := Node3D.new()
	var right_leg := Node3D.new()
	var phone := Node3D.new()
	root.add_child(body)
	root.add_child(head)
	root.add_child(left_arm)
	root.add_child(right_arm)
	root.add_child(left_leg)
	root.add_child(right_leg)
	root.add_child(phone)
	controller.setup(body, head, left_arm, right_arm, left_leg, right_leg, phone, 77)

	controller.update_pose(0.05, 0.0, "idle", "", false, 0.0, "combat_aim", {}, 1.25, false)
	var aiming_arm := left_arm.rotation.x
	controller.update_pose(0.05, 0.0, "idle", "", false, 0.0, "combat_reload", {}, 1.25, false)
	var reload_arm := left_arm.rotation.x
	assert(not is_equal_approx(aiming_arm, reload_arm), "Aiming and reloading must produce distinct arm poses.")

	controller.update_pose(0.05, 0.0, "idle", "", false, 0.0, "staggered", {}, 1.25, false)
	var staggered_body := body.rotation.x
	controller.update_pose(0.05, 0.0, "idle", "", false, 0.0, "recovering", {}, 1.25, false)
	assert(not is_equal_approx(staggered_body, body.rotation.x), "Staggered and recovering must produce distinct torso poses.")

	print("PASS ZERO MERCY NPC combat poses: aiming, reloading, stagger and recovery remain visually distinct.")
	for node in [body, head, left_arm, right_arm, left_leg, right_leg, phone]:
		node.queue_free()
	await process_frame
	quit()
