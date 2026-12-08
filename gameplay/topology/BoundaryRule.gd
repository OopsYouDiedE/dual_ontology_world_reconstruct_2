extends WorldRuleSystem
class_name BoundaryRule
## Resident rule S-07 (L2 · Spatial topology — Bulk-Boundary Correspondence).
## Wakes wherever any `boundary_node` or `boundary_bulk` stands.
## Supports ALL_ZERO (break every boundary circuit) and FLUX_SUM (balance total boundary flux
## to `target_flux`). Evaluates only in-tree BoundaryNode3D nodes so S-02 quantum sectors can
## dynamically add/remove boundary states cleanly.

signal boundary_toggled(room_id: String, node_id: String, flux: int)
signal room_solved_changed(room_id: String, solved: bool)
signal bulk_knocked(room_id: String, solved: bool)

const RULE_ID := "S-07"
const TITLE_ZH := "体边对应 · 边界解封"
const TITLE_EN := "Bulk-boundary · rewrite edge"
const TAGS := ["boundary_node", "boundary_bulk"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

var nodes_by_room: Dictionary = {} # room_id -> Array[BoundaryNode3D]
var bulks: Array[BulkLock3D] = []
var all_nodes: Array[BoundaryNode3D] = []
var solved_map: Dictionary = {}    # room_id -> bool
var sounds := true

var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_WORLD

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	nodes_by_room.clear()
	bulks.clear()
	all_nodes.clear()
	solved_map.clear()

	for n in nodes:
		if n is BoundaryNode3D:
			all_nodes.append(n)
			var rk: String = (n as BoundaryNode3D).room_key()
			if not nodes_by_room.has(rk):
				nodes_by_room[rk] = [] as Array[BoundaryNode3D]
			(nodes_by_room[rk] as Array).append(n)
		elif n is BulkLock3D:
			bulks.append(n)
			var rk: String = (n as BulkLock3D).room_key()
			if not nodes_by_room.has(rk):
				nodes_by_room[rk] = [] as Array[BoundaryNode3D]

	for rk in nodes_by_room.keys():
		solved_map[rk] = false

func reset_all() -> void:
	for bn in all_nodes:
		bn.reset_state()
	for rk in solved_map.keys():
		solved_map[rk] = false

func _bulk_for(rk: String) -> BulkLock3D:
	for b in bulks:
		if b.room_key() == rk:
			return b
	return null

func _room_eval(rk: String) -> Dictionary:
	var list: Array = nodes_by_room.get(rk, [])
	var flux_sum := 0
	var active_count := 0
	for bn in list:
		if bn is BoundaryNode3D and bn.is_inside_tree():
			var f := (bn as BoundaryNode3D).current_flux()
			flux_sum += f
			if f != 0:
				active_count += 1
	var b := _bulk_for(rk)
	var solved := false
	if b != null and b.solve_mode == BulkLock3D.SolveMode.FLUX_SUM:
		solved = (flux_sum == b.target_flux)
	else:
		solved = (active_count == 0)
	return {"flux": flux_sum, "active": active_count, "solved": solved}

func step(_delta: float) -> void:
	if suspended:
		return
	for rk in nodes_by_room.keys():
		var ev := _room_eval(rk)
		var was := bool(solved_map.get(rk, false))
		var now := bool(ev.solved)
		if now != was:
			solved_map[rk] = now
			var b := _bulk_for(rk)
			var at := b.global_position if b != null and b.is_inside_tree() else Vector3.ZERO
			_play(Sound.latch() if now else Sound.thud(), at, -6.0)
			room_solved_changed.emit(rk, now)

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("bnd_toggle:"):
		var parts := action_id.substr(11).split(":")
		if parts.size() >= 2:
			return _act_toggle(parts[0], parts[1])
	if action_id.begins_with("bnd_knock:"):
		return _act_knock(action_id.substr(10))
	return false

func _act_toggle(rk: String, nk: String) -> bool:
	var list: Array = nodes_by_room.get(rk, [])
	for bn in list:
		if bn is BoundaryNode3D and (bn as BoundaryNode3D).node_key() == nk and bn.is_inside_tree():
			var f := (bn as BoundaryNode3D).cycle_state()
			_play(Sound.lamp_click(), bn.global_position, -7.0)
			boundary_toggled.emit(rk, nk, f)
			return true
	return false

func _act_knock(rk: String) -> bool:
	var ev := _room_eval(rk)
	var b := _bulk_for(rk)
	var at := b.global_position if b != null and b.is_inside_tree() else Vector3.ZERO
	if not bool(ev.solved):
		_play(Sound.thud(), at, -6.0)
		if host != null:
			for r in host.readers:
				if r is BoundaryBusbar3D and (r as BoundaryBusbar3D).room_id == rk:
					(r as BoundaryBusbar3D).pulse_guide()
	bulk_knocked.emit(rk, bool(ev.solved))
	return true

func facts() -> Dictionary:
	var out := {}
	var any_locked := false
	for bn in all_nodes:
		out[bn.fact_key()] = bn.current_flux() if bn.is_inside_tree() else 0
	for rk in nodes_by_room.keys():
		var ev := _room_eval(rk)
		out["boundary_flux_" + rk] = int(ev.flux)
		out["boundary_active_" + rk] = int(ev.active)
		out["boundary_solved_" + rk] = bool(ev.solved)
		if not bool(ev.solved):
			any_locked = true
	out["bulk_locked"] = any_locked
	return out

func capture() -> Dictionary:
	var ns := {}
	for bn in all_nodes:
		ns[bn.fact_key()] = bn.state_index
	return {"nodes": ns}

func restore(snap: Dictionary) -> void:
	var ns: Dictionary = snap.get("nodes", {})
	for bn in all_nodes:
		if ns.has(bn.fact_key()):
			bn.state_index = int(ns[bn.fact_key()])

func _can_reach_flux(list: Array, target: int) -> bool:
	var reachable := {0: true}
	for bn in list:
		if not (bn is BoundaryNode3D) or not bn.is_inside_tree():
			continue
		var nxt := {}
		for s in reachable.keys():
			for st in (bn as BoundaryNode3D).states:
				nxt[int(s) + int(st)] = true
		reachable = nxt
	return reachable.has(target)

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	for bn in all_nodes:
		out.append_array(bn.rule_warnings())
	for b in bulks:
		out.append_array(b.rule_warnings())
		var rk := b.room_key()
		var list: Array = nodes_by_room.get(rk, [])
		if list.is_empty():
			out.append("S-07: BulkLock3D '%s' has no BoundaryNode3D in room '%s'." % [b.name, rk])
		elif b.solve_mode == BulkLock3D.SolveMode.FLUX_SUM:
			if not _can_reach_flux(list, b.target_flux):
				out.append("S-07: BulkLock3D '%s' FLUX_SUM target %d is mathematically unreachable from room '%s' boundary states." % [b.name, b.target_flux, rk])
	return out

func describe() -> String:
	var parts := PackedStringArray()
	for rk in nodes_by_room.keys():
		var ev := _room_eval(rk)
		parts.append("%s:%s(flux=%d act=%d)" % [rk, "OPEN" if ev.solved else "LOCKED", int(ev.flux), int(ev.active)])
	return ", ".join(parts) if not parts.is_empty() else "no boundary"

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
