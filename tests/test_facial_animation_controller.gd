extends SceneTree

const FacialController = preload("res://scripts/characters/facial_animation_controller.gd")

func _initialize() -> void:
	var actor := Node3D.new()
	var controller := Node.new()
	controller.set_script(FacialController)
	controller.set("face_mesh_path", NodePath("MissingFaceMesh"))
	actor.add_child(controller)
	root.add_child(actor)
	await process_frame
	assert(controller.call("play_expression", "happy", 0.5, 1.0), "Happy expression preset should be recognized.")
	assert(controller.call("play_expression", "surprised", 0.5, 1.0), "Surprised expression preset should be recognized.")
	assert(not controller.call("play_expression", "not_a_face", 0.5, 1.0), "Unknown expressions should be rejected.")
	controller.call("set_talking", 0.4)
	print("PASS ZERO MERCY facial controller: expression presets, talking input and safe missing-rig fallback.")
	actor.queue_free()
	await process_frame
	quit()
