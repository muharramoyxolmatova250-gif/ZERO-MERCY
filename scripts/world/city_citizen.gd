extends Node3D

const AUTONOMOUS_BRAIN_SCRIPT := preload("res://scripts/ai/autonomous_npc_brain.gd")
## Lightweight ambient pedestrian that loops a local sidewalk route.
@export var route: PackedVector3Array = PackedVector3Array()
@export_range(0.2, 5.0, 0.1) var walk_speed := 1.25
@export var pause_at_waypoints := false
var _target_index := 0
var _body: MeshInstance3D
var _phone: MeshInstance3D
var _pause_remaining := 0.0
var is_using_phone := false
var phone_interaction_count := 0
var _rng := RandomNumberGenerator.new()
var _energy := 0.8
var _hunger := 0.2
var _social_need := 0.4
var _curiosity := 0.5
var _decision_timer := 0.0
var _social_scan_timer := 0.0
var _social_target: Node3D
var _stress := 0.15
var personality := 3
var _memory: Array[String] = []
var ai_decision_count := 0
var current_goal := "commute"
var relationship_score := 0.0
var life_profile: Dictionary = {}
var _last_visual_age := -1
var _age_refresh_timer := 0.0
var _autonomous_brain: Node
var _brain_goal_lock := 0.0
var _incident_response_remaining := 0.0
var _incident_target := Vector3.ZERO
var _incident_direct := false
var _incident_action := ""
var _incident_phone_timer := 0.0
var _incident_media_published := false
var _knows_dara_identity := false
var _dara_recognition_confidence := 0.0
var _last_dara_case_id := ""
var _dara_last_seen_position := Vector3.ZERO
@export var citizen_id := ""
@export var city_id := ""
@export var occupation := "resident"

func _ready() -> void:
	add_to_group("city_citizen")
	_rng.seed = int(absf(position.x * 97.0 + position.z * 131.0)) + 20261122
	_build_appearance()
	if citizen_id.is_empty():
		citizen_id = "citizen_" + str(abs(hash(str(position) + ":" + city_id)))
	_register_life_profile()
	var saved_traits: Dictionary = life_profile.get("personality_traits", {})
	personality = int(round(float(saved_traits.get("sociability", _rng.randf())) * 5.0)) + 1
	_setup_autonomous_brain()
	_restore_dara_recognition()
	if route.size() < 2:
		route = PackedVector3Array([Vector3(-5,0,-5), Vector3(5,0,-5), Vector3(5,0,5), Vector3(-5,0,5)])
	_target_index = 1
	_decide_goal()


func _setup_autonomous_brain() -> void:
	_autonomous_brain = Node.new()
	_autonomous_brain.name = "AutonomousDecisionBrain"
	_autonomous_brain.set_script(AUTONOMOUS_BRAIN_SCRIPT)
	_autonomous_brain.set("decision_interval", 3.0 + _rng.randf_range(0.0, 2.0))
	_autonomous_brain.set("game_minutes_per_real_second", 0.35)
	var saved_traits: Dictionary = life_profile.get("personality_traits", {})
	_autonomous_brain.set("traits", {
		"curiosity": float(saved_traits.get("curiosity", 0.5)),
		"ambition": float(saved_traits.get("ambition", 0.5)),
		"sociability": float(saved_traits.get("sociability", 0.5)),
		"caution": float(saved_traits.get("caution", 0.5))
	})
	add_child(_autonomous_brain)
	_autonomous_brain.connect("intention_changed", _on_brain_intention_changed)
	_autonomous_brain.call("remember", "spawned_in_city", {"occupation": occupation, "citizen_id": citizen_id}, 0.8)

func _on_brain_intention_changed(intention: String, context: Dictionary) -> void:
	var mapped_goal := ""
	match intention:
		"sleep", "seek_shelter":
			mapped_goal = "rest"
		"find_food", "find_water":
			mapped_goal = "food"
		"socialize", "respond_to_person":
			mapped_goal = "social"
		"work":
			mapped_goal = "work"
		"explore", "investigate_opportunity":
			mapped_goal = "explore"
		"flee_or_hide":
			mapped_goal = "avoid_crowd"
		"idle_observe":
			mapped_goal = "leisure"
	if mapped_goal == "":
		return
	current_goal = mapped_goal
	_brain_goal_lock = 5.0
	_memory.append("brain:" + intention)
	if _memory.size() > 24:
		_memory.pop_front()

func receive_world_event(event_name: String, details: Dictionary = {}, urgency: float = 0.5) -> void:
	remember_event(event_name)
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("receive_stimulus", event_name, details, urgency)
	if event_name in ["gunshot", "assault", "explosion", "vehicle_crash", "heard_incident"]:
		_choose_incident_response(event_name, details, urgency)


func observe_player_identity(player: Node3D, distance: float, confidence: float, case_id: String) -> void:
	if not is_instance_valid(player) or not player.is_in_group("player"):
		return
	_knows_dara_identity = true
	_dara_recognition_confidence = maxf(_dara_recognition_confidence, clampf(confidence, 0.0, 1.0))
	_last_dara_case_id = case_id
	_dara_last_seen_position = player.global_position
	remember_event("recognized_dara_at:" + case_id)
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("remember", "identified_player_dara", {
			"case_id": case_id,
			"confidence": _dara_recognition_confidence,
			"distance": distance,
			"last_position": _dara_last_seen_position
		}, _dara_recognition_confidence)
	if _dara_recognition_confidence >= 0.55 and _incident_action == "film":
		_publish_incident_media()

func _restore_dara_recognition() -> void:
	var director := get_tree().get_first_node_in_group("city_incident_director")
	if director == null or not director.has_method("get_recognition_for_citizen"):
		return
	var saved: Dictionary = director.call("get_recognition_for_citizen", citizen_id)
	if saved.is_empty():
		return
	var position_data: Variant = saved.get("last_seen_position", [])
	if typeof(position_data) == TYPE_ARRAY and position_data.size() == 3:
		_dara_last_seen_position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
	_knows_dara_identity = true
	_dara_recognition_confidence = clampf(float(saved.get("confidence", 0.0)), 0.0, 1.0)
	_last_dara_case_id = str(saved.get("case_id", ""))
	remember_event("remembered_dara_from_past_case:" + _last_dara_case_id)
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("remember", "identified_player_dara", {
			"case_id": _last_dara_case_id,
			"confidence": _dara_recognition_confidence,
			"last_position": _dara_last_seen_position
		}, _dara_recognition_confidence)

func knows_dara_identity() -> bool:
	return _knows_dara_identity

func get_dara_recognition_snapshot() -> Dictionary:
	return {
		"identified": _knows_dara_identity,
		"confidence": _dara_recognition_confidence,
		"last_case_id": _last_dara_case_id,
		"last_seen_position": _dara_last_seen_position
	}


func _decide_whether_to_report_incident(event_name: String, details: Dictionary, caution: float, kindness: float, urgency: float) -> void:
	var case_id := str(details.get("case_id", ""))
	if case_id.is_empty():
		return
	var discipline := float(life_profile.get("personality_traits", {}).get("discipline", 0.5))
	var lawfulness := clampf(caution * 0.35 + kindness * 0.25 + discipline * 0.4, 0.0, 1.0)
	var roll := _rng.randf()
	var decision := "silent"
	if _incident_action == "flee" or _incident_action == "avoid":
		decision = "silent" if roll < 0.78 else "reported"
	elif roll < lawfulness * (0.55 + urgency * 0.35):
		decision = "reported"
	elif roll > 0.94 and caution < 0.35:
		decision = "false_report"
	elif _incident_action == "help" and kindness > 0.7:
		decision = "reported"
	elif roll > 0.72:
		decision = "concealed"
	var director := get_tree().get_first_node_in_group("city_incident_director")
	if director != null and director.has_method("record_witness_decision"):
		director.call("record_witness_decision", case_id, citizen_id, decision, lawfulness)
	remember_event("witness_decision:" + decision + ":" + case_id)

func _choose_incident_response(event_name: String, details: Dictionary, urgency: float) -> void:
	var traits: Dictionary = life_profile.get("personality_traits", {})
	var caution := float(traits.get("caution", 0.5))
	var kindness := float(traits.get("kindness", 0.5))
	var curiosity := float(traits.get("curiosity", 0.5))
	var sociability := float(traits.get("sociability", 0.5))
	var origin: Vector3 = details.get("origin", global_position)
	_incident_direct = bool(details.get("direct_witness", false))
	_incident_media_published = false
	_incident_target = origin
	var roll := _rng.randf()
	if event_name == "heard_incident":
		_incident_action = "investigate" if curiosity > 0.72 and caution < 0.55 else "avoid"
	elif roll < caution * 0.72:
		_incident_action = "flee"
	elif roll < caution * 0.72 + sociability * 0.30:
		_incident_action = "film"
	elif kindness > 0.68 and roll < 0.94:
		_incident_action = "help"
	else:
		_incident_action = "investigate"
	match _incident_action:
		"flee":
			var away := global_position - origin
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3.RIGHT.rotated(Vector3.UP, _rng.randf_range(-PI, PI))
			_incident_target = global_position + away.normalized() * _rng.randf_range(13.0, 22.0)
			current_goal = "incident_flee"
			_stress = clampf(_stress + urgency * 0.45, 0.0, 1.0)
		"avoid":
			var away_from_rumor := global_position - origin
			away_from_rumor.y = 0.0
			_incident_target = global_position + away_from_rumor.normalized() * 9.0
			current_goal = "incident_hide"
		"film":
			_incident_target = origin + Vector3(_rng.randf_range(-3.0, 3.0), 0.0, _rng.randf_range(-3.0, 3.0))
			current_goal = "incident_film"
			is_using_phone = true
			phone_interaction_count += 1
		"help":
			_incident_target = origin
			current_goal = "incident_help"
		_:
			_incident_target = origin + Vector3(_rng.randf_range(-5.0, 5.0), 0.0, _rng.randf_range(-5.0, 5.0))
			current_goal = "incident_investigate"
	_incident_response_remaining = 7.0 + urgency * 5.0
	_pause_remaining = 0.0
	_brain_goal_lock = _incident_response_remaining
	if _phone != null:
		_phone.visible = is_using_phone
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("remember", "incident_response:" + _incident_action, {
			"event": event_name, "direct_witness": _incident_direct, "urgency": urgency
		}, 0.9 if _incident_direct else 0.55)
	if _incident_direct:
		_decide_whether_to_report_incident(event_name, details, caution, kindness, urgency)


func _record_social_interaction(other: Node3D) -> void:
	if not is_instance_valid(other):
		return
	var other_id := str(other.get("citizen_id"))
	if other_id.is_empty():
		return
	var affinity_delta := 0.025 + float(life_profile.get("personality_traits", {}).get("kindness", 0.5)) * 0.025
	relationship_score = clampf(relationship_score + affinity_delta, -1.0, 1.0)
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("set_relationship", other_id, relationship_score, clampf(0.5 + relationship_score * 0.5, 0.0, 1.0))
		_autonomous_brain.call("report_action_result", true, "social_interaction", {"other_id": other_id}, "socialize")
		_autonomous_brain.call("remember", "conversation_with:" + other_id, {"affinity": relationship_score}, 0.7)
	_persist_relationship(other_id)
	if other.has_method("_receive_social_interaction"):
		other.call("_receive_social_interaction", citizen_id, affinity_delta)
	receive_world_event("conversation", {"other_id": other_id}, 0.7)


func _receive_social_interaction(other_id: String, affinity_delta: float) -> void:
	relationship_score = clampf(relationship_score + affinity_delta, -1.0, 1.0)
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("set_relationship", other_id, relationship_score, clampf(0.5 + relationship_score * 0.5, 0.0, 1.0))
		_autonomous_brain.call("remember", "conversation_with:" + other_id, {"affinity": relationship_score}, 0.7)
	_persist_relationship(other_id)
	receive_world_event("conversation", {"other_id": other_id}, 0.65)


func _publish_incident_media() -> void:
	var society := get_tree().get_first_node_in_group("world_society_sim")
	if society == null or not society.has_method("publish_incident_video"):
		return
	var city_name := str(life_profile.get("city", city_id if not city_id.is_empty() else "Unknown district"))
	var resident_name := str(life_profile.get("name", citizen_id))
	var incident_name := "unknown"
	if is_instance_valid(_autonomous_brain):
		var memories: Array = _autonomous_brain.get("memories")
		for i in range(memories.size() - 1, -1, -1):
			var event_name := str(memories[i].get("event", ""))
			if event_name in ["gunshot", "assault", "explosion", "vehicle_crash", "heard_incident"]:
				incident_name = event_name
				break
	society.call("publish_incident_video", citizen_id, resident_name, city_name, incident_name, _incident_direct)


func _persist_relationship(other_id: String) -> void:
	var life_sim := get_tree().get_first_node_in_group("world_life_sim")
	if life_sim != null and life_sim.has_method("record_relationship"):
		life_sim.call("record_relationship", citizen_id, other_id, relationship_score, clampf(0.5 + relationship_score * 0.5, 0.0, 1.0))

func _register_life_profile() -> void:
	var life_sim := get_tree().get_first_node_in_group("world_life_sim")
	if life_sim == null or not life_sim.has_method("register_citizen"):
		return
	var resolved_city := city_id if not city_id.is_empty() else "UnmappedSettlement"
	life_profile = life_sim.call("register_citizen", citizen_id, resolved_city, occupation)
	occupation = str(life_profile.get("occupation", occupation))
	_last_visual_age = -1


func _physics_process(delta: float) -> void:
	if _incident_response_remaining > 0.0:
		_incident_response_remaining = maxf(0.0, _incident_response_remaining - delta)
		if _incident_response_remaining == 0.0 and current_goal.begins_with("incident_"):
			_incident_action = ""
			is_using_phone = false
			if _phone != null:
				_phone.visible = false
			_decide_goal()
	_age_refresh_timer += delta
	if _age_refresh_timer >= 10.0:
		_age_refresh_timer = 0.0
		var current_age := int(life_profile.get("age_years", _last_visual_age))
		if current_age != _last_visual_age:
			_last_visual_age = current_age
			var body_scale := 0.55 if current_age < 6 else (0.76 if current_age < 18 else (0.94 if current_age >= 65 else 1.0))
			scale = Vector3.ONE * body_scale
	_decision_timer += delta
	if _decision_timer >= 2.5:
		_decision_timer = 0.0
		_update_needs()
		if _brain_goal_lock <= 0.0:
			_decide_goal()
		else:
			_brain_goal_lock = maxf(0.0, _brain_goal_lock - 2.5)
	_social_scan_timer += delta
	if _social_scan_timer >= 5.0:
		_social_scan_timer = 0.0
		_scan_social_context()
	if route.size() < 2:
		return
	if _pause_remaining > 0.0:
		_pause_remaining = maxf(0.0, _pause_remaining - delta)
		if _pause_remaining == 0.0:
			is_using_phone = false
			if _phone != null: _phone.visible = false
		return
	var target := route[_target_index]
	if current_goal.begins_with("incident_"):
		target = _incident_target
	elif current_goal == "social" and is_instance_valid(_social_target):
		target = _social_target.global_position
	var direction := target - position
	direction.y = 0.0
	if direction.length() < (1.8 if current_goal == "social" else (1.0 if current_goal.begins_with("incident_") else 0.35)):
		if current_goal.begins_with("incident_"):
			if current_goal == "incident_film":
				is_using_phone = true
				if _phone != null:
					_phone.visible = true
				if not _incident_media_published:
					_publish_incident_media()
					_incident_media_published = true
			elif current_goal == "incident_help":
				remember_event("reached_incident_to_help")
			elif current_goal == "incident_investigate":
				remember_event("investigated_reported_incident")
			_pause_remaining = minf(_pause_remaining + 2.5, 4.0)
			_incident_response_remaining = minf(_incident_response_remaining, 3.0)
			return
		if current_goal == "social" and is_instance_valid(_social_target):
			_record_social_interaction(_social_target)
			_social_target = null
			_pause_remaining = _rng.randf_range(2.0, 5.0)
			return
		_choose_next_waypoint()
		_pause_remaining = _pause_for_goal()
		_report_goal_action()
		is_using_phone = current_goal in ["social", "commute", "explore"] and _rng.randf() < 0.68
		if is_using_phone: phone_interaction_count += 1
		if _phone != null: _phone.visible = is_using_phone
		return
	var speed_factor := 1.8 if current_goal in ["incident_flee", "incident_help"] else (1.3 if current_goal == "commute" else (0.65 if current_goal == "rest" else 1.0))
	position += direction.normalized() * walk_speed * speed_factor * delta
	if direction.length_squared() > 0.001: look_at(position + direction, Vector3.UP)

func _update_needs() -> void:
	_energy = clampf(_energy - 0.002, 0.0, 1.0)
	_hunger = clampf(_hunger + 0.003, 0.0, 1.0)
	_social_need = clampf(_social_need + 0.002, 0.0, 1.0)
	_curiosity = clampf(_curiosity + 0.0015, 0.0, 1.0)
	_stress = clampf(_stress + (0.001 if current_goal == "work" else -0.0015), 0.0, 1.0)
	# Keep the utility brain's needs aligned with the physical citizen simulation.
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("set_need", "energy", (1.0 - _energy) * 100.0)
		_autonomous_brain.call("set_need", "hunger", _hunger * 100.0)
		_autonomous_brain.call("set_need", "social", _social_need * 100.0)
		_autonomous_brain.call("set_need", "safety", (1.0 - _stress) * 100.0)
		var society_clock := get_tree().get_first_node_in_group("world_society_sim")
		if society_clock != null:
			_autonomous_brain.call("set_world_time", int(society_clock.get("simulation_hour")), int(society_clock.get("simulation_minute")))

func _report_goal_action() -> void:
	if not is_instance_valid(_autonomous_brain):
		return
	var outcome := ""
	var performed_intention := ""
	match current_goal:
		"rest":
			outcome = "rested"
			performed_intention = "sleep"
		"food":
			outcome = "ate_or_searched_for_food"
			performed_intention = "find_food"
		"social", "family":
			outcome = "social_interaction"
			performed_intention = "socialize"
		"work":
			outcome = "completed_work_activity"
			performed_intention = "work"
		"explore":
			outcome = "explored_area"
			performed_intention = "explore"
		"school":
			outcome = "attended_school"
			performed_intention = "work"
		"play":
			outcome = "played"
			performed_intention = "explore"
		"leisure":
			outcome = "spent_leisure_time"
			performed_intention = "idle_observe"
	if outcome.is_empty():
		return
	_autonomous_brain.call("report_action_result", true, outcome, {"goal": current_goal, "position": global_position}, performed_intention)

func _decide_goal() -> void:
	ai_decision_count += 1
	var hour := int(Time.get_time_dict_from_system().get("hour", 12))
	var society_clock := get_tree().get_first_node_in_group("world_society_sim")
	if society_clock != null:
		hour = int(society_clock.get("simulation_hour"))
	var scores := {"work": (1.0 if hour >= 8 and hour < 18 else 0.12) + (0.18 if occupation != "unemployed" else 0.0), "food": _hunger * 1.65, "social": _social_need * (1.0 + float(personality) * 0.12) + (0.25 if is_instance_valid(_social_target) else 0.0), "rest": (1.0 - _energy) * 1.5 + (0.35 if hour >= 21 or hour < 6 else 0.0), "explore": _curiosity * (0.75 + float(personality) * 0.08), "commute": 0.9 if hour in [7, 8, 17, 18] else 0.18, "avoid_crowd": _stress * 0.55}
	var life_stage := str(life_profile.get("life_stage", "adult"))
	if life_stage != "adult":
		scores["work"] = float(scores["work"]) * 0.2
	if life_stage == "student":
		scores["school"] = 1.25 if hour >= 7 and hour < 16 else 0.08
	elif life_stage == "child":
		scores["play"] = 1.0 if hour >= 8 and hour < 20 else 0.2
	elif life_stage == "retired":
		scores["leisure"] = 0.85
	if str(life_profile.get("marital_status", "single")) == "married":
		scores["family"] = 0.35 + _social_need * 0.2
	var previous_goal := current_goal
	var best := "commute"
	var best_score := -1.0
	for goal in scores:
		var score: float = float(scores[goal]) + _rng.randf_range(0.0, 0.15)
		if goal == current_goal: score *= 0.72
		if score > best_score:
			best_score = score
			best = goal
	current_goal = best
	if best != previous_goal:
		var life_sim := get_tree().get_first_node_in_group("world_life_sim")
		if life_sim != null:
			life_sim.call("record_activity", citizen_id, best)
	if best == "food": _hunger = maxf(0.0, _hunger - 0.12)
	elif best == "social": _social_need = maxf(0.0, _social_need - 0.1)
	elif best == "rest": _energy = minf(1.0, _energy + 0.08)
	elif best == "explore": _curiosity = maxf(0.0, _curiosity - 0.08)
	if best == "avoid_crowd": _stress = maxf(0.0, _stress - 0.08)
	_memory.append("decision:" + best)
	if _memory.size() > 24: _memory.pop_front()

func _choose_next_waypoint() -> void:
	if route.size() <= 2 or _rng.randf() < 0.75:
		_target_index = (_target_index + 1) % route.size()
	else:
		_target_index = _rng.randi_range(0, route.size() - 1)

func _pause_for_goal() -> float:
	match current_goal:
		"social": return _rng.randf_range(1.5, 4.0)
		"school": return _rng.randf_range(1.5, 3.5)
		"play": return _rng.randf_range(2.0, 5.0)
		"family": return _rng.randf_range(2.0, 4.5)
		"leisure": return _rng.randf_range(2.0, 5.0)
		"food": return _rng.randf_range(1.0, 2.8)
		"rest": return _rng.randf_range(2.0, 4.5)
		"explore": return _rng.randf_range(0.5, 1.8)
		_: return _rng.randf_range(0.25, 1.0)

func _scan_social_context() -> void:
	_social_target = null
	var nearest_distance := 11.0
	for candidate in get_tree().get_nodes_in_group("city_citizen"):
		if candidate == self or not is_instance_valid(candidate): continue
		var distance := global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			_social_target = candidate

func get_ai_snapshot() -> Dictionary:
	return {"id":citizen_id,"goal":current_goal,"brain_intention":str(_autonomous_brain.get("current_intention")) if is_instance_valid(_autonomous_brain) else "unavailable","energy":_energy,"hunger":_hunger,"social":_social_need,"stress":_stress,"memories":_memory.size(),"decisions":ai_decision_count,"incident_action":_incident_action,"incident_time_left":_incident_response_remaining,"direct_witness":_incident_direct,"name":str(life_profile.get("name",citizen_id)),"age_years":int(life_profile.get("age_years",30)),"life_stage":str(life_profile.get("life_stage","adult")),"occupation":occupation,"marital_status":str(life_profile.get("marital_status","single")),"children":int(life_profile.get("children_count",0))}

func remember_event(event_name: String) -> void:
	_memory.append(event_name)
	var life_sim := get_tree().get_first_node_in_group("world_life_sim")
	if life_sim != null:
		life_sim.call("record_event", citizen_id, event_name)
	relationship_score = clampf(relationship_score + 0.02, -1.0, 1.0)
	if _memory.size() > 24: _memory.pop_front()
	if is_instance_valid(_autonomous_brain):
		_autonomous_brain.call("remember", event_name, {"relationship_score": relationship_score}, 0.55)

func get_memory_snapshot() -> PackedStringArray:
	return PackedStringArray(_memory)

func _build_appearance() -> void:
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color(0.025, 0.035, 0.065)
	coat.metallic = 0.35
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.0, 0.8, 1.0)
	glow.emission_enabled = true
	glow.emission = Color(0.0, 0.65, 1.0)
	glow.emission_energy_multiplier = 1.6
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.32
	torso_mesh.height = 1.35
	_body = MeshInstance3D.new()
	_body.mesh = torso_mesh
	_body.position.y = 0.95
	_body.material_override = coat
	add_child(_body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position.y = 1.78
	head.material_override = glow
	add_child(head)
	_phone = MeshInstance3D.new()
	_phone.name = "Phone"
	var phone_mesh := BoxMesh.new()
	phone_mesh.size = Vector3(0.12, 0.2, 0.035)
	_phone.mesh = phone_mesh
	_phone.position = Vector3(0.34, 1.05, -0.12)
	var phone_material := StandardMaterial3D.new()
	phone_material.albedo_color = Color(0.0, 0.8, 1.0)
	phone_material.emission_enabled = true
	phone_material.emission = Color(0.0, 0.55, 1.0)
	phone_material.emission_energy_multiplier = 2.0
	_phone.material_override = phone_material
	_phone.visible = false
	add_child(_phone)


func _exit_tree() -> void:
	var life_sim := get_tree().get_first_node_in_group("world_life_sim")
	if life_sim != null and not citizen_id.is_empty():
		life_sim.call("unregister_citizen", citizen_id)
