extends SceneTree
## Fair blind-playtest runner for sandbox whitebox levels.
## Exposes ONLY 3-raycast vision (upper/mid/lower), abyss probe, line-of-sight nearby interactables,
## and public HUD state to an external blind policy script, and drives ShoulderPlayer3D through
## real physics/input only.

var _scene_path := ""
var _policy_path := ""
var _summary_path := ""
var _max_seconds := 140.0

var _root_node: Node
var _level: Node
var _player: Node3D
var _policy: RefCounted

var _sim_t := 0.0
var _frame_count := 0
var _interact_cd := 0.0
var _jump_cd := 0.0
var _victory_hold_t := 0.0
var _finished := false
var _events: Array[Dictionary] = []
var _last_death_count := 0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene_path = arg.substr(8)
		elif arg.begins_with("--policy="):
			_policy_path = arg.substr(9)
		elif arg.begins_with("--summary="):
			_summary_path = arg.substr(10)
		elif arg.begins_with("--max-seconds="):
			_max_seconds = float(arg.substr(14))

	if _scene_path == "" or _policy_path == "":
		push_error("Usage: -- --scene=res://... --policy=/abs/or/res/policy.gd [--summary=/abs/out.json]")
		quit(2)
		return

	var ps := load(_scene_path) as PackedScene
	if ps == null:
		push_error("Failed to load scene: %s" % _scene_path)
		quit(2)
		return

	var pol_script := _load_policy_script(_policy_path)
	if pol_script == null:
		push_error("Failed to load policy script: %s" % _policy_path)
		quit(2)
		return
	_policy = pol_script.new()

	_root_node = ps.instantiate()
	get_root().add_child(_root_node)
	_level = _root_node.get_node_or_null("Level")
	_player = _root_node.get_node_or_null("Player") as Node3D


func _load_policy_script(path: String) -> GDScript:
	if path.begins_with("res://"):
		return load(path) as GDScript
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var src := f.get_as_text()
	f.close()
	var s := GDScript.new()
	s.source_code = src
	var err := s.reload()
	if err != OK:
		return null
	return s


func _physics_process(delta: float) -> bool:
	if _finished:
		return true
	_frame_count += 1
	if _frame_count < 8:
		return false
	if not is_instance_valid(_player) or not is_instance_valid(_level):
		return false

	_sim_t += delta
	_interact_cd = maxf(0.0, _interact_cd - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)

	var hud: Dictionary = {}
	if _level.has_method("get_blind_hud_state"):
		hud = _level.call("get_blind_hud_state")

	var dc := int(hud.get("death_count", 0))
	if dc > _last_death_count:
		_last_death_count = dc
		_events.append({"t": snappedf(_sim_t, 0.01), "event": "death_reset", "death_count": dc})

	if bool(hud.get("victory", false)):
		if _victory_hold_t == 0.0:
			_events.append({"t": snappedf(_sim_t, 0.01), "event": "victory", "pos": _vec_arr(_player.global_position)})
		_victory_hold_t += delta
		_player.call("set_ai_input", Vector3.ZERO)
		if _victory_hold_t >= 1.2:
			_finish(true, hud)
			return true
		return false

	if _sim_t >= _max_seconds:
		_finish(false, hud)
		return true

	var obs := _build_fair_observation(hud)
	var cmd: Dictionary = _policy.call("step", obs, delta)

	var move_dir: Vector3 = cmd.get("move_dir", Vector3.ZERO)
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()
	var look_yaw: float = float(cmd.get("look_yaw", INF))
	var sprint: bool = bool(cmd.get("sprint", false))
	_player.call("set_ai_input", move_dir, look_yaw, sprint, false)

	if bool(cmd.get("jump", false)) and _jump_cd <= 0.0:
		_player.call("request_jump")
		_jump_cd = 0.45

	if bool(cmd.get("interact", false)) and _interact_cd <= 0.0:
		var activated := _try_real_interact()
		if activated != "":
			_interact_cd = 0.55
			_events.append({"t": snappedf(_sim_t, 0.01), "event": "interact", "action": activated, "pos": _vec_arr(_player.global_position)})

	return false


func _try_real_interact() -> String:
	# Strictly activate only an enabled interactable within its real activatable distance
	var ppos := _player.global_position
	var best_it: Node = null
	var best_d := 999.0
	for it in _collect_interactables(_root_node):
		if not bool(it.get("enabled")):
			continue
		var ipos: Vector3 = _interactable_pos(it)
		var d := ppos.distance_to(ipos)
		var max_d := float(it.get("dist_activatable"))
		if max_d <= 0.1:
			max_d = 2.4
		if d <= max_d + 0.15 and d < best_d:
			best_d = d
			best_it = it
	if best_it != null:
		var act := str(best_it.get("action_id"))
		if _level.has_method("_on_level_action"):
			_level.call("_on_level_action", act, {"interactable": best_it})
			return act
	return ""


func _collect_interactables(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if not is_instance_valid(node):
		return out
	if node is Node3D and not (node as Node3D).visible:
		return out
	if node.get_script() != null and str(node.get_script().resource_path).ends_with("AcademyInteractable.gd"):
		out.append(node)
	for c in node.get_children():
		out.append_array(_collect_interactables(c))
	return out


func _interactable_pos(it: Node) -> Vector3:
	if it is Node3D:
		var off: Vector3 = it.get("anchor_offset") if it.get("anchor_offset") is Vector3 else Vector3.ZERO
		return (it as Node3D).global_position + off
	var p := it.get_parent()
	if p is Node3D:
		return (p as Node3D).global_position
	return Vector3.ZERO


func _build_fair_observation(hud: Dictionary) -> Dictionary:
	var space := _player.get_world_3d().direct_space_state
	var ppos := _player.global_position
	var vel: Vector3 = _player.get("velocity") if _player.get("velocity") is Vector3 else Vector3.ZERO
	var yaw := 0.0
	var cam: Camera3D = _player.get("camera") as Camera3D
	if is_instance_valid(cam):
		var fwd := -cam.global_transform.basis.z
		yaw = atan2(-fwd.x, -fwd.z)

	# 3-raycast vision (low/mid/high) across 7 fan directions
	var angles := [-75.0, -45.0, -20.0, 0.0, 20.0, 45.0, 75.0]
	var rays: Array[Dictionary] = []
	for deg in angles:
		var a := yaw + deg_to_rad(deg)
		var dir := Vector3(-sin(a), 0.0, -cos(a))
		var d_low := _cast_dist(space, ppos + Vector3(0, 0.35, 0), dir, 8.0)
		var d_mid := _cast_dist(space, ppos + Vector3(0, 0.95, 0), dir, 8.0)
		var d_high := _cast_dist(space, ppos + Vector3(0, 1.55, 0), dir, 8.0)
		var floor_probe := _cast_down(space, ppos + dir * 1.05 + Vector3(0, 0.60, 0), 3.0)
		rays.append({
			"deg": deg,
			"dir": dir,
			"low": d_low,
			"mid": d_mid,
			"high": d_high,
			"floor_ahead": floor_probe < 1.35,
			"step_up": d_low < 1.25 and d_mid > 1.35,
		})

	# Visible nearby interactables (line-of-sight + max 9.0m visual range)
	var eye := ppos + Vector3(0, 1.45, 0)
	var visible_items: Array[Dictionary] = []
	for it in _collect_interactables(_root_node):
		if not bool(it.get("enabled")):
			continue
		var ipos := _interactable_pos(it)
		var dist := ppos.distance_to(ipos)
		if dist > 9.5:
			continue
		if _has_los(space, eye, ipos):
			var max_d := float(it.get("dist_activatable"))
			if max_d <= 0.1:
				max_d = 2.4
			visible_items.append({
				"id": str(it.get("interactable_id")),
				"title": str(it.get("title_zh")),
				"verb": str(it.get("verb_zh")),
				"pos": ipos,
				"dist": dist,
				"activatable": dist <= max_d + 0.10,
			})

	return {
		"t": _sim_t,
		"pos": ppos,
		"vel": vel,
		"yaw": yaw,
		"on_floor": bool(_player.call("is_on_floor")),
		"rays": rays,
		"interactables": visible_items,
		"hud": hud,
	}


func _cast_dist(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3, max_d: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_d, 1)
	q.exclude = [_player.get_rid()] if _player is CollisionObject3D else []
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return max_d
	return origin.distance_to(hit["position"])


func _cast_down(space: PhysicsDirectSpaceState3D, origin: Vector3, max_d: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3(0, -max_d, 0), 1)
	q.exclude = [_player.get_rid()] if _player is CollisionObject3D else []
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return max_d
	return origin.distance_to(hit["position"])


func _has_los(space: PhysicsDirectSpaceState3D, from_p: Vector3, to_p: Vector3) -> bool:
	var dir := to_p - from_p
	var d := dir.length()
	if d < 0.35:
		return true
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p - dir.normalized() * 0.25, 1)
	q.exclude = [_player.get_rid()] if _player is CollisionObject3D else []
	var hit := space.intersect_ray(q)
	return hit.is_empty()


func _vec_arr(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


func _finish(ok: bool, hud: Dictionary) -> void:
	_finished = true
	var summary := {
		"scene": _scene_path,
		"policy": _policy_path,
		"cleared": ok,
		"sim_seconds": snappedf(_sim_t, 0.01),
		"death_count": int(hud.get("death_count", 0)),
		"final_pos": _vec_arr(_player.global_position),
		"final_hud": hud,
		"events": _events,
	}
	var txt := JSON.stringify(summary, "  ")
	print("BLIND_RUN_SUMMARY: " + JSON.stringify({"cleared": ok, "sim_seconds": summary["sim_seconds"], "death_count": summary["death_count"], "events": _events.size()}))
	if _summary_path != "":
		var f := FileAccess.open(_summary_path, FileAccess.WRITE)
		if f != null:
			f.store_string(txt)
			f.close()
	quit(0 if ok else 1)
