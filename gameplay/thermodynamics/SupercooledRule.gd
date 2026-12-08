extends WorldRuleSystem
class_name SupercooledRule
## Resident rule P-07 (L1 · Physics & Thermodynamics — Supercooled Metastable Flash Freeze).
## Wakes wherever any `supercooled_zone` or `fragile_prop` stands.
## Supports two contrasting solutions:
##   1) Quiet traversal: toggle `breath_hold_toggle` and tiptoe (`<= safe_speed_limit`) without
##      disturbing FragileTriggerProp3D nodes.
##   2) Weaponized flash-freeze: toss a pebble from outside (`nucleate_zone:<id>`) or tip a prop
##      (`nucleate_prop:<zone>:<prop>`) to flash-freeze the entire room (`supercooled_frozen_<id>`),
##      solidifying toxic pools into ice bridges or freezing pursuers.

signal breath_changed(holding: bool)
signal zone_flash_frozen(zone_id: String, reason: String)

const RULE_ID := "P-07"
const TITLE_ZH := "过冷亚稳态 · 瞬冻成核"
const TITLE_EN := "Supercooled · flash freeze"
const TAGS := ["supercooled_zone", "fragile_prop"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var zones: Array[SupercooledZone3D] = []
var props: Array[FragileTriggerProp3D] = []

var breath_holding := false
var breath_remaining := 12.0
var disturbance: Dictionary = {} # zone_id -> float (0..1)
var frozen: Dictionary = {}      # zone_id -> bool

var _prev_pos := Vector3.ZERO
var _has_prev_pos := false
var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	zones.clear()
	props.clear()
	breath_holding = false
	breath_remaining = 12.0
	disturbance.clear()
	frozen.clear()
	_has_prev_pos = false

	for n in nodes:
		if n is SupercooledZone3D:
			var z := n as SupercooledZone3D
			zones.append(z)
			var zid := z.fact_id()
			disturbance[zid] = 0.0
			frozen[zid] = false
			breath_remaining = maxf(breath_remaining, z.breath_capacity)
		elif n is FragileTriggerProp3D:
			props.append(n as FragileTriggerProp3D)

func reset_all() -> void:
	breath_holding = false
	breath_remaining = _max_breath_capacity()
	_has_prev_pos = false
	for z in zones:
		var zid := z.fact_id()
		disturbance[zid] = 0.0
		frozen[zid] = false
		z.set_visual_state(0.0, false)
	for pr in props:
		pr.reset_state()

func _max_breath_capacity() -> float:
	var cap := 12.0
	for z in zones:
		cap = maxf(cap, z.breath_capacity)
	return cap

func _find_zone(zid: String) -> SupercooledZone3D:
	for z in zones:
		if z.fact_id() == zid:
			return z
	return null

func _player_pos() -> Vector3:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p.global_position
	return Vector3.ZERO

func handle_action(action_id: String) -> bool:
	if action_id == "breath_hold_toggle":
		return _act_toggle_breath()
	if action_id.begins_with("nucleate_zone:"):
		return _act_nucleate_zone(action_id.substr(14), "remote_nucleation")
	if action_id.begins_with("nucleate_prop:"):
		var parts := action_id.substr(14).split(":")
		if parts.size() >= 2:
			return _act_nucleate_prop(parts[0], parts[1])
	return false

func _act_toggle_breath() -> bool:
	if not breath_holding and breath_remaining <= 0.1:
		return true
	breath_holding = not breath_holding
	breath_changed.emit(breath_holding)
	return true

func _act_nucleate_zone(zid: String, reason: String) -> bool:
	var z := _find_zone(zid)
	if z == null or not z.is_inside_tree():
		return false
	if not bool(frozen.get(zid, false)):
		disturbance[zid] = 1.0
		frozen[zid] = true
		z.set_visual_state(1.0, true)
		_play(Sound.latch(), z.global_position, -4.0)
		zone_flash_frozen.emit(zid, reason)
	return true

func _act_nucleate_prop(zid: String, pid: String) -> bool:
	for pr in props:
		if pr.zone_key() == zid and pr.prop_key() == pid:
			pr.set_triggered(true)
			return _act_nucleate_zone(zid, "fragile_prop")
	return _act_nucleate_zone(zid, "fragile_prop")

func step(delta: float) -> void:
	if suspended:
		return
	var ppos := _player_pos()
	var spd := 0.0
	if _has_prev_pos and delta > 0.0001:
		var d_xz := Vector2(ppos.x - _prev_pos.x, ppos.z - _prev_pos.z).length()
		if d_xz < 4.5: # ignore teleports
			spd = d_xz / delta
	_prev_pos = ppos
	_has_prev_pos = true

	var gasped := false
	var cap := _max_breath_capacity()
	if breath_holding:
		breath_remaining = maxf(0.0, breath_remaining - delta)
		if breath_remaining == 0.0:
			breath_holding = false
			gasped = true
			breath_changed.emit(false)
	else:
		breath_remaining = minf(cap, breath_remaining + delta * 2.5)

	for z in zones:
		if not z.is_inside_tree():
			continue
		var zid := z.fact_id()
		if bool(frozen.get(zid, false)):
			z.set_visual_state(1.0, true)
			continue

		var inside := z.contains_point(ppos)
		var d_val := float(disturbance.get(zid, 0.0))

		if inside:
			if gasped:
				d_val = minf(1.0, d_val + 0.65)
			elif breath_holding and spd <= z.safe_speed_limit:
				d_val = maxf(0.0, d_val - 0.25 * delta)
			elif spd > z.safe_speed_limit * 1.35:
				d_val = minf(1.0, d_val + 2.4 * delta)
			else:
				d_val = minf(1.0, d_val + 0.65 * delta)

			# Check fragile props inside this zone
			for pr in props:
				if not pr.is_inside_tree() or pr.triggered or pr.zone_key() != zid:
					continue
				var dist_p := Vector2(ppos.x - pr.global_position.x, ppos.z - pr.global_position.z).length()
				if dist_p <= pr.bump_radius and (not breath_holding or spd > z.safe_speed_limit):
					pr.set_triggered(true)
					d_val = 1.0
					break

			disturbance[zid] = d_val
			if d_val >= 1.0:
				_act_nucleate_zone(zid, "disturbance")
			else:
				z.set_visual_state(d_val, false)
		else:
			d_val = maxf(0.0, d_val - 0.35 * delta)
			disturbance[zid] = d_val
			z.set_visual_state(d_val, false)

func facts() -> Dictionary:
	var out := {}
	var ppos := _player_pos()
	var any_still := false
	for z in zones:
		var zid := z.fact_id()
		var frz := bool(frozen.get(zid, false))
		out["supercooled_disturbance_" + zid] = float(disturbance.get(zid, 0.0))
		out["supercooled_frozen_" + zid] = frz
		if z.is_inside_tree() and not frz and z.contains_point(ppos):
			any_still = true
	out["supercooled_still"] = any_still
	out["breath_holding"] = breath_holding
	return out

func capture() -> Dictionary:
	return {
		"breath_holding": breath_holding,
		"breath_remaining": breath_remaining,
		"disturbance": disturbance.duplicate(),
		"frozen": frozen.duplicate(),
	}

func restore(snap: Dictionary) -> void:
	breath_holding = bool(snap.get("breath_holding", false))
	breath_remaining = float(snap.get("breath_remaining", _max_breath_capacity()))
	disturbance = (snap.get("disturbance", {}) as Dictionary).duplicate()
	frozen = (snap.get("frozen", {}) as Dictionary).duplicate()

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_zones := {}
	for z in zones:
		out.append_array(z.rule_warnings())
		var zid := z.fact_id()
		if seen_zones.has(zid):
			out.append("P-07: duplicate SupercooledZone3D zone_id '%s'." % zid)
		seen_zones[zid] = true

	for pr in props:
		out.append_array(pr.rule_warnings())
		var zk := pr.zone_key()
		if zk != "" and not seen_zones.has(zk):
			out.append("P-07: FragileTriggerProp3D '%s' references unknown SupercooledZone3D '%s'." % [pr.name, zk])
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for z in zones:
		var zid := z.fact_id()
		parts.append("%s:%s(%.2f)" % [zid, "FROZEN" if bool(frozen.get(zid, false)) else "LIQUID", float(disturbance.get(zid, 0.0))])
	return ", ".join(parts) if not parts.is_empty() else "no supercooled zone"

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
