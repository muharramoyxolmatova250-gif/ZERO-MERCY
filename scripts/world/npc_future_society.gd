extends RefCounted
## Per-citizen model of digital identity, surveillance fatigue and economic pressure.
## This is a lightweight game simulation, not a real-world profiling service.
var citizen_id := ""
var privacy_sensitivity := 0.5
var corporate_trust := 0.5
var digital_exposure := 0.0
var surveillance_fatigue := 0.0
var economic_pressure := 0.0
var community_belonging := 0.5
var public_reputation := 0.0
var actions_recorded := 0
var last_social_pressure := "none"

func initialize(identity: String, traits: Dictionary = {}) -> void:
	citizen_id = identity
	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(hash(identity + ":future_society")))
	privacy_sensitivity = rng.randf_range(0.18, 0.94)
	corporate_trust = rng.randf_range(0.22, 0.82)
	community_belonging = clampf(float(traits.get("sociability", 0.5)) * 0.72 + rng.randf_range(0.05, 0.25), 0.0, 1.0)

func record_digital_action(action: String, sensitive: bool = false, public: bool = false) -> void:
	actions_recorded += 1
	if public:
		digital_exposure = clampf(digital_exposure + (0.035 if sensitive else 0.012), 0.0, 1.0)
		public_reputation = clampf(public_reputation + 0.004, -1.0, 1.0)
	else:
		digital_exposure = clampf(digital_exposure + (0.006 if sensitive else 0.001), 0.0, 1.0)
	if sensitive and privacy_sensitivity > 0.62:
		surveillance_fatigue = clampf(surveillance_fatigue + 0.018, 0.0, 1.0)
		last_social_pressure = "privacy_concern:" + action
	elif public:
		last_social_pressure = "public_visibility:" + action

func process_society_pressure(context: Dictionary) -> void:
	var financial := clampf(float(context.get("financial_pressure", 0.0)), 0.0, 1.0)
	var stress := clampf(float(context.get("stress", 0.0)), 0.0, 1.0)
	var social := clampf(float(context.get("social_need", 0.5)), 0.0, 1.0)
	economic_pressure = move_toward(economic_pressure, financial, 0.08)
	var exposure_pressure := maxf(0.0, digital_exposure - 0.35) * privacy_sensitivity
	surveillance_fatigue = clampf(surveillance_fatigue + exposure_pressure * 0.012 - 0.004, 0.0, 1.0)
	community_belonging = move_toward(community_belonging, 1.0 - social, 0.006)
	if economic_pressure > 0.68:
		corporate_trust = maxf(0.0, corporate_trust - 0.003)
	elif stress < 0.3 and economic_pressure < 0.25:
		corporate_trust = minf(1.0, corporate_trust + 0.001)
	if surveillance_fatigue > 0.72:
		last_social_pressure = "surveillance_fatigue"
	elif economic_pressure > 0.72:
		last_social_pressure = "economic_strain"

func evaluate_goal_biases(context: Dictionary) -> Dictionary:
	var stress := clampf(float(context.get("stress", 0.0)), 0.0, 1.0)
	var curiosity := clampf(float(context.get("curiosity", 0.5)), 0.0, 1.0)
	var bias := {}
	if surveillance_fatigue > 0.42:
		bias["avoid_crowd"] = surveillance_fatigue * 0.34
		bias["rest"] = surveillance_fatigue * 0.16
		bias["explore"] = curiosity * privacy_sensitivity * 0.12
	if economic_pressure > 0.55:
		bias["work"] = economic_pressure * (1.0 - corporate_trust) * 0.28
		bias["rest"] = -economic_pressure * 0.08
	if community_belonging < 0.25 and float(context.get("social_need", 0.5)) > 0.5:
		bias["social"] = 0.12
	if stress > 0.72 and corporate_trust < 0.3:
		bias["avoid_crowd"] = float(bias.get("avoid_crowd", 0.0)) + 0.1
	return bias

func react_to_public_event(topic: String, severity: float) -> void:
	var weight := clampf(severity, 0.0, 1.0)
	if topic in ["surveillance", "data_leak", "corporate_abuse"]:
		surveillance_fatigue = clampf(surveillance_fatigue + weight * privacy_sensitivity * 0.16, 0.0, 1.0)
		corporate_trust = clampf(corporate_trust - weight * 0.12, 0.0, 1.0)
		last_social_pressure = topic
	elif topic in ["community_help", "public_service"]:
		community_belonging = clampf(community_belonging + weight * 0.1, 0.0, 1.0)
		last_social_pressure = topic
	elif topic in ["layoffs", "price_spike", "housing_crisis"]:
		economic_pressure = clampf(economic_pressure + weight * 0.12, 0.0, 1.0)
		corporate_trust = clampf(corporate_trust - weight * 0.04, 0.0, 1.0)
		last_social_pressure = topic

func get_snapshot() -> Dictionary:
	return {
		"privacy_sensitivity": privacy_sensitivity,
		"corporate_trust": corporate_trust,
		"digital_exposure": digital_exposure,
		"surveillance_fatigue": surveillance_fatigue,
		"economic_pressure": economic_pressure,
		"community_belonging": community_belonging,
		"public_reputation": public_reputation,
		"actions_recorded": actions_recorded,
		"last_social_pressure": last_social_pressure
	}
