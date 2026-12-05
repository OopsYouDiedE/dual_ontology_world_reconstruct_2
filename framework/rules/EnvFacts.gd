extends RefCounted
class_name EnvFacts
## Field-derived facts (RuleVocabulary.FACTS) at one point: what an actor standing there could
## observe from the 1900 environment field alone. Levels add actor-history facts (e.g. steps walked,
## checkout bell status, items held or out of place).

const CYAN_PHI := 0.45
const COLD_THRESHOLD_C := 6.0

## Derive observable 1900 world-OS facts from an EnvSample.
static func from_sample(s: EnvSample, sys = null, lantern_lit := true, lamp_sample: EnvSample = null) -> Dictionary:
	var chime_active := false
	var chime_imminent := false
	if sys != null:
		chime_active = bool(sys.chime_active)
		chime_imminent = sys.seconds_to_chime() <= 10.0 and not chime_active
	var lamp := lamp_sample if lamp_sample != null else s
	var g_mag: float = s.g_magnitude() if s.has_method("g_magnitude") else s.g_eff.length()
	var pendulum_drift := absf(g_mag - EnvSample.G_STANDARD) > 0.45
	return {
		"outside_warm_tile": s.temperature <= COLD_THRESHOLD_C,
		"gas_flame_cyan": lantern_lit and lamp.phi >= CYAN_PHI,
		"room_no_draught": s.draught_free,
		"room_unanchored": not s.anchored,
		"in_hourly_shift": chime_active and not s.anchored,
		"chime_imminent": chime_imminent,
		"chime_active": chime_active,
		"pendulum_double_tick": pendulum_drift,
		"anomaly_in_sight": s.presence >= 0.3,
		"glass_reflection_missing": s.glass_lag >= 0.2 or s.presence >= 0.3,
		"voice_calling_behind": s.exterior_sound != "",
		"supercooled_still": s.temperature <= -8.0 and s.draught_free,
		"wallpaper_jittering": s.metric_doppler >= 0.35,
		"causal_deficit_high": s.boundary_pressure >= 0.75,
		"clock_stopped_here": s.time_rate < 0.02,
	}
