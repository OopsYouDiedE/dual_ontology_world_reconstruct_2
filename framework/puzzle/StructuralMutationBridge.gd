class_name StructuralMutationBridge
extends RefCounted
## Executes deterministic, reversible architectural mutations on scene nodes
## with full `capture(nodes)` snapshot and `restore()` rollback support.
##
## Supported mutation operations (`op` or `type` key):
##   - "shift_position"        : offsets Node3D.position by Vector3 (or sets absolute if `absolute: true`)
##   - "set_visible"           : sets Node3D / CanvasItem visibility
##   - "set_collision_enabled" : toggles CollisionShape3D / CollisionPolygon3D (self or descendants)
##   - "set_property"          : sets an arbitrary existing property on the target node
##   - "call_method"           : invokes a method with args (supports optional `restore_method` / `restore_args`)

var _targets: Dictionary = {}             # target_key (String) -> Node
var _snapshots: Dictionary = {}           # instance_id (int) -> snapshot Dictionary
var _snapshot_order: Array[int] = []
var _applied_history: Array[Dictionary] = []


## Captures initial state of target nodes so `restore()` can roll back cleanly.
## Accepts:
##   - Dictionary { target_id: Node }
##   - Array[Node] (indexed by node.name)
##   - Single Node (captures the node itself)
func capture(nodes: Variant) -> int:
	var count: int = 0
	if nodes is Dictionary:
		for key in (nodes as Dictionary).keys():
			var node: Variant = (nodes as Dictionary)[key]
			if node is Node and is_instance_valid(node):
				_register_and_snapshot(str(key), node as Node)
				count += 1
	elif nodes is Array:
		for item in nodes as Array:
			if item is Node and is_instance_valid(item):
				var n := item as Node
				_register_and_snapshot(str(n.name), n)
				count += 1
	elif nodes is Node and is_instance_valid(nodes):
		var n := nodes as Node
		_register_and_snapshot(str(n.name), n)
		count += 1
	return count


func register_target(target_id: String, node: Node) -> bool:
	if target_id.is_empty() or node == null or not is_instance_valid(node):
		return false
	_register_and_snapshot(target_id, node)
	return true


func has_snapshot(node: Node) -> bool:
	return node != null and _snapshots.has(node.get_instance_id())


func get_applied_count() -> int:
	return _applied_history.size()


## Applies a list of mutation dictionaries deterministically in order.
## Optional `targets` dictionary supplements or overrides previously captured target keys.
func apply_mutations(mutations: Array, targets: Dictionary = {}) -> Dictionary:
	var total: int = mutations.size()
	var applied: int = 0
	var errors := PackedStringArray()

	for key in targets.keys():
		var tnode: Variant = targets[key]
		if tnode is Node and is_instance_valid(tnode):
			_register_and_snapshot(str(key), tnode as Node)

	for i in range(total):
		var raw: Variant = mutations[i]
		if not (raw is Dictionary):
			errors.append("mutation[%d]:invalid_entry" % i)
			continue
		var res: Dictionary = apply_mutation(raw as Dictionary, targets)
		if bool(res.get("ok", false)):
			applied += 1
		else:
			errors.append("mutation[%d]:%s" % [i, str(res.get("error", "failed"))])

	return {
		"ok": applied == total and errors.is_empty(),
		"applied": applied,
		"total": total,
		"errors": errors,
	}


func apply_mutation(mutation: Dictionary, targets: Dictionary = {}) -> Dictionary:
	var op: String = str(mutation.get("op", mutation.get("type", ""))).strip_edges()
	var target: Node = _resolve_target(mutation.get("target", mutation.get("target_id", "")), targets)
	if target == null or not is_instance_valid(target):
		return {"ok": false, "error": "target_not_found(%s)" % str(mutation.get("target", mutation.get("target_id", "")))}

	_ensure_snapshot(target)
	var snap: Dictionary = _snapshots[target.get_instance_id()]

	match op:
		"shift_position", "shift_wall_offset":
			if not (target is Node3D):
				return {"ok": false, "error": "shift_position_requires_node3d"}
			var n3 := target as Node3D
			var raw_vec: Variant = mutation.get("offset", mutation.get("delta", mutation.get("position", Vector3.ZERO)))
			var vec: Vector3 = _parse_vector3(raw_vec)
			if bool(mutation.get("absolute", false)):
				n3.position = vec
			else:
				n3.position += vec
			_applied_history.append({"op": op, "node_id": target.get_instance_id()})
			return {"ok": true}

		"set_visible":
			if not ("visible" in target):
				return {"ok": false, "error": "target_has_no_visible_property"}
			var vis: bool = bool(mutation.get("visible", mutation.get("value", true)))
			target.set("visible", vis)
			_applied_history.append({"op": op, "node_id": target.get_instance_id()})
			return {"ok": true}

		"set_collision_enabled":
			var enabled: bool = bool(mutation.get("enabled", mutation.get("value", true)))
			var shapes: Array[Node] = _collect_collision_nodes(target)
			if shapes.is_empty():
				return {"ok": false, "error": "no_collision_shapes_found"}
			for s in shapes:
				s.set("disabled", not enabled)
			_applied_history.append({"op": op, "node_id": target.get_instance_id()})
			return {"ok": true}

		"toggle_corridor_gate":
			var open_gate: bool = bool(mutation.get("open", mutation.get("value", true)))
			if "visible" in target:
				target.set("visible", not open_gate)
			var shapes: Array[Node] = _collect_collision_nodes(target)
			for s in shapes:
				s.set("disabled", open_gate)
			_applied_history.append({"op": op, "node_id": target.get_instance_id()})
			return {"ok": true}

		"set_property":
			var prop_name: String = str(mutation.get("property", "")).strip_edges()
			if prop_name.is_empty() or not (prop_name in target):
				return {"ok": false, "error": "property_not_found(%s)" % prop_name}
			var props_snap: Dictionary = snap["properties"]
			if not props_snap.has(prop_name):
				props_snap[prop_name] = target.get(prop_name)
			target.set(prop_name, mutation.get("value", null))
			_applied_history.append({"op": op, "node_id": target.get_instance_id(), "property": prop_name})
			return {"ok": true}

		"call_method", "move_mover":
			var method_name: String = str(mutation.get("method", "")).strip_edges()
			if op == "move_mover" and method_name.is_empty():
				method_name = "open" if bool(mutation.get("open", true)) else "close"
			if method_name.is_empty() or not target.has_method(method_name):
				return {"ok": false, "error": "method_not_found(%s)" % method_name}
			var args: Array = mutation.get("args", []) if mutation.get("args", []) is Array else []
			target.callv(method_name, args)

			var restore_method: String = str(mutation.get("restore_method", "")).strip_edges()
			var restore_args: Array = mutation.get("restore_args", []) if mutation.get("restore_args", []) is Array else []
			if restore_method.is_empty() and op == "move_mover":
				restore_method = "close" if method_name == "open" else "open"
			var entry := {
				"op": op,
				"node_id": target.get_instance_id(),
				"restore_method": restore_method,
				"restore_args": restore_args.duplicate(true),
			}
			_applied_history.append(entry)
			return {"ok": true}

		_:
			return {"ok": false, "error": "unsupported_mutation_op(%s)" % op}


## Rolls back all captured nodes to their original state prior to mutations.
func restore() -> Dictionary:
	var restored: int = 0

	# First run any explicit restore_method hooks in reverse application order.
	for i in range(_applied_history.size() - 1, -1, -1):
		var h: Dictionary = _applied_history[i]
		var rmethod: String = str(h.get("restore_method", ""))
		if not rmethod.is_empty():
			var nid: int = int(h.get("node_id", 0))
			if _snapshots.has(nid):
				var node: Node = (_snapshots[nid] as Dictionary).get("node", null)
				if node != null and is_instance_valid(node) and node.has_method(rmethod):
					var rargs: Array = h.get("restore_args", [])
					node.callv(rmethod, rargs)

	# Then restore exact captured transforms, visibility, collision states, and properties.
	for nid in _snapshot_order:
		if not _snapshots.has(nid):
			continue
		var snap: Dictionary = _snapshots[nid]
		var node: Node = snap.get("node", null)
		if node == null or not is_instance_valid(node):
			continue

		if snap.get("is_node3d", false) and node is Node3D:
			var n3 := node as Node3D
			n3.position = snap["position"] as Vector3
			n3.rotation = snap["rotation"] as Vector3
			n3.scale = snap["scale"] as Vector3

		if snap.get("has_visible", false) and "visible" in node:
			node.set("visible", bool(snap["visible"]))

		var col_states: Array = snap.get("collisions", [])
		for c_entry in col_states:
			var cnode: Node = (c_entry as Dictionary).get("node", null)
			if cnode != null and is_instance_valid(cnode):
				cnode.set("disabled", bool((c_entry as Dictionary).get("disabled", false)))

		var props_snap: Dictionary = snap.get("properties", {})
		for prop_name in props_snap.keys():
			if prop_name in node:
				node.set(prop_name, props_snap[prop_name])

		restored += 1

	_applied_history.clear()
	return {
		"ok": true,
		"restored": restored,
	}


func clear_snapshots() -> void:
	_targets.clear()
	_snapshots.clear()
	_snapshot_order.clear()
	_applied_history.clear()


func _register_and_snapshot(target_id: String, node: Node) -> void:
	_targets[target_id] = node
	_ensure_snapshot(node)


func _ensure_snapshot(node: Node) -> void:
	var nid: int = node.get_instance_id()
	if _snapshots.has(nid):
		return
	var snap: Dictionary = {
		"node": node,
		"is_node3d": node is Node3D,
		"position": (node as Node3D).position if node is Node3D else Vector3.ZERO,
		"rotation": (node as Node3D).rotation if node is Node3D else Vector3.ZERO,
		"scale": (node as Node3D).scale if node is Node3D else Vector3.ONE,
		"has_visible": "visible" in node,
		"visible": bool(node.get("visible")) if ("visible" in node) else true,
		"collisions": [],
		"properties": {},
	}
	var col_list: Array = snap["collisions"]
	for cnode in _collect_collision_nodes(node):
		col_list.append({
			"node": cnode,
			"disabled": bool(cnode.get("disabled")),
		})
	_snapshots[nid] = snap
	_snapshot_order.append(nid)


func _resolve_target(target_ref: Variant, extra_targets: Dictionary) -> Node:
	if target_ref is Node and is_instance_valid(target_ref):
		return target_ref as Node
	var key := str(target_ref).strip_edges()
	if key.is_empty():
		return null
	if extra_targets.has(key) and extra_targets[key] is Node:
		return extra_targets[key] as Node
	if _targets.has(key) and _targets[key] is Node:
		return _targets[key] as Node
	return null


static func _collect_collision_nodes(root_node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if root_node is CollisionShape3D or root_node is CollisionPolygon3D:
		out.append(root_node)
	for child in root_node.get_children():
		out.append_array(_collect_collision_nodes(child))
	return out


static func _parse_vector3(raw: Variant) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array and (raw as Array).size() >= 3:
		var arr := raw as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	if raw is Dictionary:
		var d := raw as Dictionary
		return Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	return Vector3.ZERO
