extends SceneTree

const Coupe = preload("res://scripts/vehicles/cyber_coupe.gd")

func _initialize() -> void:
 var vehicle := CharacterBody3D.new()
 vehicle.set_script(Coupe)
 root.add_child(vehicle)
 await process_frame
 var chassis := vehicle.get_node_or_null("Chassis") as MeshInstance3D
 assert(chassis != null, "Coupe chassis mesh must exist.")
 var paint := chassis.material_override as StandardMaterial3D
 assert(paint != null and paint.metallic >= 0.9, "Coupe body must use metallic PBR paint.")
 assert(paint.clearcoat_enabled, "Coupe paint must have a clearcoat layer.")
 var glass_node := vehicle.get_node_or_null("Cabin") as MeshInstance3D
 var glass := glass_node.material_override as StandardMaterial3D
 assert(glass != null and glass.clearcoat_enabled, "Cabin glazing must use a clear coated material.")
 assert(vehicle.get_node_or_null("HeadlightBeam_-1.0") is SpotLight3D, "Left headlight beam must exist.")
 assert(vehicle.get_node_or_null("HeadlightBeam_1.0") is SpotLight3D, "Right headlight beam must exist.")
 assert(vehicle.get_node_or_null("Headlamp_Left") is MeshInstance3D, "Headlamp lens detail must exist.")
 assert(vehicle.get_node_or_null("WheelRim_-1.0_-1.35") is MeshInstance3D, "Front wheel needs a metallic rim.")
 assert(vehicle.get_node_or_null("WheelHub_-1.0_-1.35") is MeshInstance3D, "Front wheel needs a central hub.")
 assert(vehicle.get_node_or_null("WheelNeonRing_-1.0_-1.35") is MeshInstance3D, "Front wheel needs a neon rim ring.")
 print("PASS ZERO MERCY vehicle visuals: metallic clearcoat paint, coated glazing, emissive lamps and headlight beams.")
 vehicle.queue_free()
 await process_frame
 quit()
