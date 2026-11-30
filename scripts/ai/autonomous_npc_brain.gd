extends Node
class_name AutonomousNPCBrain
## Reusable utility-based decision core for ZERO MERCY ambient and story NPCs.
## This node chooses intentions; an NPC controller is responsible for navigation,
## animation, dialogue, work interactions, and other physical execution.

signal intention_changed(intention: String, context: Dictionary)
signal memory_recorded(memory: Dictionary)

@export var decision_interval: float = 2.0
@export var memory_limit: int = 40
@export var needs_decay_per_minute: float = 0.8
@export var game_minutes_per_real_second: float = 1.0
@export var autonomous: bool = true

var needs: Dictionary = {
	"energy": 82.0,
	"hunger": 12.0,
	"thirst": 8.0,
	"social": 65.0,
	"safety": 95.0,
	"comfort": 75.0
}
var goals: Array[Dictionary] = []
var memories: Array[Dictionary] = []
var relationships: Dictionary = {}
var traits: Dictionary = {
	"curiosity": 0.5,
	"ambition": 0.5,
	"sociability": 0.5,
	"caution": 0.5
}
var current_intention: String = "idle"
var current_context: Dictionary = {}
var world_stimuli: Array[Dictionary] = []
var _decision_clock: float = 0.0
var _world_minutes: float = 8.0 * 60.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_decision_clock = _rng.randf_range(0.0, decision_interval)


func _process(delta: float) -> void:
	if not autonomous:
		return
	_decision_clock += delta
	_world_minutes = fmod(_world_minutes + delta * game_minutes_per_real_second, 1440.0)
	_update_needs(delta)
	if _decision_clock >= decision_interval:
		_decision_clock = 0.0
		_choose_intention()


func set_world_time(hour: int, minute: int = 0) -> void:
	_world_minutes = float(posmod(hour, 24) * 60 + clampi(minute, 0, 59))


func get_world_hour() -> int:
	return int(_world_minutes / 60.0) % 24


func set_need(need_name: String, value: float) -> void:
	if needs.has(need_name):
		needs[need_name] = clampf(value, 0.0, 100.0)


func add_goal(goal_id: String, description: String, priority: float = 0.5) -> void:
	goals.append({
		"id": goal_id,
		"description": description,
		"priority": clampf(priority, 0.0, 1.0),
		"created_at": _world_minutes
	})


func remove_goal(goal_id: String) -> void:
	for i in range(goals.size() - 1, -1, -1):
		if str(goals[i].get("id", "")) == goal_id:
			goals.remove_at(i)


func remember(event: String, details: Dictionary = {}, importance: float = 0.5) -> void:
	var entry := {
		"event": event,
		"details": details.duplicate(true),
		"importance": clampf(importance, 0.0, 1.0),
		"world_time": _world_minutes
	}
	memories.append(entry)
	while memories.size() > maxi(memory_limit, 1):
		var least_important := 0
		for i in range(1, memories.size()):
			if float(memories[i].get("importance", 0.0)) < float(memories[least_important].get("importance", 0.0)):
				least_important = i
		memories.remove_at(least_important)
	memory_recorded.emit(entry)


func set_relationship(other_id: String, affinity: float, trust: float = 0.5) -> void:
	relationships[other_id] = {
		"affinity": clampf(affinity, -1.0, 1.0),
		"trust": clampf(trust, 0.0, 1.0),
		"last_interaction": _world_minutes
	}


func receive_stimulus(kind: String, data: Dictionary = {}, urgency: float = 0.5) -> void:
	world_stimuli.append({
		"kind": kind,
		"data": data.duplicate(true),
		"urgency": clampf(urgency, 0.0, 1.0),
		"time": _world_minutes
	})
	remember("stimulus:" + kind, data, urgency)
	if world_stimuli.size() > 20:
		world_stimuli.pop_front()
	if urgency >= 0.85:
		_choose_intention()


func _update_needs(delta: float) -> void:
	var decay: float = needs_decay_per_minute * delta / 60.0
	needs["hunger"] = clampf(float(needs["hunger"]) + decay * 1.0, 0.0, 100.0)
	needs["thirst"] = clampf(float(needs["thirst"]) + decay * 1.35, 0.0, 100.0)
	needs["energy"] = clampf(float(needs["energy"]) - decay * 0.8, 0.0, 100.0)
	needs["social"] = clampf(float(needs["social"]) - decay * 0.22, 0.0, 100.0)
	needs["comfort"] = clampf(float(needs["comfort"]) - decay * 0.08, 0.0, 100.0)


func _choose_intention() -> void:
	var candidates: Array[Dictionary] = []
	_add_candidate(candidates, "sleep", _need_score("energy", 18.0), {"reason": "low_energy"})
	_add_candidate(candidates, "find_food", _need_score("hunger", 22.0), {"reason": "hunger"})
	_add_candidate(candidates, "find_water", _need_score("thirst", 18.0), {"reason": "thirst"})
	_add_candidate(candidates, "socialize", _need_score("social", 28.0) * (0.6 + float(traits["sociability"])), {"reason": "social_need"})
	_add_candidate(candidates, "seek_shelter", _need_score("comfort", 25.0), {"reason": "comfort"})
	_add_candidate(candidates, "work", _work_score(), {"reason": "personal_goal"})
	_add_candidate(candidates, "explore", float(traits["curiosity"]) * _daylight_factor(), {"reason": "curiosity"})
	_add_candidate(candidates, "idle_observe", 0.12, {"reason": "no_urgent_need"})

	for stimulus in world_stimuli:
		var urgency := float(stimulus.get("urgency", 0.0))
		var kind := str(stimulus.get("kind", ""))
		if kind == "danger":
			_add_candidate(candidates, "flee_or_hide", urgency * (0.6 + float(traits["caution"])), {"reason": "perceived_danger", "stimulus": stimulus.get("data", {})})
		elif kind == "opportunity":
			_add_candidate(candidates, "investigate_opportunity", urgency * (0.5 + float(traits["ambition"])), {"reason": "opportunity", "stimulus": stimulus.get("data", {})})
		elif kind == "conversation":
			_add_candidate(candidates, "respond_to_person", urgency * 0.65, {"reason": "social_stimulus", "stimulus": stimulus.get("data", {})})

	if candidates.is_empty():
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)
	var selected: Dictionary = candidates[0]
	var next_intention := str(selected["name"])
	if next_intention != current_intention:
		current_intention = next_intention
		current_context = selected.get("context", {}).duplicate(true)
		intention_changed.emit(current_intention, current_context)


func _add_candidate(list: Array[Dictionary], name: String, score: float, context: Dictionary) -> void:
	list.append({
		"name": name,
		"score": clampf(score + _rng.randf_range(-0.025, 0.025), 0.0, 1.5),
		"context": context
	})


func _need_score(need_name: String, threshold: float) -> float:
	var value := float(needs.get(need_name, 0.0))
	return clampf((value - threshold) / (100.0 - threshold), 0.0, 1.0)


func _work_score() -> float:
	var score := 0.0
	var hour := get_world_hour()
	if hour >= 7 and hour <= 18:
		score = 0.48
	elif hour >= 19 and hour <= 21:
		score = 0.18
	for goal in goals:
		score = maxf(score, float(goal.get("priority", 0.0)) * 0.9)
	return score * (0.7 + float(traits["ambition"]) * 0.6)


func _daylight_factor() -> float:
	var hour := get_world_hour()
	return 1.0 if hour >= 6 and hour <= 20 else 0.25


func report_action_result(success: bool, outcome: String, details: Dictionary = {}, performed_intention: String = "") -> void:
	remember("action:" + outcome, {"success": success, "details": details, "intention": performed_intention}, 0.65 if not success else 0.35)
	if success:
		# Physical controllers may execute a mapped goal rather than the brain's
		# latest intention. Use the reported action so the correct need is restored.
		var resolved_intention := performed_intention if not performed_intention.is_empty() else current_intention
		match resolved_intention:
			"sleep":
				set_need("energy", float(needs["energy"]) + 35.0)
			"find_food":
				set_need("hunger", float(needs["hunger"]) - 45.0)
			"find_water":
				set_need("thirst", float(needs["thirst"]) - 55.0)
			"socialize", "respond_to_person":
				set_need("social", float(needs["social"]) - 35.0)
	world_stimuli.clear()
