class_name CinemachineBrain3D
extends Node
## Drives a single Camera3D from live VirtualCamera3D nodes with recursive nested blending.

const MAX_BLEND_DEPTH: int = 4

enum UpdateMode {
	IDLE = 0,
	PHYSICS = 1,
}

signal camera_activated(incoming: VirtualCamera3D, outgoing: VirtualCamera3D)
signal blend_started(from_vcam: VirtualCamera3D, to_vcam: VirtualCamera3D, duration: float)
signal blend_finished(active_vcam: VirtualCamera3D)

@export var output_camera: Camera3D = null:
	set(value):
		output_camera = value
		_configure_output_camera()
@export var update_mode: UpdateMode = UpdateMode.IDLE
@export var default_blend_style: CameraDamper3D.BlendStyle = CameraDamper3D.BlendStyle.EASE_IN_OUT
@export_range(0.0, 60.0, 0.01) var default_blend_duration: float = 0.5
@export var world_up: Vector3 = Vector3.UP

## Supports either an Array of rule Dictionaries [{from, to, style, duration}]
## or a Dictionary keyed by "FromName->ToName" (with "*" wildcards) or nested {from: {to: rule}}.
var custom_blends: Variant = []

var _active_vcam: VirtualCamera3D = null
var _active_blend: BlendNode = null
var _current_state: CameraState3D = CameraState3D.new()
var _manual_vcams: Array[VirtualCamera3D] = []


## Recursive blend tree node supporting smooth mid-blend interruption up to MAX_BLEND_DEPTH.
class BlendNode extends RefCounted:
	var vcam: VirtualCamera3D = null
	var target_vcam: VirtualCamera3D = null
	var frozen_state: CameraState3D = null
	var last_state: CameraState3D = null
	var child_a: BlendNode = null
	var child_b: BlendNode = null
	var style: int = CameraDamper3D.BlendStyle.EASE_IN_OUT
	var duration: float = 0.0
	var elapsed: float = 0.0

	static func from_vcam(cam: VirtualCamera3D) -> BlendNode:
		var node: BlendNode = BlendNode.new()
		node.vcam = cam
		node.target_vcam = cam
		return node

	static func from_snapshot(state: CameraState3D, ref_vcam: VirtualCamera3D = null) -> BlendNode:
		var node: BlendNode = BlendNode.new()
		node.frozen_state = CameraState3D.new()
		node.frozen_state.copy_from(state)
		node.last_state = node.frozen_state
		node.target_vcam = ref_vcam
		return node

	static func from_blend(
		node_a: BlendNode,
		node_b: BlendNode,
		blend_style: int,
		blend_duration: float
	) -> BlendNode:
		var node: BlendNode = BlendNode.new()
		node.child_a = node_a
		node.child_b = node_b
		node.target_vcam = node_b.target_vcam if node_b != null else null
		node.style = blend_style
		node.duration = maxf(blend_duration, 0.0)
		node.elapsed = 0.0
		return node

	func is_leaf() -> bool:
		return child_a == null and child_b == null

	func get_weight() -> float:
		if is_leaf():
			return 1.0
		if style == CameraDamper3D.BlendStyle.CUT or duration <= 1e-6:
			return 1.0
		var u: float = clampf(elapsed / duration, 0.0, 1.0)
		return CameraDamper3D.evaluate_blend_curve(style, u)

	func is_complete() -> bool:
		if is_leaf():
			return true
		return style == CameraDamper3D.BlendStyle.CUT or duration <= 1e-6 or elapsed >= duration

	func get_depth() -> int:
		if is_leaf():
			return 0
		var da: int = child_a.get_depth() if child_a != null else 0
		var db: int = child_b.get_depth() if child_b != null else 0
		return 1 + maxi(da, db)

	func advance(delta: float) -> void:
		if is_leaf():
			return
		var dt: float = maxf(delta, 0.0)
		if child_a != null:
			child_a.advance(dt)
			if not child_a.is_leaf() and child_a.is_complete() and child_a.child_b != null:
				child_a = child_a.child_b
		if child_b != null:
			child_b.advance(dt)
			if not child_b.is_leaf() and child_b.is_complete() and child_b.child_b != null:
				child_b = child_b.child_b
		elapsed += dt

	func evaluate(up: Vector3, delta: float, updated_vcams: Dictionary) -> CameraState3D:
		if frozen_state != null:
			last_state = frozen_state
			return frozen_state
		if is_leaf():
			if vcam != null and is_instance_valid(vcam):
				if not updated_vcams.has(vcam):
					updated_vcams[vcam] = vcam.update_camera_state(up, delta)
				last_state = updated_vcams[vcam] as CameraState3D
				return last_state
			return last_state if last_state != null else CameraState3D.new()

		var state_a: CameraState3D = child_a.evaluate(up, delta, updated_vcams) if child_a != null else CameraState3D.new()
		var state_b: CameraState3D = child_b.evaluate(up, delta, updated_vcams) if child_b != null else CameraState3D.new()
		last_state = CameraState3D.lerp_state(state_a, state_b, get_weight())
		return last_state

	func collapse_to_depth(max_depth: int, up: Vector3, delta: float, updated_vcams: Dictionary) -> BlendNode:
		if get_depth() <= max_depth:
			return self
		if max_depth <= 0:
			var snap: CameraState3D = evaluate(up, delta, updated_vcams)
			return BlendNode.from_snapshot(snap, target_vcam)
		if child_a != null:
			child_a = child_a.collapse_to_depth(max_depth - 1, up, delta, updated_vcams)
		if child_b != null:
			child_b = child_b.collapse_to_depth(max_depth - 1, up, delta, updated_vcams)
		return self


func _ready() -> void:
	if output_camera == null and get_parent() is Camera3D:
		output_camera = get_parent() as Camera3D
	_configure_output_camera()


func _process(delta: float) -> void:
	if update_mode == UpdateMode.IDLE:
		manual_update(delta)


func _physics_process(delta: float) -> void:
	if update_mode == UpdateMode.PHYSICS:
		manual_update(delta)


## Registers a VirtualCamera3D explicitly (useful for headless tests outside SceneTree).
func register_vcam(vcam: VirtualCamera3D) -> void:
	if vcam != null and not _manual_vcams.has(vcam):
		_manual_vcams.append(vcam)


## Unregisters a manually registered VirtualCamera3D.
func unregister_vcam(vcam: VirtualCamera3D) -> void:
	_manual_vcams.erase(vcam)


## Returns the currently active target VirtualCamera3D.
func get_active_vcam() -> VirtualCamera3D:
	return _active_vcam


## Returns the last evaluated output CameraState3D.
func get_active_state() -> CameraState3D:
	return _current_state


## Returns true if a camera blend is currently in progress.
func is_blending() -> bool:
	return _active_blend != null and not _active_blend.is_complete()


## Returns current nested blend tree depth (0 when not blending).
func get_active_blend_depth() -> int:
	if _active_blend == null:
		return 0
	return _active_blend.get_depth()


## Immediately cuts to the specified VirtualCamera3D, cancelling any active blend.
func cut_to(vcam: VirtualCamera3D) -> void:
	if vcam == null:
		return
	var outgoing: VirtualCamera3D = _active_vcam
	var was_blending: bool = is_blending()
	_active_blend = null
	_active_vcam = vcam
	vcam.bump_activation_seq()

	if outgoing != null and outgoing != vcam:
		vcam.on_transition_from(_current_state, 0.0)
	if outgoing != vcam:
		camera_activated.emit(vcam, outgoing)
	if was_blending:
		blend_finished.emit(vcam)

	var evaluated: CameraState3D = vcam.update_camera_state(world_up, 0.0)
	_current_state.copy_from(evaluated)
	_apply_state_to_camera(_current_state)


## Executes one full brain arbitration, blend progression, and Camera3D update tick.
func manual_update(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	var updated_vcams: Dictionary = {}
	var winner: VirtualCamera3D = _select_highest_priority_vcam()

	if winner != _active_vcam:
		_handle_camera_switch(winner, dt, updated_vcams)

	if _active_blend != null:
		_active_blend.advance(dt)
		var blended_state: CameraState3D = _active_blend.evaluate(world_up, dt, updated_vcams)
		_current_state.copy_from(blended_state)
		if _active_blend.is_complete():
			_active_blend = null
			blend_finished.emit(_active_vcam)
	elif _active_vcam != null and is_instance_valid(_active_vcam):
		var live_state: CameraState3D
		if updated_vcams.has(_active_vcam):
			live_state = updated_vcams[_active_vcam] as CameraState3D
		else:
			live_state = _active_vcam.update_camera_state(world_up, dt)
		_current_state.copy_from(live_state)

	_apply_state_to_camera(_current_state)


func _configure_output_camera() -> void:
	if output_camera != null:
		output_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _collect_candidate_vcams() -> Array[VirtualCamera3D]:
	var result: Array[VirtualCamera3D] = []
	if is_inside_tree():
		var group_nodes: Array[Node] = get_tree().get_nodes_in_group(VirtualCamera3D.VCAM_GROUP)
		for node: Node in group_nodes:
			if node is VirtualCamera3D and is_instance_valid(node):
				result.append(node as VirtualCamera3D)
	for vcam: VirtualCamera3D in _manual_vcams:
		if vcam != null and is_instance_valid(vcam) and not result.has(vcam):
			result.append(vcam)
	return result


func _select_highest_priority_vcam() -> VirtualCamera3D:
	var candidates: Array[VirtualCamera3D] = _collect_candidate_vcams()
	var best: VirtualCamera3D = null
	for vcam: VirtualCamera3D in candidates:
		if not vcam.is_vcam_live():
			continue
		if best == null:
			best = vcam
		elif vcam.priority > best.priority:
			best = vcam
		elif vcam.priority == best.priority and vcam.activation_seq > best.activation_seq:
			best = vcam
	return best


func _handle_camera_switch(incoming: VirtualCamera3D, delta: float, updated_vcams: Dictionary) -> void:
	var outgoing: VirtualCamera3D = _active_vcam
	if incoming == null:
		_active_vcam = null
		_active_blend = null
		if outgoing != null:
			camera_activated.emit(null, outgoing)
		return

	if outgoing == null:
		_active_vcam = incoming
		_active_blend = null
		camera_activated.emit(incoming, null)
		return

	incoming.on_transition_from(_current_state, delta)
	var blend_def: Dictionary = _resolve_blend_definition(outgoing, incoming)
	var style: int = int(blend_def.get("style", default_blend_style))
	var duration: float = maxf(float(blend_def.get("duration", default_blend_duration)), 0.0)

	# Reverse-blend proportional duration shortening when switching back to child_a's target mid-blend.
	if _active_blend != null and not _active_blend.is_complete():
		if _active_blend.child_a != null and _active_blend.child_a.target_vcam == incoming:
			var current_weight: float = clampf(_active_blend.get_weight(), 0.0, 1.0)
			duration *= current_weight

	_active_vcam = incoming
	camera_activated.emit(incoming, outgoing)

	if style == CameraDamper3D.BlendStyle.CUT or duration <= 1e-6:
		var was_blending: bool = is_blending()
		_active_blend = null
		if was_blending:
			blend_finished.emit(incoming)
		return

	var left_node: BlendNode
	if _active_blend != null and not _active_blend.is_complete():
		left_node = _active_blend.collapse_to_depth(MAX_BLEND_DEPTH - 1, world_up, delta, updated_vcams)
	else:
		left_node = BlendNode.from_vcam(outgoing)

	var right_node: BlendNode = BlendNode.from_vcam(incoming)
	_active_blend = BlendNode.from_blend(left_node, right_node, style, duration)
	blend_started.emit(outgoing, incoming, duration)


func _resolve_blend_definition(from_vcam: VirtualCamera3D, to_vcam: VirtualCamera3D) -> Dictionary:
	var fallback: Dictionary = {
		"style": int(default_blend_style),
		"duration": default_blend_duration,
	}
	var from_name: String = String(from_vcam.name) if from_vcam != null else ""
	var to_name: String = String(to_vcam.name) if to_vcam != null else ""

	if custom_blends is Array:
		var best_score: int = -1
		var best_rule: Dictionary = {}
		for entry: Variant in custom_blends:
			if not (entry is Dictionary):
				continue
			var rule: Dictionary = entry as Dictionary
			var from_score: int = _match_rule_endpoint(rule.get("from", "*"), from_vcam, from_name)
			if from_score < 0:
				continue
			var to_score: int = _match_rule_endpoint(rule.get("to", "*"), to_vcam, to_name)
			if to_score < 0:
				continue
			var total_score: int = from_score + to_score
			if total_score > best_score:
				best_score = total_score
				best_rule = rule
		if best_score >= 0:
			return {
				"style": int(best_rule.get("style", default_blend_style)),
				"duration": float(best_rule.get("duration", default_blend_duration)),
			}
	elif custom_blends is Dictionary:
		var dict: Dictionary = custom_blends as Dictionary
		var arrow_keys: Array[String] = [
			"%s->%s" % [from_name, to_name],
			"%s->*" % from_name,
			"*->%s" % to_name,
			"*->*",
		]
		for key: String in arrow_keys:
			if dict.has(key) and dict[key] is Dictionary:
				var rule: Dictionary = dict[key] as Dictionary
				return {
					"style": int(rule.get("style", default_blend_style)),
					"duration": float(rule.get("duration", default_blend_duration)),
				}
		for from_key: String in [from_name, "*"]:
			if dict.has(from_key) and dict[from_key] is Dictionary:
				var sub: Dictionary = dict[from_key] as Dictionary
				for to_key: String in [to_name, "*"]:
					if sub.has(to_key) and sub[to_key] is Dictionary:
						var nested_rule: Dictionary = sub[to_key] as Dictionary
						return {
							"style": int(nested_rule.get("style", default_blend_style)),
							"duration": float(nested_rule.get("duration", default_blend_duration)),
						}

	return fallback


func _match_rule_endpoint(spec: Variant, vcam: VirtualCamera3D, vcam_name: String) -> int:
	if spec == null:
		return 0
	if spec is VirtualCamera3D:
		return 2 if spec == vcam else -1
	var text: String = String(spec)
	if text == "" or text == "*":
		return 0
	return 2 if text == vcam_name else -1


func _apply_state_to_camera(state: CameraState3D) -> void:
	if output_camera == null or state == null:
		return
	output_camera.global_transform = state.get_final_transform()
	if state.lens != null:
		state.lens.apply_to_camera(output_camera)
