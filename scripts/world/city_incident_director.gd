extends Node
## Local emergent incident network: witnesses perceive events, react, and spread
## imperfect reports to nearby citizens. This is a simulation layer, not a police AI.
signal incident_reported(kind: String, witness_count: int)

@export var witness_radius := 58.0
@export var rumor_radius := 34.0
@export var max_direct_witnesses := 24
@export var rumor_hops := 2
@export var rumor_interval := 0.9

var _rumor_queue: Array[Dictionary] = []
var _rumor_clock := 0.0
var _recent_incidents: Dictionary = {}
var total_incidents := 0
var total_witnesses := 0
var total_rumor_recipients := 0

func _process(delta: float) -> void:
	_rumor_clock += delta
	if _rumor_clock < rumor_interval:
		return
	_rumor_clock = 0.0
	_spread_one_rumor()

func report_incident(origin: Vector3, kind: String, instigator: Node = null, severity: float = 0.65) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var cooldown_key := kind + ":" + str(Vector2i(roundi(origin.x / 8.0), roundi(origin.z / 8.0)))
	if float(_recent_incidents.get(cooldown_key, -100.0)) + 0.35 > now:
		return
	_recent_incidents[cooldown_key] = now
	var witnesses := 0
	var visited: Dictionary = {}
	var citizens := get_tree().get_nodes_in_group("city_citizen")
	for citizen in citizens:
		if not is_instance_valid(citizen) or not citizen.has_method("receive_world_event"):
			continue
		var distance := citizen.global_position.distance_to(origin)
		if distance > witness_radius:
			continue
		var falloff := 1.0 - distance / witness_radius
		var perception := clampf(0.38 + falloff * 0.58, 0.15, 0.98)
		if randf() > perception:
			continue
		var citizen_id := str(citizen.get("citizen_id"))
		if citizen_id.is_empty():
			citizen_id = str(citizen.get_instance_id())
		visited[citizen_id] = true
		citizen.call("receive_world_event", kind, {
			"origin": origin,
			"distance": distance,
			"severity": severity,
			"direct_witness": true
		}, clampf(severity * (0.65 + falloff * 0.45), 0.1, 1.0))
		witnesses += 1
		if witnesses >= max_direct_witnesses:
			break
	if witnesses > 0:
		_rumor_queue.append({
			"kind": kind,
			"origin": origin,
			"visited": visited,
			"hops_left": rumor_hops,
			"severity": severity,
			"source_time": now
		})
	total_incidents += 1
	total_witnesses += witnesses
	incident_reported.emit(kind, witnesses)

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

func get_incident_snapshot() -> Dictionary:
	return {
		"incidents": total_incidents,
		"direct_witnesses": total_witnesses,
		"rumor_recipients": total_rumor_recipients,
		"rumors_in_flight": _rumor_queue.size()
	}
