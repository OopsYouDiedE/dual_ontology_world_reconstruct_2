extends RefCounted
class_name EnvFacts
## Field-derived facts (RuleVocabulary.FACTS) at one point: what an actor standing there could
## observe from the environment alone. Levels add what depends on the actor's own history
## (doors he closed, the corridor he just walked, the two clocks he passed, what he holds).
## The editor's probe uses this too, so a designer sees which rules a spot would trigger.

const PALE_PHI := 0.45
const LEAN := 0.22
const SHOES := 0.1

## `lamp_height`: height of a hand-held flame above the floor (rules document: ~0.8 m).
static func from_sample(s: EnvSample, sys = null, lantern_lit := true, lamp_sample: EnvSample = null) -> Dictionary:
	var dew := 0.75
	var chime_active := false
	var chime_near := false
	if sys != null:
		var c = sys.climate()
		if c != null:
			dew = float(c.get("mist_dew_humidity"))
		chime_active = bool(sys.chime_active)
		chime_near = sys.seconds_to_chime() <= 60.0
	var lamp := lamp_sample if lamp_sample != null else s
	var lean := lamp.wind + 0.9 * (-lamp.grad_phi)
	lean.y = 0.0
	return {
		"mist_above_shoes": s.tide_height >= SHOES and s.humidity >= dew,
		"lantern_lit": lantern_lit,
		"lantern_pale": lantern_lit and lamp.phi >= PALE_PHI,
		"lantern_leaning": lantern_lit and lean.length() >= LEAN,
		"room_no_draught": s.draught_free,
		"walking_with_lantern": lantern_lit,
		"extra_shadow": lantern_lit and s.presence >= 0.3,
		"reflection_lag": s.glass_lag >= 0.2,
		"reflection_stranger": s.presence >= 0.3,
		"exterior_sound": s.exterior_sound != "",
		"in_anomaly_zone": not s.anchored,
		"chime_near": chime_near,
		"chime_active": chime_active,
		"clock_stopped_here": s.time_rate < 0.02,
	}
