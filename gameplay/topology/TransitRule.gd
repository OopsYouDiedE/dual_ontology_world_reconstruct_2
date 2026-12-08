extends WorldRuleSystem
class_name TransitRule
## Resident rule S-05 (L2 · Spatial topology — Liminal transit & layer displacement).
## Wakes wherever any `liminal_transit` (LiminalTransitZone3D) stands.
## Runs at PHASE_WORLD (50), strictly honoring `suspended` so opening menus or F2 blueprint
## never advances dwell or lookback timers.

signal layer_ticked(zone: LiminalTransitZone3D, from_layer: int, to_layer: int)
signal transit_exited(zone: LiminalTransitZone3D, final_layer: int)
signal pursuit_severed(zone: LiminalTransitZone3D, layer: int)

const RULE_ID := "S-05"
const TITLE_ZH := "过渡换界 · 阈限跃迁"
const TITLE_EN := "Liminal transit · layer displacement"
const TAGS := ["liminal_transit"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var zones: Array[LiminalTransitZone3D] = []
var layers: Dictionary = {}          # id -> int (0, 1, 2)
var dwells: Dictionary = {}          # id -> float seconds
var warnings: Dictionary = {}        # id -> bool
var inside_map: Dictionary = {}      # id -> bool
var lookback_timers: Dictionary = {} # id -> float seconds
var severed_flag := false
var sounds := true

var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	zones.clear()
	layers.clear()
	dwells.clear()
	warnings.clear()
	inside_map.clear()
	lookback_timers.clear()
	severed_flag = false

	for n in nodes:
		if n is LiminalTransitZone3D:
			zones.append(n)
			var id: String = (n as LiminalTransitZone3D).fact_id()
			layers[id] = 0
			dwells[id] = 0.0
			warnings[id] = false
			inside_map[id] = false
			lookback_timers[id] = 0.0

func reset_all() -> void:
	severed_flag = false
	for z in zones:
		var id := z.fact_id()
		layers[id] = 0
		dwells[id] = 0.0
		warnings[id] = false
		inside_map[id] = false
		lookback_timers[id] = 0.0
		z.set_dial_visual(0, false)

func zone_by_id(id: String) -> LiminalTransitZone3D:
	for z in zones:
		if z.fact_id() == id:
			return z
	return null

func step(delta: float) -> void:
	if suspended:
		return
	var p := host.player()
	if p == null:
		return
	var pos := p.global_position + Vector3(0.0, 0.9, 0.0)
	var eye := host.eye_transform()
	var eye_fwd := -eye.basis.z
	eye_fwd.y = 0.0
	if eye_fwd.length_squared() > 0.0001:
		eye_fwd = eye_fwd.normalized()

	for z in zones:
		if not z.is_inside_tree():
			continue
		var id := z.fact_id()
		var was_in := bool(inside_map.get(id, false))
		var now_in := z.contains_point(pos)
		inside_map[id] = now_in

		if now_in:
			# S-02 quantum anchor freezes transit drift cleanly
			if bool(host.fact("anchored_" + id, false)):
				warnings[id] = false
				z.set_dial_visual(int(layers[id]), false)
				continue
			if z.mode == LiminalTransitZone3D.TransitMode.REVOLVING_DOOR:
				_step_revolving(z, id, delta)
			else:
				_step_elevator(z, id, delta, eye_fwd)
			z.set_dial_visual(int(layers[id]), bool(warnings[id]))
		elif was_in:
			# Exiting transitional space latches current layer for the outside world
			dwells[id] = 0.0
			lookback_timers[id] = 0.0
			warnings[id] = false
			z.set_dial_visual(int(layers[id]), false)
			transit_exited.emit(z, int(layers[id]))

func _step_revolving(z: LiminalTransitZone3D, id: String, delta: float) -> void:
	var d := float(dwells.get(id, 0.0)) + delta
	dwells[id] = d
	var cur := int(layers.get(id, 0))
	var target := 0
	for i in z.dwell_thresholds.size():
		if d >= z.dwell_thresholds[i]:
			target = mini(i + 1, z.layer_count - 1)
	var warn := false
	if target < z.dwell_thresholds.size():
		warn = (z.dwell_thresholds[target] - d) <= 0.6
	warnings[id] = warn
	if target > cur:
		_advance_layer(z, id, cur, target)

func _step_elevator(z: LiminalTransitZone3D, id: String, delta: float, eye_fwd: Vector3) -> void:
	var z_fwd := z.world_forward()
	var ang := rad_to_deg(eye_fwd.angle_to(z_fwd))
	warnings[id] = ang >= 90.0
	if ang >= z.lookback_angle_deg:
		var lt := float(lookback_timers.get(id, 0.0)) + delta
		lookback_timers[id] = lt
		if lt >= z.lookback_hold_sec:
			lookback_timers[id] = 0.0
			var cur := int(layers.get(id, 0))
			var nxt := mini(cur + 1, z.layer_count - 1)
			if nxt > cur:
				_advance_layer(z, id, cur, nxt)
	else:
		lookback_timers[id] = maxf(0.0, float(lookback_timers.get(id, 0.0)) - delta * 2.0)

func _advance_layer(z: LiminalTransitZone3D, id: String, from_l: int, to_l: int) -> void:
	layers[id] = to_l
	_play(Sound.latch() if to_l == 1 else Sound.thud(), z.global_position + Vector3(0.0, 2.0, 0.0), -6.0)
	layer_ticked.emit(z, from_l, to_l)
	if to_l >= 1:
		severed_flag = true
		pursuit_severed.emit(z, to_l)

func facts() -> Dictionary:
	var out := {}
	var any_in := false
	var any_displaced := false
	var debt := 0
	for z in zones:
		var id := z.fact_id()
		var l := int(layers.get(id, 0))
		out["transit_layer_" + id] = l
		out["transit_dwell_" + id] = float(dwells.get(id, 0.0))
		out["transit_warning_" + id] = bool(warnings.get(id, false))
		if bool(inside_map.get(id, false)):
			any_in = true
		if l >= 2:
			any_displaced = true
			debt += z.debt_on_displaced
	out["in_transitional_space"] = any_in
	out["transit_displaced"] = any_displaced
	out["pursuit_severed"] = severed_flag
	out["debt_s05"] = debt
	return out

func capture() -> Dictionary:
	return {
		"layers": layers.duplicate(true),
		"dwells": dwells.duplicate(true),
		"severed_flag": severed_flag,
	}

func restore(snap: Dictionary) -> void:
	layers = (snap.get("layers", {}) as Dictionary).duplicate(true)
	dwells = (snap.get("dwells", {}) as Dictionary).duplicate(true)
	severed_flag = bool(snap.get("severed_flag", false))
	for z in zones:
		var id := z.fact_id()
		z.set_dial_visual(int(layers.get(id, 0)), false)

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	for z in zones:
		out.append_array(z.rule_warnings())
		var id := z.fact_id()
		if seen.has(id):
			out.append("S-05: duplicate LiminalTransitZone3D transit_id '%s'." % id)
		seen[id] = true
		if not z.exit_switch_path.is_empty() and z.return_port_path.is_empty():
			out.append("S-05: LiminalTransitZone3D '%s' has exit_switch_path but no return_port_path (anti-softlock return required)." % id)
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for z in zones:
		var id := z.fact_id()
		parts.append("%s:L%d(%.1fs)" % [id, int(layers.get(id, 0)), float(dwells.get(id, 0.0))])
	return ", ".join(parts) if not parts.is_empty() else "no transit"

func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if not sounds or not is_inside_tree():
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 5.0
		_voice.max_distance = 35.0
		add_child(_voice)
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.global_position = at
	_voice.play()
