extends WorldRuleSystem
class_name CelestialTideRule
## Resident rule T-03 (L3 · Time & Causality — Celestial Tide Stairs & Star-Locked Iron Coffer).
## Wakes wherever any `celestial_armillary` or `star_chest` stands.
## Tracks celestial alignment windows (`alignment_window = 180s`), supports manual brass armillary
## calibration (`armillary_align:<id>`), applies 30s star-skew backlash on off-alignment prying,
## emits seepage/stone-rumble warnings in the final 45s, and evacuates players via emergency shaft
## when the crypt submerges.

signal alignment_changed(armillary_id: String, aligned: bool)
signal star_chest_opened_signal(chest_id: String, succeeded: bool)
signal crypt_evacuated(armillary_id: String)

const RULE_ID := "T-03"
const TITLE_ZH := "天象潮汐 · 星位铁匣"
const TITLE_EN := "Celestial tide · star coffer"
const TAGS := ["celestial_armillary", "star_chest"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var armillaries: Array[CelestialArmillary3D] = []
var chests: Array[StarLockedChest3D] = []

var aligned: Dictionary = {}      # armillary_id -> bool
var window_left: Dictionary = {}  # armillary_id -> float
var closed_left: Dictionary = {}  # armillary_id -> float
var submerged: Dictionary = {}    # armillary_id -> bool
var chest_opened: Dictionary = {} # chest_id -> bool
var pry_penalties := 0
var evacuations := 0

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	armillaries.clear()
	chests.clear()
	aligned.clear()
	window_left.clear()
	closed_left.clear()
	submerged.clear()
	chest_opened.clear()
	pry_penalties = 0
	evacuations = 0

	for n in nodes:
		if n is CelestialArmillary3D:
			var a := n as CelestialArmillary3D
			armillaries.append(a)
			var aid := a.fact_id()
			aligned[aid] = a.start_aligned
			window_left[aid] = a.alignment_window if a.start_aligned else 0.0
			closed_left[aid] = 0.0 if a.start_aligned else a.closed_cycle
			submerged[aid] = not a.start_aligned
		elif n is StarLockedChest3D:
			var c := n as StarLockedChest3D
			chests.append(c)
			chest_opened[c.fact_id()] = false

func reset_all() -> void:
	pry_penalties = 0
	evacuations = 0
	for a in armillaries:
		var aid := a.fact_id()
		aligned[aid] = a.start_aligned
		window_left[aid] = a.alignment_window if a.start_aligned else 0.0
		closed_left[aid] = 0.0 if a.start_aligned else a.closed_cycle
		submerged[aid] = not a.start_aligned
		a.set_visual_state(a.start_aligned, false, not a.start_aligned)
	for c in chests:
		chest_opened[c.fact_id()] = false
		c.reset_state()

func _find_armillary(aid: String) -> CelestialArmillary3D:
	for a in armillaries:
		if a.fact_id() == aid:
			return a
	return null

func _find_chest(cid: String) -> StarLockedChest3D:
	for c in chests:
		if c.fact_id() == cid:
			return c
	return null

func _player_node() -> Node3D:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p
	return null

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("armillary_align:"):
		return _act_align(action_id.substr(16))
	if action_id.begins_with("pry_star_chest:"):
		return _act_pry(action_id.substr(15))
	return false

func _act_align(aid: String) -> bool:
	var a := _find_armillary(aid)
	if a == null or not a.is_inside_tree():
		return false
	aligned[aid] = true
	window_left[aid] = a.alignment_window
	closed_left[aid] = 0.0
	submerged[aid] = false
	a.set_visual_state(true, a.alignment_window <= a.warning_threshold, false)
	_play(Sound.latch(), a.global_position, -5.0)
	alignment_changed.emit(aid, true)
	return true

func _act_pry(cid: String) -> bool:
	var c := _find_chest(cid)
	if c == null or not c.is_inside_tree():
		return false
	if bool(chest_opened.get(cid, false)):
		return true
	var aid := c.armillary_key()
	if bool(aligned.get(aid, false)):
		chest_opened[cid] = true
		c.set_opened(true)
		_play(Sound.latch(), c.global_position, -5.0)
		star_chest_opened_signal.emit(cid, true)
		return true

	# Off-alignment pry backlash: skews star phase (+pry_penalty_seconds closed delay)
	pry_penalties += 1
	if closed_left.has(aid):
		closed_left[aid] = float(closed_left[aid]) + c.pry_penalty_seconds
	c.flash_backlash()
	_play(Sound.thud(), c.global_position, -4.0)
	star_chest_opened_signal.emit(cid, false)
	return true

func step(delta: float) -> void:
	if suspended:
		return
	var p := _player_node()

	for a in armillaries:
		if not a.is_inside_tree():
			continue
		var aid := a.fact_id()
		if bool(aligned.get(aid, false)):
			var rem := maxf(0.0, float(window_left.get(aid, 0.0)) - delta)
			window_left[aid] = rem
			if rem == 0.0:
				aligned[aid] = false
				submerged[aid] = true
				closed_left[aid] = a.closed_cycle
				if p != null and a.contains_crypt_point(p.global_position) and not a.escape_shaft_marker.is_empty():
					p.global_position = a.resolve_escape_position(p.global_position)
					if p is CharacterBody3D:
						(p as CharacterBody3D).velocity = Vector3.ZERO
					evacuations += 1
					crypt_evacuated.emit(aid)
				_play(Sound.thud(), a.global_position, -4.0)
				alignment_changed.emit(aid, false)
			a.set_visual_state(bool(aligned[aid]), bool(aligned[aid]) and rem <= a.warning_threshold, bool(submerged[aid]))
		else:
			var cl := maxf(0.0, float(closed_left.get(aid, 0.0)) - delta)
			closed_left[aid] = cl
			if cl == 0.0:
				aligned[aid] = true
				submerged[aid] = false
				window_left[aid] = a.alignment_window
				_play(Sound.lamp_click(), a.global_position, -6.0)
				alignment_changed.emit(aid, true)
			a.set_visual_state(bool(aligned[aid]), false, bool(submerged[aid]))

func facts() -> Dictionary:
	var out := {}
	var any_aligned := false
	for a in armillaries:
		var aid := a.fact_id()
		var al := bool(aligned.get(aid, false))
		var rem := float(window_left.get(aid, 0.0))
		if al:
			any_aligned = true
		out["stars_aligned_" + aid] = al
		out["celestial_window_left_" + aid] = rem
		out["celestial_warning_" + aid] = al and rem <= a.warning_threshold
		out["celestial_submerged_" + aid] = bool(submerged.get(aid, false))
	out["stars_aligned"] = any_aligned
	for c in chests:
		var cid := c.fact_id()
		out["star_chest_opened_" + cid] = bool(chest_opened.get(cid, false))
	return out

func capture() -> Dictionary:
	return {
		"aligned": aligned.duplicate(),
		"window_left": window_left.duplicate(),
		"closed_left": closed_left.duplicate(),
		"submerged": submerged.duplicate(),
		"chest_opened": chest_opened.duplicate(),
	}

func restore(snap: Dictionary) -> void:
	aligned = (snap.get("aligned", {}) as Dictionary).duplicate()
	window_left = (snap.get("window_left", {}) as Dictionary).duplicate()
	closed_left = (snap.get("closed_left", {}) as Dictionary).duplicate()
	submerged = (snap.get("submerged", {}) as Dictionary).duplicate()
	chest_opened = (snap.get("chest_opened", {}) as Dictionary).duplicate()
	for c in chests:
		c.set_opened(bool(chest_opened.get(c.fact_id(), false)))

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_arm := {}
	for a in armillaries:
		out.append_array(a.rule_warnings())
		var aid := a.fact_id()
		if seen_arm.has(aid):
			out.append("T-03: duplicate CelestialArmillary3D armillary_id '%s'." % aid)
		seen_arm[aid] = true

	var seen_chests := {}
	for c in chests:
		out.append_array(c.rule_warnings())
		var cid := c.fact_id()
		if seen_chests.has(cid):
			out.append("T-03: duplicate StarLockedChest3D chest_id '%s'." % cid)
		seen_chests[cid] = true
		var ak := c.armillary_key()
		if ak != "" and not seen_arm.has(ak):
			out.append("T-03: StarLockedChest3D '%s' references unknown CelestialArmillary3D '%s'." % [c.name, ak])
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for a in armillaries:
		var aid := a.fact_id()
		parts.append("%s:%s(%.0fs)" % [aid, "ALIGNED" if bool(aligned.get(aid, false)) else "SUBMERGED", float(window_left.get(aid, 0.0))])
	return ", ".join(parts) if not parts.is_empty() else "no armillary"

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
