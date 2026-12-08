extends WorldRuleSystem
class_name ContaminationRule
## Resident rule U-02 (Meta-Subconscious · Out-of-place contamination & rejection).
## Wakes wherever any `functional_zone`, `tagged_prop`, or `containment_wrap` stands.
## Runs at PHASE_META (80), after S-02 (10) and S-06 / C-01 (50), so it dynamically reacts
## to active `is_inside_tree()` FunctionalZone3D volumes swapped in/out by FactSwitch3D or
## ObservedSector3D with zero cross-rule glue code.

signal zone_tainted_changed(zone_id: String, tainted: bool)
signal prop_picked(prop_id: String)
signal prop_dropped(prop_id: String)
signal prop_wrap_toggled(prop_id: String, wrapped: bool)
signal wrap_acquired(wrap_id: String)

const RULE_ID := "U-02"
const TITLE_ZH := "错位污秽 · 功能排异"
const TITLE_EN := "Contamination · out of place"
const TAGS := ["functional_zone", "tagged_prop", "containment_wrap"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const CHORE_FATIGUE_LIMIT := 2

var zones: Array[FunctionalZone3D] = []
var props: Array[TaggedProp3D] = []
var wraps: Array[ContainmentWrap3D] = []

var grace_meters: Dictionary = {}   # zone_id -> float (0.0 .. 1.0)
var exposed_flags: Dictionary = {}  # zone_id -> bool
var tainted_flags: Dictionary = {}  # zone_id -> bool
var carried_prop: TaggedProp3D = null
var has_portable_wrap := false
var sounds := true

var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_META

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	zones.clear()
	props.clear()
	wraps.clear()
	grace_meters.clear()
	exposed_flags.clear()
	tainted_flags.clear()
	carried_prop = null
	has_portable_wrap = false

	for n in nodes:
		if n is FunctionalZone3D:
			zones.append(n)
		elif n is TaggedProp3D:
			props.append(n)
		elif n is ContainmentWrap3D:
			wraps.append(n)

	for z in zones:
		var zid := z.fact_id()
		grace_meters[zid] = 1.0 if z.start_tainted else 0.0
		exposed_flags[zid] = z.start_tainted
		tainted_flags[zid] = z.start_tainted

func reset_all() -> void:
	carried_prop = null
	has_portable_wrap = false
	for p in props:
		p.reset_home()
	for w in wraps:
		w.set_acquired(false)
	for z in zones:
		var zid := z.fact_id()
		grace_meters[zid] = 1.0 if z.start_tainted else 0.0
		exposed_flags[zid] = z.start_tainted
		tainted_flags[zid] = z.start_tainted

func carrying_capability(cap: String) -> bool:
	return carried_prop != null and not carried_prop.wrapped and carried_prop.tool_capability == cap

func _prop_world_pos(p: TaggedProp3D) -> Vector3:
	if p.carried:
		var pl := host.player()
		return (pl.global_position + Vector3(0.0, 1.0, 0.0)) if pl != null else p.global_position
	return p.global_position

func step(delta: float) -> void:
	if suspended:
		return
	for z in zones:
		var zid := z.fact_id()
		if not z.is_inside_tree():
			# Inactive leaf/variant zones do not accumulate contamination.
			exposed_flags[zid] = false
			continue
		var exposed := false
		for p in props:
			if p.wrapped:
				continue
			if not p.carried and not p.is_inside_tree():
				continue
			var pos := _prop_world_pos(p)
			if z.contains_point(pos) and z.is_tag_forbidden(p.resolved_tag()):
				exposed = true
				break
		exposed_flags[zid] = exposed
		var meter := float(grace_meters.get(zid, 0.0))
		var was_tainted := bool(tainted_flags.get(zid, false))
		if exposed:
			meter = minf(1.0, meter + delta / maxf(0.1, z.grace_duration))
			if meter >= 1.0:
				tainted_flags[zid] = true
		else:
			if meter > 0.0:
				meter = maxf(0.0, meter - (delta * z.recovery_rate) / maxf(0.1, z.grace_duration))
			if was_tainted:
				# Removing or wrapping the foreign item clears room lock immediately.
				tainted_flags[zid] = false
				meter = 0.0
		grace_meters[zid] = meter
		var now_tainted := bool(tainted_flags.get(zid, false))
		if now_tainted != was_tainted:
			_play(Sound.latch(), z.global_position + z.bounds_offset, -6.0)
			zone_tainted_changed.emit(zid, now_tainted)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("cont_pick:"):
		return _act_pick_prop(action_id.substr(10))
	if action_id == "cont_drop":
		return _act_drop_prop()
	if action_id.begins_with("cont_acquire_wrap:"):
		return _act_acquire_wrap(action_id.substr(18))
	if action_id == "cont_wrap":
		return _act_toggle_wrap()
	return false

func _act_pick_prop(prop_id: String) -> bool:
	for p in props:
		if p.resolved_id() != prop_id:
			continue
		if carried_prop == p:
			return true
		if carried_prop != null:
			_act_drop_prop()
		carried_prop = p
		p.set_carried(true)
		_play(Sound.lamp_click(), _prop_world_pos(p), -8.0)
		prop_picked.emit(prop_id)
		return true
	return false

func _act_drop_prop() -> bool:
	if carried_prop == null:
		return false
	var p := carried_prop
	carried_prop = null
	var pl := host.player()
	var drop_pos := (pl.global_position + Vector3(0.0, 0.15, 0.0)) if pl != null else p.global_position
	p.set_carried(false, drop_pos)
	_play(Sound.thud(), drop_pos, -10.0)
	prop_dropped.emit(p.resolved_id())
	return true

func _act_acquire_wrap(wrap_id: String) -> bool:
	for w in wraps:
		if w.resolved_id() != wrap_id:
			continue
		w.set_acquired(true)
		has_portable_wrap = true
		_play(Sound.paper_tear(), w.global_position, -8.0)
		wrap_acquired.emit(wrap_id)
		return true
	return false

func _can_wrap_now() -> bool:
	if has_portable_wrap:
		return true
	for w in wraps:
		if w.wrap_mode == ContainmentWrap3D.WrapMode.DESK_PACKING_STATION and w.is_inside_tree():
			return true
	return false

func _act_toggle_wrap() -> bool:
	if carried_prop == null or not carried_prop.wrappable:
		return false
	if not carried_prop.wrapped and not _can_wrap_now():
		return false
	carried_prop.set_wrapped(not carried_prop.wrapped)
	_play(Sound.paper_tear(), _prop_world_pos(carried_prop), -8.0)
	prop_wrap_toggled.emit(carried_prop.resolved_id(), carried_prop.wrapped)
	return true

func facts() -> Dictionary:
	var out := {}
	var any_out := false
	for z in zones:
		var zid := z.fact_id()
		var exp_flag := bool(exposed_flags.get(zid, false))
		var tnt_flag := bool(tainted_flags.get(zid, false))
		out["zone_exposed_" + zid] = exp_flag
		out["zone_grace_" + zid] = float(grace_meters.get(zid, 0.0))
		out["zone_tainted_" + zid] = tnt_flag
		if z.is_inside_tree() and (exp_flag or tnt_flag):
			any_out = true
	for tn in FunctionalZone3D.TAG_NAMES:
		var is_carrying_tag: bool = carried_prop != null and carried_prop.resolved_tag() == str(tn)
		out["carrying_exposed_" + tn] = is_carrying_tag and not carried_prop.wrapped
		out["carrying_wrapped_" + tn] = is_carrying_tag and carried_prop.wrapped
	out["item_out_of_place"] = any_out
	return out

func capture() -> Dictionary:
	var prop_snaps := {}
	for p in props:
		prop_snaps[p.resolved_id()] = {
			"carried": p.carried,
			"wrapped": p.wrapped,
			"pos": p.global_position if p.is_inside_tree() else p.position,
		}
	return {
		"grace_meters": grace_meters.duplicate(true),
		"exposed_flags": exposed_flags.duplicate(true),
		"tainted_flags": tainted_flags.duplicate(true),
		"has_portable_wrap": has_portable_wrap,
		"props": prop_snaps,
	}

func restore(snap: Dictionary) -> void:
	if snap.has("grace_meters"):
		grace_meters = (snap.grace_meters as Dictionary).duplicate(true)
	if snap.has("exposed_flags"):
		exposed_flags = (snap.exposed_flags as Dictionary).duplicate(true)
	if snap.has("tainted_flags"):
		tainted_flags = (snap.tainted_flags as Dictionary).duplicate(true)
	has_portable_wrap = bool(snap.get("has_portable_wrap", false))
	carried_prop = null
	var ps: Dictionary = snap.get("props", {})
	for p in props:
		var pid := p.resolved_id()
		if ps.has(pid):
			var d: Dictionary = ps[pid]
			p.set_wrapped(bool(d.get("wrapped", false)))
			var c := bool(d.get("carried", false))
			p.set_carried(c, d.get("pos", Vector3.ZERO))
			if c:
				carried_prop = p

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_zones := {}
	for z in zones:
		out.append_array(z.rule_warnings())
		var zid := z.fact_id()
		if seen_zones.has(zid):
			out.append("U-02: duplicate FunctionalZone3D zone_id '%s'." % zid)
		seen_zones[zid] = true
		var has_indicator := false
		for r in host.readers:
			if r is RejectionIndicator3D and (r as RejectionIndicator3D).resolved_zone_id() == zid:
				has_indicator = true
				break
		if not has_indicator:
			out.append("U-02: FunctionalZone3D '%s' has no RejectionIndicator3D reading it (player must see rejection countdown)." % zid)

	var seen_props := {}
	var preplaced_out_of_place := 0
	var needs_wrap := false
	for p in props:
		out.append_array(p.rule_warnings())
		var pid := p.resolved_id()
		if seen_props.has(pid):
			out.append("U-02: duplicate TaggedProp3D prop_id '%s'." % pid)
		seen_props[pid] = true
		if p.tool_capability != "":
			needs_wrap = true
		if not p.starts_wrapped and p.is_inside_tree():
			for z in zones:
				if z.is_inside_tree() and z.contains_point(p.global_position) and z.is_tag_forbidden(p.resolved_tag()):
					preplaced_out_of_place += 1
					break
	if preplaced_out_of_place > CHORE_FATIGUE_LIMIT:
		out.append("U-02: chore fatigue warning (保洁疲劳) — %d pre-placed out-of-place props exceed limit of %d." % [preplaced_out_of_place, CHORE_FATIGUE_LIMIT])
	if needs_wrap and wraps.is_empty():
		out.append("U-02: scene has cross-zone tool props (tool_capability) but no ContainmentWrap3D.")
	for w in wraps:
		out.append_array(w.rule_warnings())
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for z in zones:
		var zid := z.fact_id()
		if not z.is_inside_tree():
			continue
		var g := float(grace_meters.get(zid, 0.0))
		var t := bool(tainted_flags.get(zid, false))
		parts.append("%s:%s(%.0f%%)" % [zid, "TAINT" if t else "ok", g * 100.0])
	var carry := carried_prop.resolved_id() + (" [wrapped]" if carried_prop.wrapped else " [exposed]") if carried_prop != null else "-"
	return "%s · carry %s" % [", ".join(parts) if not parts.is_empty() else "none", carry]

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
