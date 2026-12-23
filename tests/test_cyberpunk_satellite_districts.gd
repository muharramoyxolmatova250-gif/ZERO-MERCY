extends SceneTree

const DistrictScript = preload("res://scripts/world/cyberpunk_satellite_districts.gd")

func _initialize() -> void:
	var districts := Node3D.new()
	districts.name = "TestSatelliteDistricts"
	districts.set_script(DistrictScript)
	root.add_child(districts)
	await process_frame
	var towers := districts.get_node_or_null("SatelliteMegatowerShells") as MultiMeshInstance3D
	assert(towers != null)
	assert(towers.multimesh != null)
	assert(towers.multimesh.instance_count >= 200)
	assert(districts.get_node_or_null("IlluminatedTowerCrowns") != null)
	assert(districts.get_node_or_null("CyanVerticalFacadeFins") != null)
	assert(districts.get_node_or_null("MagentaVerticalFacadeFins") != null)
	var road_networks := 0
	for child in districts.get_children():
		if str(child.name).begins_with("SatelliteRoadNetwork_"):
			road_networks += 1
	assert(road_networks == 4)
	var connectors := districts.get_node_or_null("CentralCityConnectorArterials")
	assert(connectors != null)
	assert(connectors.get_child_count() == 16)
	print("PASS ZERO MERCY satellite megacity: four districts, 200+ batched towers, neon facades, road grids and four central-city connector arterials.")
	districts.queue_free()
	await process_frame
	quit()
