extends WorldRuleSystem
class_name HilbertShiftRule
## Resident rule M-01 (L4 · Matter & Set Theory — Hilbert Dormitory Doorplate Shift).
## Wakes wherever any `hilbert_corridor` or `doorplate_slot` stands.
## Runs in PHASE_WORLD (50) before B-01 BalanceRule (PHASE_META = 80), publishing `debt_m01`
## so shifting doorplates (`n -> n+1`) immediately tallies causal debt on the brass scale and
## reverting (`n+1 -> n`) clears it—while enforcing an anti-entombment lock inside Room 1.

signal corridor_shifted(corridor_id: String, shift_offset: int)
signal revert_blocked_entombment(corridor_id: String)

const RULE_ID := "M-01"
const TITLE_ZH := "希尔伯特门牌 · 挤房平账"
const TITLE_EN := "Hilbert shift · extrude room 1"
const TAGS := ["hilbert_corridor", "doorplate_slot"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var corridors: Array[HilbertCorridor3D] = []
var slots: Array[DoorplateSlot3D] = []
var shift_offsets: Dictionary = {} # corridor_id -> int
var revert_blocked_count := 0

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	corridors.clear()
	slots.clear()
	shift_offsets.clear()
	revert_blocked_count = 0

	for n in nodes:
		if n is HilbertCorridor3D:
			var c := n as HilbertCorridor3D
			corridors.append(c)
			shift_offsets[c.fact_id()] = 0
		elif n is DoorplateSlot3D:
			slots.append(n as DoorplateSlot3D)

func reset_all() -> void:
	revert_blocked_count = 0
	for c in corridors:
		var cid := c.fact_id()
		shift_offsets[cid] = 0
		c.set_visual_shift(0)
	for s in slots:
		s.reset_state()

func _find_corridor(cid: String) -> HilbertCorridor3D:
	for c in corridors:
		if c.fact_id() == cid:
			return c
	return null

func _player_pos() -> Vector3:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p.global_position
	return Vector3.ZERO

func _sync_slots(cid: String, offset: int) -> void:
	for s in slots:
		if s.corridor_key() == cid:
			s.set_shift(offset)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("hilbert_shift:"):
		var parts := action_id.substr(14).split(":")
		if parts.size() >= 2:
			return _act_shift(parts[0], parts[1])
	return false

func _act_shift(cid: String, dir: String) -> bool:
	var c := _find_corridor(cid)
	if c == null or not c.is_inside_tree():
		return false
	var cur := int(shift_offsets.get(cid, 0))
	if dir == "forward":
		if cur >= c.max_shift:
			_play(Sound.thud(), c.global_position, -7.0)
			return true
		cur += 1
		shift_offsets[cid] = cur
		c.set_visual_shift(cur)
		_sync_slots(cid, cur)
		_play(Sound.latch(), c.global_position, -5.0)
		corridor_shifted.emit(cid, cur)
		return true
	if dir == "revert":
		if cur <= 0:
			return true
		# Anti-entombment lock: refuse reverting while player stands inside extruded Room 1
		if c.is_player_in_secret_room(_player_pos()):
			revert_blocked_count += 1
			_play(Sound.thud(), c.global_position, -5.0)
			revert_blocked_entombment.emit(cid)
			return true
		cur -= 1
		shift_offsets[cid] = cur
		c.set_visual_shift(cur)
		_sync_slots(cid, cur)
		_play(Sound.lamp_click(), c.global_position, -5.0)
		corridor_shifted.emit(cid, cur)
		return true
	return false

func step(_delta: float) -> void:
	if suspended:
		return

func facts() -> Dictionary:
	var out := {}
	var any_shifted := false
	var total_debt := 0
	for c in corridors:
		var cid := c.fact_id()
		var off := int(shift_offsets.get(cid, 0))
		if off > 0:
			any_shifted = true
		total_debt += off * c.debt_per_shift
		out["hilbert_shift_" + cid] = off
		out["hilbert_room1_open_" + cid] = (off > 0)
		out["hilbert_stretch_" + cid] = float(off) / float(maxi(1, c.max_shift))
	out["doorplates_shifted"] = any_shifted
	out["debt_m01"] = total_debt
	return out

func capture() -> Dictionary:
	return {
		"shift_offsets": shift_offsets.duplicate(),
		"revert_blocked_count": revert_blocked_count,
	}

func restore(snap: Dictionary) -> void:
	shift_offsets = (snap.get("shift_offsets", {}) as Dictionary).duplicate()
	revert_blocked_count = int(snap.get("revert_blocked_count", 0))
	for c in corridors:
		var cid := c.fact_id()
		var off := int(shift_offsets.get(cid, 0))
		c.set_visual_shift(off)
		_sync_slots(cid, off)

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_corridors := {}
	for c in corridors:
		out.append_array(c.rule_warnings())
		var cid := c.fact_id()
		if seen_corridors.has(cid):
			out.append("M-01: duplicate HilbertCorridor3D corridor_id '%s'." % cid)
		seen_corridors[cid] = true

		var slot_count := 0
		for s in slots:
			if s.corridor_key() == cid:
				slot_count += 1
		if slot_count < 2:
			out.append("M-01: HilbertCorridor3D '%s' has fewer than 2 DoorplateSlot3D nodes (found %d)." % [c.name, slot_count])

	for s in slots:
		out.append_array(s.rule_warnings())
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for c in corridors:
		var cid := c.fact_id()
		parts.append("%s:+%d" % [cid, int(shift_offsets.get(cid, 0))])
	return ", ".join(parts) if not parts.is_empty() else "no corridor"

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
