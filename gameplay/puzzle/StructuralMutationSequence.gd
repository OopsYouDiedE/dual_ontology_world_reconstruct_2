class_name StructuralMutationSequence
extends Node
## Executes and rolls back multi-step architectural mutations triggered by
## newspaper historical re-enactments (corridor bulkhead shift, passage gate unlock,
## lighting shift, LevelMover3D actuation, and optional duck-typed bridge delegation).

signal mutation_started(sequence_id: String)
signal mutation_step_applied(step_id: String, immediate: bool)
signal mutation_completed(sequence_id: String, immediate: bool)
signal mutation_rolled_back(sequence_id: String)

const LevelMoverScript := preload("res://world/structure/LevelMover3D.gd")

@export var sequence_id: String = "parity_bulkhead_shift"
@export var default_bulkhead_offset: Vector3 = Vector3(0.0, 3.2, 0.0)
@export var transition_duration: float = 0.85

var is_applied: bool = false
var applied_step_ids: PackedStringArray = PackedStringArray()

var _bulkheads: Array[Dictionary] = []        # [{step_id, node, offset}]
var _passage_blockers: Array[Dictionary] = [] # [{step_id, node}]
var _passage_markers: Array[Dictionary] = []  # [{step_id, node}]
var _lights: Array[Dictionary] = []           # [{step_id, light, energy, color}]
var _board_ops: Array[Dictionary] = []        # [{step_id, board, method, args, rollback_method, rollback_args}]

var _external_bridge: Object = null
var _external_mutations: Array[Dictionary] = []

var _captured: bool = false
var _snapshots: Dictionary = {}               # instance_id -> Dictionary
var _active_tweens: Array[Tween] = []


func register_bulkhead(node: Node3D, shift_offset: Vector3 = Vector3.ZERO, step_id: String = "") -> void:
	if node == null:
		return
	var resolved_offset := default_bulkhead_offset if shift_offset == Vector3.ZERO else shift_offset
	var sid := step_id if not step_id.is_empty() else "bulkhead_%s" % str(node.name)
	_bulkheads.append({
		"step_id": sid,
		"node": node,
		"offset": resolved_offset,
	})


func register_passage_blocker(node: Node3D, step_id: String = "") -> void:
	if node == null:
		return
	var sid := step_id if not step_id.is_empty() else "blocker_%s" % str(node.name)
	_passage_blockers.append({
		"step_id": sid,
		"node": node,
	})


func register_passage_marker(node: Node3D, step_id: String = "") -> void:
	if node == null:
		return
	var sid := step_id if not step_id.is_empty() else "passage_%s" % str(node.name)
	_passage_markers.append({
		"step_id": sid,
		"node": node,
	})


func register_light(light: Light3D, mutated_energy: float, mutated_color: Color, step_id: String = "") -> void:
	if light == null:
		return
	var sid := step_id if not step_id.is_empty() else "light_%s" % str(light.name)
	_lights.append({
		"step_id": sid,
		"light": light,
		"energy": mutated_energy,
		"color": mutated_color,
	})


func register_board_op(
	board: Object,
	method: StringName,
	args: Array = [],
	rollback_method: StringName = &"",
	rollback_args: Array = [],
	step_id: String = "board_tile_shift"
) -> void:
	if board == null:
		return
	_board_ops.append({
		"step_id": step_id,
		"board": board,
		"method": method,
		"args": args.duplicate(true),
		"rollback_method": rollback_method,
		"rollback_args": rollback_args.duplicate(true),
	})


## Duck-typed integration with SA-04 StructuralMutationBridge (capture / apply / restore).
func bind_mutation_bridge(bridge: Object, mutation_defs: Array[Dictionary] = []) -> void:
	_external_bridge = bridge
	_external_mutations = mutation_defs.duplicate(true)


func clear_registrations() -> void:
	_kill_tweens()
	_bulkheads.clear()
	_passage_blockers.clear()
	_passage_markers.clear()
	_lights.clear()
	_board_ops.clear()
	_snapshots.clear()
	_captured = false
	is_applied = false
	applied_step_ids = PackedStringArray()


func capture_initial_state() -> Dictionary:
	_snapshots.clear()
	for entry in _bulkheads:
		var node := entry.get("node") as Node3D
		if is_instance_valid(node):
			_capture_node_state(node)
	for entry in _passage_blockers:
		var node := entry.get("node") as Node3D
		if is_instance_valid(node):
			_capture_node_state(node)
	for entry in _passage_markers:
		var node := entry.get("node") as Node3D
		if is_instance_valid(node):
			_capture_node_state(node)
	for entry in _lights:
		var light := entry.get("light") as Light3D
		if is_instance_valid(light):
			_capture_node_state(light)
	if is_instance_valid(_external_bridge) and _external_bridge.has_method(&"capture"):
		_external_bridge.call(&"capture")
	_captured = true
	return {
		"ok": true,
		"sequence_id": sequence_id,
		"captured_nodes": _snapshots.size(),
	}


func apply_sequence(immediate: bool = false) -> Dictionary:
	if not _captured:
		capture_initial_state()
	if is_applied:
		return {
			"ok": true,
			"sequence_id": sequence_id,
			"already_applied": true,
			"applied_steps": Array(applied_step_ids),
		}

	_kill_tweens()
	applied_step_ids = PackedStringArray()
	mutation_started.emit(sequence_id)

	var snap_now := immediate or not is_inside_tree()

	for entry in _bulkheads:
		var node := entry.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var sid := str(entry.get("step_id", "bulkhead"))
		var offset: Vector3 = entry.get("offset", default_bulkhead_offset)
		if node is LevelMoverScript:
			var mover := node as LevelMoverScript
			if snap_now:
				mover.is_open = true
				mover._pose(1.0)
			else:
				mover.open()
		else:
			var base_pos: Vector3 = _snapshots.get(node.get_instance_id(), {}).get("position", node.position)
			var target_pos := base_pos + offset
			if snap_now:
				node.position = target_pos
			else:
				var tw := create_tween()
				tw.tween_property(node, "position", target_pos, transition_duration) \
					.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				_active_tweens.append(tw)
		applied_step_ids.append(sid)
		mutation_step_applied.emit(sid, snap_now)

	for entry in _passage_blockers:
		var node := entry.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var sid := str(entry.get("step_id", "blocker"))
		if node is LevelMoverScript:
			var mover := node as LevelMoverScript
			if snap_now:
				mover.is_open = true
				mover._pose(1.0)
			else:
				mover.open()
		else:
			node.visible = false
			_set_subtree_colliders_disabled(node, true)
		applied_step_ids.append(sid)
		mutation_step_applied.emit(sid, snap_now)

	for entry in _passage_markers:
		var node := entry.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var sid := str(entry.get("step_id", "passage"))
		node.visible = true
		node.set_meta(&"passage_unlocked", true)
		applied_step_ids.append(sid)
		mutation_step_applied.emit(sid, snap_now)

	for entry in _lights:
		var light := entry.get("light") as Light3D
		if not is_instance_valid(light):
			continue
		var sid := str(entry.get("step_id", "light"))
		var target_energy := float(entry.get("energy", light.light_energy))
		var target_color: Color = entry.get("color", light.light_color)
		if snap_now:
			light.light_energy = target_energy
			light.light_color = target_color
		else:
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(light, "light_energy", target_energy, transition_duration)
			tw.tween_property(light, "light_color", target_color, transition_duration)
			_active_tweens.append(tw)
		applied_step_ids.append(sid)
		mutation_step_applied.emit(sid, snap_now)

	for entry in _board_ops:
		var board: Object = entry.get("board")
		var method: StringName = entry.get("method", &"")
		if board != null and is_instance_valid(board) and not String(method).is_empty() and board.has_method(method):
			board.callv(method, entry.get("args", []))
			var sid := str(entry.get("step_id", "board_op"))
			applied_step_ids.append(sid)
			mutation_step_applied.emit(sid, snap_now)

	if is_instance_valid(_external_bridge) and not _external_mutations.is_empty():
		if _external_bridge.has_method(&"apply_mutations"):
			_external_bridge.call(&"apply_mutations", _external_mutations)
		elif _external_bridge.has_method(&"execute"):
			_external_bridge.call(&"execute", _external_mutations)
		applied_step_ids.append("external_bridge")
		mutation_step_applied.emit("external_bridge", snap_now)

	is_applied = true
	mutation_completed.emit(sequence_id, snap_now)
	return {
		"ok": true,
		"sequence_id": sequence_id,
		"immediate": snap_now,
		"applied_steps": Array(applied_step_ids),
	}


func rollback_sequence(immediate: bool = true) -> Dictionary:
	_kill_tweens()
	var restored_count := 0

	for entry in _bulkheads:
		var node := entry.get("node") as Node3D
		if is_instance_valid(node) and _restore_node_state(node):
			restored_count += 1
	for entry in _passage_blockers:
		var node := entry.get("node") as Node3D
		if is_instance_valid(node) and _restore_node_state(node):
			restored_count += 1
	for entry in _passage_markers:
		var node := entry.get("node") as Node3D
		if is_instance_valid(node) and _restore_node_state(node):
			restored_count += 1
	for entry in _lights:
		var light := entry.get("light") as Light3D
		if is_instance_valid(light) and _restore_node_state(light):
			restored_count += 1

	for entry in _board_ops:
		var board: Object = entry.get("board")
		var rb_method: StringName = entry.get("rollback_method", &"")
		if board != null and is_instance_valid(board) and not String(rb_method).is_empty() and board.has_method(rb_method):
			board.callv(rb_method, entry.get("rollback_args", []))
			restored_count += 1

	if is_instance_valid(_external_bridge) and _external_bridge.has_method(&"restore"):
		_external_bridge.call(&"restore")
		restored_count += 1

	is_applied = false
	applied_step_ids = PackedStringArray()
	mutation_rolled_back.emit(sequence_id)
	return {
		"ok": true,
		"sequence_id": sequence_id,
		"immediate": immediate,
		"restored_count": restored_count,
	}


func get_snapshot() -> Dictionary:
	return {
		"sequence_id": sequence_id,
		"is_applied": is_applied,
		"captured": _captured,
		"applied_steps": Array(applied_step_ids),
	}


func _capture_node_state(node: Node3D) -> void:
	var iid := node.get_instance_id()
	if _snapshots.has(iid):
		return
	var state := {
		"position": node.position,
		"rotation": node.rotation,
		"scale": node.scale,
		"visible": node.visible,
		"passage_unlocked": node.get_meta(&"passage_unlocked", false),
		"colliders": _collect_collider_states(node),
	}
	if node is LevelMoverScript:
		state["mover_is_open"] = (node as LevelMoverScript).is_open
	if node is Light3D:
		var l := node as Light3D
		state["light_energy"] = l.light_energy
		state["light_color"] = l.light_color
	_snapshots[iid] = state


func _restore_node_state(node: Node3D) -> bool:
	var iid := node.get_instance_id()
	if not _snapshots.has(iid):
		return false
	var state: Dictionary = _snapshots[iid]
	node.position = state.get("position", node.position)
	node.rotation = state.get("rotation", node.rotation)
	node.scale = state.get("scale", node.scale)
	node.visible = bool(state.get("visible", true))
	node.set_meta(&"passage_unlocked", bool(state.get("passage_unlocked", false)))
	if node is LevelMoverScript:
		var mover := node as LevelMoverScript
		var was_open := bool(state.get("mover_is_open", false))
		mover.is_open = was_open
		mover._pose(1.0 if was_open else 0.0)
	if node is Light3D:
		var l := node as Light3D
		l.light_energy = float(state.get("light_energy", l.light_energy))
		l.light_color = state.get("light_color", l.light_color)
	var col_states: Dictionary = state.get("colliders", {})
	for col in _find_colliders(node):
		var cid := col.get_instance_id()
		if col_states.has(cid):
			col.disabled = bool(col_states[cid])
	return true


func _collect_collider_states(root: Node) -> Dictionary:
	var out := {}
	for col in _find_colliders(root):
		out[col.get_instance_id()] = col.disabled
	return out


func _set_subtree_colliders_disabled(root: Node, disabled_flag: bool) -> void:
	for col in _find_colliders(root):
		col.disabled = disabled_flag


func _find_colliders(root: Node) -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CollisionShape3D:
			result.append(cur as CollisionShape3D)
		for child in cur.get_children():
			stack.append(child)
	return result


func _exit_tree() -> void:
	_kill_tweens()


func _kill_tweens() -> void:
	for tw in _active_tweens:
		if is_instance_valid(tw):
			tw.kill()
	_active_tweens.clear()
