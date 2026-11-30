extends Node
## Evidence-driven city response: witness reports become cases, then dispatch units.
signal incident_reported(kind: String, witness_count: int)
signal case_opened(case_id: String, confidence: float)
signal response_dispatched(case_id: String, unit_count: int)

const RESPONSE_UNIT_SCRIPT := preload("res://scripts/world/city_response_unit.gd")
@export var witness_radius := 58.0
@export var rumor_radius := 34.0
@export var max_direct_witnesses := 24
@export var rumor_hops := 2
@export var rumor_interval := 0.9
@export var dispatch_delay := 3.5
@export var max_active_responders := 6

var _rumor_queue: Array[Dictionary] = []
var _dispatch_queue: Array[Dictionary] = []
var _active_units: Array[Node] = []
var _rumor_clock := 0.0
var _recent_incidents: Dictionary = {}
var _case_history: Array[Dictionary] = []
var _case_sequence := 0
var _player_reputation_by_city: Dictionary = {}
var _recognized_citizen_memory: Dictionary = {}
var _pending_witness_decisions: Dictionary = {}
var _witness_decision_totals := {"reported": 0, "silent": 0, "concealed": 0, "false_report": 0}
var total_incidents := 0
var total_witnesses := 0
var total_rumor_recipients := 0
var total_cases_opened := 0
var total_responses_dispatched := 0
const INTELLIGENCE_SAVE_PATH := "user://zero_mercy_city_intelligence.json"

func _ready() -> void:
	_load_intelligence()

func _process(delta: float) -> void:
	_rumor_clock += delta
	if _rumor_clock >= rumor_interval:
		_rumor_clock = 0.0
		_spread_one_rumor()
	_update_dispatch_queue(delta)
	_prune_units()

func report_incident(origin: Vector3, kind: String, instigator: Node = null, severity: float = 0.65) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var cooldown_key := kind + ":" + str(Vector2i(roundi(origin.x / 8.0), roundi(origin.z / 8.0)))
	if float(_recent_incidents.get(cooldown_key, -100.0)) + 0.35 > now:
		return
	_recent_incidents[cooldown_key] = now
	_case_sequence += 1
	var case_id := "ZM-CASE-" + str(_case_sequence).pad_zeros(6)
	var witnesses := 0
	var visited: Dictionary = {}
	var evidence_strength := 0.0
	var direct_witness_ids: Array[String] = []
	var recognized_ids: Array[String] = []
	for citizen in get_tree().get_nodes_in_group("city_citizen"):
		if not is_instance_valid(citizen) or not citizen.has_method("receive_world_event"):
			continue
		var distance: float = citizen.global_position.distance_to(origin)
		if distance > witness_radius:
			continue
		var falloff: float = 1.0 - distance / witness_radius
		var perception := clampf(0.38 + falloff * 0.58, 0.15, 0.98)
		if randf() > perception:
			continue
		var citizen_id := str(citizen.get("citizen_id"))
		if citizen_id.is_empty():
			citizen_id = str(citizen.get_instance_id())
		visited[citizen_id] = true
		direct_witness_ids.append(citizen_id)
		var confidence := clampf((0.45 + falloff * 0.5) * (0.72 + randf() * 0.28), 0.1, 1.0)
		evidence_strength += confidence
		citizen.call("receive_world_event", kind, {
			"origin": origin,
			"distance": distance,
			"severity": severity,
			"confidence": confidence,
			"case_id": case_id,
			"direct_witness": true
		}, clampf(severity * (0.65 + falloff * 0.45), 0.1, 1.0))
		if is_instance_valid(instigator) and instigator.is_in_group("player") and distance <= 26.0:
			var to_dara: Vector3 = (instigator.global_position - citizen.global_position).normalized()
			var facing: float = -citizen.global_transform.basis.z.dot(to_dara)
			var recognition := clampf(confidence * (0.55 + maxf(facing, 0.0) * 0.45), 0.0, 1.0)
			if facing > -0.15 and recognition >= 0.28 and citizen.has_method("observe_player_identity"):
				citizen.call("observe_player_identity", instigator, distance, recognition, case_id)
				_recognized_citizen_memory[citizen_id] = {
					"confidence": recognition,
					"case_id": case_id,
					"last_seen_position": [instigator.global_position.x, instigator.global_position.y, instigator.global_position.z],
					"city_id": str(citizen.get("city_id")),
					"last_seen_unix": int(Time.get_unix_time_from_system())
				}
				recognized_ids.append(citizen_id)
				var witness_city := str(citizen.get("city_id"))
				if witness_city.is_empty():
					witness_city = "unknown_district"
				_player_reputation_by_city[witness_city] = clampf(float(_player_reputation_by_city.get(witness_city, 0.0)) + severity * recognition * 0.08, 0.0, 100.0)
		witnesses += 1
		if witnesses >= max_direct_witnesses:
			break
	var confidence_score := clampf(evidence_strength / 3.0, 0.0, 1.0)
	var witness_decisions: Dictionary = _pending_witness_decisions.get(case_id, {"reported": [], "silent": [], "concealed": [], "false_report": []})
	_pending_witness_decisions.erase(case_id)
	var case_record := {
		"case_id": case_id,
		"kind": kind,
		"origin": origin,
		"severity": clampf(severity, 0.0, 1.0),
		"witness_count": witnesses,
		"witness_ids": direct_witness_ids,
		"recognized_player_witnesses": recognized_ids,
		"witness_decisions": witness_decisions,
		"reported_by_witnesses": (witness_decisions.get("reported", []) as Array).size(),
		"evidence_confidence": confidence_score,
		"status": "reported" if witnesses > 0 else "unverified",
		"created_at_seconds": now
	}
	if witnesses > 0:
		_case_history.push_front(case_record)
		while _case_history.size() > 80:
			_case_history.pop_back()
		_rumor_queue.append({
			"kind": kind, "origin": origin, "visited": visited,
			"hops_left": rumor_hops, "severity": severity, "case_id": case_id
		})
		_dispatch_queue.append({"case_id": case_id, "origin": origin, "kind": kind,
			"severity": severity, "confidence": confidence_score, "remaining": dispatch_delay,
			"has_suspect_lead": not recognized_ids.is_empty(),
			"suspect_last_seen": instigator.global_position if is_instance_valid(instigator) and not recognized_ids.is_empty() else Vector3.ZERO})
		total_cases_opened += 1
		case_opened.emit(case_id, confidence_score)
	total_incidents += 1
	total_witnesses += witnesses
	_save_intelligence()
	incident_reported.emit(kind, witnesses)

func _update_dispatch_queue(delta: float) -> void:
	for i in range(_dispatch_queue.size() - 1, -1, -1):
		var request: Dictionary = _dispatch_queue[i]
		request["remaining"] = float(request.get("remaining", 0.0)) - delta
		_dispatch_queue[i] = request
		if float(request.remaining) <= 0.0:
			_dispatch_queue.remove_at(i)
			_dispatch_response(request)

func _dispatch_response(request: Dictionary) -> void:
	_prune_units()
	var available := maxi(0, max_active_responders - _active_units.size())
	if available <= 0:
		return
	var severity := float(request.get("severity", 0.5))
	var confidence := float(request.get("confidence", 0.0))
	var origin: Vector3 = request.get("origin", Vector3.ZERO)
	# Weak evidence still creates a review response; severe incidents attract more units.
	var count := 1
	if severity >= 0.7 and confidence >= 0.35:
		count = 2
	if severity >= 0.9 and confidence >= 0.65:
		count = 3
	count = mini(count, available)
	for i in range(count):
		var unit := Node3D.new()
		unit.name = "CityResponse_" + str(total_responses_dispatched + 1)
		unit.set_script(RESPONSE_UNIT_SCRIPT)
		var angle := TAU * float(i) / float(maxi(1, count)) + randf_range(-0.25, 0.25)
		unit.position = origin + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(28.0, 42.0)
		unit.set("case_id", str(request.get("case_id", "")))
		unit.set("incident_kind", str(request.get("kind", "unknown")))
		unit.set("target_position", origin)
		unit.set("has_suspect_lead", bool(request.get("has_suspect_lead", false)))
		unit.set("search_position", request.get("suspect_last_seen", Vector3.ZERO))
		unit.set("response_speed", 4.0 + severity * 1.4)
		var scene := get_tree().current_scene
		if scene == null:
			return
		scene.add_child(unit)
		_active_units.append(unit)
		total_responses_dispatched += 1
	response_dispatched.emit(str(request.get("case_id", "")), count)

func _prune_units() -> void:
	for i in range(_active_units.size() - 1, -1, -1):
		if not is_instance_valid(_active_units[i]):
			_active_units.remove_at(i)

func _spread_one_rumor() -> void:
	if _rumor_queue.is_empty():
		return
	var rumor: Dictionary = _rumor_queue.pop_front()
	var hops := int(rumor.get("hops_left", 0))
	if hops <= 0:
		return
	var visited: Dictionary = rumor.get("visited", {})
	var origin: Vector3 = rumor.get("origin", Vector3.ZERO)
	var added := 0
	for citizen in get_tree().get_nodes_in_group("city_citizen"):
		if not is_instance_valid(citizen) or not citizen.has_method("receive_world_event"):
			continue
		var citizen_id := str(citizen.get("citizen_id"))
		if citizen_id.is_empty():
			citizen_id = str(citizen.get_instance_id())
		if visited.has(citizen_id):
			continue
		if citizen.global_position.distance_to(origin) > rumor_radius * float(rumor_hops - hops + 1):
			continue
		if randf() > 0.42:
			continue
		visited[citizen_id] = true
		citizen.call("receive_world_event", "heard_incident", {
			"incident": str(rumor.get("kind", "unknown")),
			"case_id": str(rumor.get("case_id", "")),
			"origin": origin,
			"direct_witness": false
		}, float(rumor.get("severity", 0.5)) * 0.48)
		added += 1
		if added >= 8:
			break
	total_rumor_recipients += added
	if added > 0 and hops > 1:
		rumor["visited"] = visited
		rumor["hops_left"] = hops - 1
		_rumor_queue.append(rumor)

func _save_intelligence() -> void:
	var saved_cases: Array[Dictionary] = []
	for record in _case_history:
		var saved := record.duplicate(true)
		var origin: Vector3 = record.get("origin", Vector3.ZERO)
		saved["origin"] = [origin.x, origin.y, origin.z]
		saved_cases.append(saved)
	var document := {
		"version": 1,
		"case_sequence": _case_sequence,
		"player_reputation_by_city": _player_reputation_by_city,
		"recognized_citizen_memory": _recognized_citizen_memory,
		"witness_decision_totals": _witness_decision_totals,
		"case_history": saved_cases
	}
	var file := FileAccess.open(INTELLIGENCE_SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not persist city intelligence: " + str(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(document))

func _load_intelligence() -> void:
	if not FileAccess.file_exists(INTELLIGENCE_SAVE_PATH):
		return
	var file := FileAccess.open(INTELLIGENCE_SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", -1)) != 1:
		return
	_case_sequence = maxi(0, int(parsed.get("case_sequence", 0)))
	var reputation: Variant = parsed.get("player_reputation_by_city", {})
	if typeof(reputation) == TYPE_DICTIONARY:
		_player_reputation_by_city = reputation
	var decision_totals: Variant = parsed.get("witness_decision_totals", {})
	if typeof(decision_totals) == TYPE_DICTIONARY:
		for key in _witness_decision_totals.keys():
			_witness_decision_totals[key] = int(decision_totals.get(key, 0))
	var identity_memory: Variant = parsed.get("recognized_citizen_memory", {})
	if typeof(identity_memory) == TYPE_DICTIONARY:
		_recognized_citizen_memory = identity_memory
	var saved_cases: Variant = parsed.get("case_history", [])
	if typeof(saved_cases) != TYPE_ARRAY:
		return
	for saved_case in saved_cases:
		if typeof(saved_case) != TYPE_DICTIONARY:
			continue
		var record: Dictionary = saved_case.duplicate(true)
		var origin_data: Variant = record.get("origin", [])
		if typeof(origin_data) == TYPE_ARRAY and origin_data.size() == 3:
			record["origin"] = Vector3(float(origin_data[0]), float(origin_data[1]), float(origin_data[2]))
		_case_history.append(record)
		if _case_history.size() >= 80:
			break

func record_witness_decision(case_id: String, citizen_id: String, decision: String, confidence: float = 0.5) -> void:
	if case_id.is_empty() or citizen_id.is_empty():
		return
	if not _pending_witness_decisions.has(case_id):
		_pending_witness_decisions[case_id] = {"reported": [], "silent": [], "concealed": [], "false_report": []}
	var normalized := decision if decision in ["reported", "silent", "concealed", "false_report"] else "silent"
	var decisions: Dictionary = _pending_witness_decisions[case_id]
	var entries: Array = decisions.get(normalized, [])
	entries.append({"citizen_id": citizen_id, "confidence": clampf(confidence, 0.0, 1.0)})
	decisions[normalized] = entries
	_pending_witness_decisions[case_id] = decisions
	_witness_decision_totals[normalized] = int(_witness_decision_totals.get(normalized, 0)) + 1

func get_recognition_for_citizen(citizen_id: String) -> Dictionary:
	var memory: Variant = _recognized_citizen_memory.get(citizen_id, {})
	if typeof(memory) != TYPE_DICTIONARY:
		return {}
	return memory.duplicate(true)

func get_player_reputation(city_id: String = "") -> float:
	if city_id.is_empty():
		var highest := 0.0
		for value in _player_reputation_by_city.values():
			highest = maxf(highest, float(value))
		return highest
	return float(_player_reputation_by_city.get(city_id, 0.0))

func _count_recognized_witnesses() -> int:
	var total := 0
	for record in _case_history:
		total += (record.get("recognized_player_witnesses", []) as Array).size()
	return total

func get_case_history(limit: int = 20) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(mini(limit, _case_history.size())):
		result.append(_case_history[i])
	return result

func get_incident_snapshot() -> Dictionary:
	return {
		"incidents": total_incidents,
		"direct_witnesses": total_witnesses,
		"rumor_recipients": total_rumor_recipients,
		"rumors_in_flight": _rumor_queue.size(),
		"cases_opened": total_cases_opened,
		"responses_dispatched": total_responses_dispatched,
		"active_response_units": _active_units.size(),
		"recognized_player_witnesses_total": _count_recognized_witnesses(),
		"player_reputation_by_city": _player_reputation_by_city.duplicate(true),
		"witness_decision_totals": _witness_decision_totals.duplicate(true),
		"pending_dispatches": _dispatch_queue.size()
	}
