extends WorldRuleSystem
class_name VolumeConservationRule
## Resident rule P-03 (L1 · Thermodynamics — Equal-Volume Conservation & Cavitation Cavity).
## Wakes wherever any `volume_slot`, `volume_zone`, or `volume_prop` stands.
## Runs at PHASE_WORLD (50) — before B-01 (85) — so collapsing slots feed `debt_p03`
## directly into the Brass Ledger in the same physics frame.

signal slot_state_changed(slot_id: String, from_state: String, to_state: String)
signal prop_picked(prop_id: String)
signal prop_placed(prop_id: String, slot_id: String)

const RULE_ID := "P-03"
const TITLE_ZH := "等体积补位 · 气蚀空腔"
const TITLE_EN := "Equal-Volume Conservation · Cavity"
const TAGS := ["volume_slot", "volume_zone", "volume_prop"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var slots: Array[VolumeSlot3D] = []
var zones: Array[VolumeAnomalyZone3D] = []
var props: Array[VolumeProp3D] = []
var legacy_items: Array[EnvVolumeItem3D] = []
var carried_prop: VolumeProp3D = null
var sounds := true

var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	slots.clear()
	zones.clear()
	props.clear()
	legacy_items.clear()
	carried_prop = null

	for n in nodes:
		if n is VolumeSlot3D:
			slots.append(n)
		elif n is VolumeAnomalyZone3D:
			zones.append(n)
		elif n is VolumeProp3D:
			props.append(n)

	if host != null and host.scope != null:
		for n in WorldRuleHost.tagged_in(host.scope, PackedStringArray([EnvVolumeItem3D.GROUP])):
			if n is EnvVolumeItem3D:
				legacy_items.append(n)

	# Lock auto required_units from initial items inside each slot
	for sl in slots:
		sl.cavity_timer = 0.0
		sl.overload_timer = 0.0
		var init_sum := _sum_slot_units(sl)
		sl.effective_required = sl.required_units if sl.required_units > 0 else init_sum
		sl.current_units = init_sum
		sl.slot_state = "balanced" if init_sum == sl.effective_required else ("overloaded" if init_sum > sl.effective_required else "open")
		sl.sync_visuals()

func reset_all() -> void:
	carried_prop = null
	for p in props:
		p.reset_home()
	for sl in slots:
		sl.cavity_timer = 0.0
		sl.overload_timer = 0.0
		var init_sum := _sum_slot_units(sl)
		sl.effective_required = sl.required_units if sl.required_units > 0 else init_sum
		sl.current_units = init_sum
		sl.slot_state = "balanced" if init_sum == sl.effective_required else ("overloaded" if init_sum > sl.effective_required else "open")
		sl.sync_visuals()
	for z in zones:
		z.set_collapsed_visual(false)

func slot_by_id(sid: String) -> VolumeSlot3D:
	for sl in slots:
		if sl.fact_id() == sid:
			return sl
	return null

func prop_by_id(pid: String) -> VolumeProp3D:
	for p in props:
		if p.resolved_id() == pid:
			return p
	return null

func _sum_slot_units(sl: VolumeSlot3D) -> int:
	if not sl.is_inside_tree():
		return sl.effective_required
	var total := 0
	var center := sl.global_position
	var r := sl.slot_radius
	for p in props:
		if not p.present():
			continue
		var d := Vector2(p.global_position.x - center.x, p.global_position.z - center.z).length()
		if d <= r:
			total += p.volume_units()
	for it in legacy_items:
		if not it.present():
			continue
		var pos := it.item().global_position
		var d := Vector2(pos.x - center.x, pos.z - center.z).length()
		if d <= r:
			total += it.volume_units()
	return total

func step(delta: float) -> void:
	if suspended:
		return
	for sl in slots:
		if not sl.is_inside_tree():
			continue
		var prev := sl.slot_state
		var cur := _sum_slot_units(sl)
		var req := sl.effective_required
		sl.current_units = cur

		if cur == req:
			sl.cavity_timer = 0.0
			sl.overload_timer = 0.0
			if sl.slot_state != "collapsed" or sl.auto_reset_on_refill:
				sl.slot_state = "balanced"
		elif cur > req:
			sl.cavity_timer = 0.0
			sl.overload_timer += delta
			if sl.slot_state != "collapsed":
				sl.slot_state = "overloaded"
		else:
			sl.overload_timer = 0.0
			if sl.slot_state != "collapsed":
				sl.slot_state = "open"
				sl.cavity_timer += delta
				if sl.cavity_timer >= sl.cavity_grace:
					sl.slot_state = "collapsed"

		if sl.slot_state != prev:
			sl.sync_visuals()
			if sl.slot_state == "collapsed":
				_play(Sound.thud(), sl.global_position, -4.0)
			elif sl.slot_state == "balanced":
				_play(Sound.latch(), sl.global_position, -7.0)
			else:
				_play(Sound.creak(), sl.global_position, -9.0)
			slot_state_changed.emit(sl.fact_id(), prev, sl.slot_state)
		else:
			sl.sync_visuals()

	for z in zones:
		if not z.is_inside_tree():
			continue
		var any_col := false
		for sl in slots:
			if sl.is_inside_tree() and sl.slot_state == "collapsed" and z.contains_point(sl.global_position):
				any_col = true
				break
		z.set_collapsed_visual(any_col)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("vol_pick:"):
		return _act_pick(action_id.substr(9))
	if action_id.begins_with("vol_place:"):
		return _act_place(action_id.substr(10))
	if action_id == "vol_drop":
		return _act_drop()
	return false

func _act_pick(pid: String) -> bool:
	var p := prop_by_id(pid)
	if p == null:
		return false
	if carried_prop == p:
		return true
	if carried_prop != null:
		_act_drop()
	carried_prop = p
	p.set_carried(true)
	_play(Sound.lamp_click(), p.global_position if p.is_inside_tree() else Vector3.ZERO, -8.0)
	prop_picked.emit(pid)
	return true

func _act_place(sid: String) -> bool:
	if carried_prop == null:
		return false
	var sl := slot_by_id(sid)
	if sl == null or not sl.is_inside_tree():
		return false
	var p := carried_prop
	carried_prop = null
	# Count existing props on slot so combined props sit neatly side-by-side inside slot_radius
	var existing := 0
	for other in props:
		if other != p and other.present():
			var d := Vector2(other.global_position.x - sl.global_position.x, other.global_position.z - sl.global_position.z).length()
			if d <= sl.slot_radius:
				existing += 1
	var offset := Vector3(-0.16 + 0.16 * existing, 0.08, 0.0)
	p.set_carried(false, sl.global_position + offset)
	_play(Sound.lamp_click(), sl.global_position, -7.0)
	prop_placed.emit(p.resolved_id(), sid)
	return true

func _act_drop() -> bool:
	if carried_prop == null:
		return false
	var p := carried_prop
	carried_prop = null
	var pl := host.player()
	var pos := (pl.global_position + Vector3(0.0, 0.12, 0.0)) if pl != null else p.global_position
	p.set_carried(false, pos)
	_play(Sound.thud(), pos, -10.0)
	return true

func facts() -> Dictionary:
	var out := {}
	var any_open := false
	var any_col := false
	var debt := 0
	for sl in slots:
		var id := sl.fact_id()
		out["volume_req_" + id] = sl.effective_required
		out["volume_cur_" + id] = sl.current_units
		out["volume_state_" + id] = sl.slot_state
		out["volume_balanced_" + id] = (sl.slot_state == "balanced")
		out["volume_collapsed_" + id] = (sl.slot_state == "collapsed")
		if sl.is_inside_tree():
			if sl.slot_state == "open":
				any_open = true
			elif sl.slot_state == "collapsed":
				any_col = true
				debt += sl.debt_on_collapse
	out["volume_cavity_open"] = any_open
	out["volume_any_collapsed"] = any_col
	out["debt_p03"] = debt
	return out

func capture() -> Dictionary:
	var sl_snap := {}
	for sl in slots:
		sl_snap[sl.fact_id()] = {
			"state": sl.slot_state,
			"cavity": sl.cavity_timer,
			"req": sl.effective_required,
		}
	return {"slots": sl_snap}

func restore(snap: Dictionary) -> void:
	var ss: Dictionary = snap.get("slots", {})
	for sl in slots:
		var id := sl.fact_id()
		if ss.has(id):
			var d: Dictionary = ss[id]
			sl.slot_state = str(d.get("state", "balanced"))
			sl.cavity_timer = float(d.get("cavity", 0.0))
			sl.effective_required = int(d.get("req", sl.effective_required))
			sl.sync_visuals()

func _can_subset_sum(weights: Array[int], target: int) -> bool:
	if target <= 0:
		return true
	var dp := {}
	dp[0] = true
	for w in weights:
		var keys_now := dp.keys()
		for s in keys_now:
			var nxt := int(s) + w
			if nxt == target:
				return true
			if nxt < target:
				dp[nxt] = true
	return dp.has(target)

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	for sl in slots:
		out.append_array(sl.rule_warnings())
		if sl.effective_required <= 0:
			out.append("P-03: VolumeSlot3D '%s' has required_units == 0 and no initial volume prop inside its radius." % sl.fact_id())
	for z in zones:
		out.append_array(z.rule_warnings())
	for p in props:
		out.append_array(p.rule_warnings())

	# Check overlapping slots
	for i in slots.size():
		for j in range(i + 1, slots.size()):
			var a := slots[i]
			var b := slots[j]
			if a.is_inside_tree() and b.is_inside_tree():
				var d := Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
				if d < a.slot_radius + b.slot_radius:
					out.append("P-03: VolumeSlot3D '%s' and '%s' overlap (dist %.2f < %.2f)." % [a.fact_id(), b.fact_id(), d, a.slot_radius + b.slot_radius])

	# Subset-sum check: for each slot, ensure external props (including props in out-of-tree variants) can satisfy required_units
	for sl in slots:
		if sl.effective_required <= 0:
			continue
		var ext_weights: Array[int] = []
		for p in props:
			var inside := sl.is_inside_tree() and p.is_inside_tree() and Vector2(p.global_position.x - sl.global_position.x, p.global_position.z - sl.global_position.z).length() <= sl.slot_radius
			if not inside:
				ext_weights.append(p.volume_units())
		for it in legacy_items:
			var inside := sl.is_inside_tree() and it.is_inside_tree() and Vector2(it.item().global_position.x - sl.global_position.x, it.item().global_position.z - sl.global_position.z).length() <= sl.slot_radius
			if not inside:
				ext_weights.append(it.volume_units())
		if not _can_subset_sum(ext_weights, sl.effective_required):
			out.append("P-03: VolumeSlot3D '%s' requires %d units, but external volume props %s cannot form subset-sum %d." % [
				sl.fact_id(), sl.effective_required, str(ext_weights), sl.effective_required
			])
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for sl in slots:
		parts.append("%s:%d/%d(%s)" % [sl.fact_id(), sl.current_units, sl.effective_required, sl.slot_state])
	return ", ".join(parts) if not parts.is_empty() else "no slots"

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
