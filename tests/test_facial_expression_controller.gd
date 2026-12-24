extends SceneTree

const FacialController = preload("res://scripts/facial_expression_controller.gd")

func _initialize() -> void:
	var controller := Node.new()
	controller.set_script(FacialController)
	root.add_child(controller)
	await process_frame
	controller.call("set_expression", &"combat", 0.8)
	assert(controller.get("current_expression") == &"combat", "Facial controller must accept combat expression state.")
	controller.call("set_speaking", true)
	assert(controller.get("_speaking") == true, "Facial controller must expose speech animation state.")
	controller.call("set_blink")
	assert(float(controller.get("_blink_phase")) > 0.0, "Facial controller must trigger a blink.")
	print("PASS ZERO MERCY facial controller: expression, speech and blink controls.")
	controller.queue_free()
	await process_frame
	quit()
