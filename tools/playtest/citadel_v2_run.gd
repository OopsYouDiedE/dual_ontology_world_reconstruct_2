extends SceneTree
## Citadel V2 real-player evaluation runner. A synthetic player drives the real RoguePlayer
## controller (Input actions + orbit_by + jump) through the unmodified level: it walks into the
## doorway triggers like a human, and every zone it enters is re-scanned (physics-true lattice)
## to plan the next leg. One run -> one `RESULT {json}` line.
##
## godot --headless --path . --fixed-fps 60 -s res://tools/playtest/citadel_v2_run.gd -- \
##       --persona=tour_walk --seed=3 [--max-sec=900] [--hud] [--trace]
## Engine.time_scale scales the physics delta, so it is left at 1.0.

const LevelScript := preload("res://levels/opening_15m_citadel_v2/CitadelV2Level.gd")
const Reach := preload("res://tools/playtest/CitadelV2Reach.gd")
const Stage := preload("res://framework/rendering/AcademyStage.gd")
const GOAL := Vector3(44.0, 0.0, -26.0)
const EXT := "zone_exterior"
const CLIFF := "zone_cliff_interior"
const ROT := "zone_rotunda_interior"
const UNDER := "zone_underworks"
const FOLD := "zone_temporal_fold"

## Route plans: ordered legs. door legs name the portal endpoint to walk into
## (portal id + "from"/"to" side = which endpoint of the portal record); the zone switch is
## done by the level's own walk-through trigger, never by the harness.
const PLANS := {
	"direct": [
		{"zone": EXT, "kind": "goal"},
	],
	"tour3": [  # exterior -> rotunda -> underworks -> rotunda -> exterior
		{"zone": EXT, "kind": "door", "portal": "portal_ext_to_rotunda_grand", "side": "from"},
		{"zone": ROT, "kind": "door", "portal": "portal_rotunda_pendulum_pit_to_underworks", "side": "from"},
		{"zone": UNDER, "kind": "door", "portal": "portal_rotunda_lift_to_underworks", "side": "to"},
		{"zone": ROT, "kind": "door", "portal": "portal_ext_to_rotunda_grand", "side": "to"},
		{"zone": EXT, "kind": "goal"},
	],
	"tour5": [  # all five zones
		{"zone": EXT, "kind": "door", "portal": "portal_ext_to_rotunda_grand", "side": "from"},
		{"zone": ROT, "kind": "door", "portal": "portal_cliff_f2_to_rotunda_mezz", "side": "to"},
		{"zone": CLIFF, "kind": "door", "portal": "portal_cliff_302_to_temporal_fold", "side": "from"},
		{"zone": FOLD, "kind": "door", "portal": "portal_temporal_fold_to_rotunda_dome", "side": "from"},
		{"zone": ROT, "kind": "door", "portal": "portal_rotunda_pendulum_pit_to_underworks", "side": "from"},
		{"zone": UNDER, "kind": "door", "portal": "portal_rotunda_lift_to_underworks", "side": "to"},
		{"zone": ROT, "kind": "door", "portal": "portal_ext_to_rotunda_grand", "side": "to"},
		{"zone": EXT, "kind": "goal"},
	],
}
## persona -> route plan + pacing
const PERSONAS := {
	"direct_sprint": {"plan": "direct", "sprint": 0.92, "pause_every": 0.0, "look": [0.5, 1.5], "detours": 0},
	"direct_walk": {"plan": "direct", "sprint": 0.0, "pause_every": 0.0, "look": [2.0, 5.0], "detours": 0},
	"tour_sprint": {"plan": "tour3", "sprint": 0.92, "pause_every": 0.0, "look": [0.5, 1.5], "detours": 0},
	"tour_walk": {"plan": "tour3", "sprint": 0.0, "pause_every": 0.0, "look": [2.0, 5.0], "detours": 0},
	"tour_cautious": {"plan": "tour3", "sprint": 0.0, "pause_every": 9.0, "pause_len": 1.8, "look": [4.0, 9.0], "detours": 0},
	"tour_lost": {"plan": "tour3", "sprint": 0.4, "pause_every": 0.0, "look": [2.0, 6.0], "detours": 1},
	"fold_walk": {"plan": "tour5", "sprint": 0.0, "pause_every": 0.0, "look": [2.0, 5.0], "detours": 0},
	"fold_sprint": {"plan": "tour5", "sprint": 0.92, "pause_every": 0.0, "look": [0.5, 1.5], "detours": 0},
}

var persona := "tour_walk"
var seed_v := 1
var max_sec := 900.0
var show_hud := false
var trace := false
var lv
var player
var mgr
var reach
var rng := RandomNumberGenerator.new()
var hud: Label
var stat := {"stuck": 0, "jumps": 0, "falls": 0, "detours": 0, "replans": 0, "dist_m": 0.0, "zones": [], "notes": []}
var legs_done: Array = []
var _sprint_pref := false
var _prev_p := Vector3.ZERO
var _force_sprint := false
var _stair_walk := false
var _unblocks := 0
var _t0 := 0
var _leap_fails := {}

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--persona="):
			persona = a.substr(10)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--max-sec="):
			max_sec = float(a.substr(10))
		elif a == "--hud":
			show_hud = true
		elif a == "--trace":
			trace = true
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	rng.seed = seed_v * 7919 + persona.hash()
	var prof: Dictionary = PERSONAS[persona]
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 32
	lv = LevelScript.new()
	lv.run_seed = 1900
	root.add_child(lv)
	for i in range(4):
		await physics_frame
	player = lv.player
	mgr = lv.build_result["portal_mgr"]
	if show_hud:
		_make_hud()
	await _dwell(1.5)  # land, exactly as a human would
	_t0 = Engine.get_physics_frames()
	await _dwell(rng.randf_range(prof["look"][0], prof["look"][1]))  # takes in the room first
	var result := "CLEAR"
	var legs: Array = _expand_legs(prof)
	stat["zones"].append(str(mgr.active_zone_id))
	for leg: Dictionary in legs:
		var r: String = await _do_leg(leg, prof)
		if r != "ok":
			result = "DNF_" + r + "@" + str(leg.get("name", leg["kind"]))
			break
		legs_done.append(str(leg.get("name", leg["kind"])))
	var t := float(Engine.get_physics_frames() - _t0) / 60.0
	var res := {"persona": persona, "seed": seed_v, "result": result, "time_s": snappedf(t, 0.1), "legs_done": legs_done.size(), "legs_total": legs.size()}
	for k in stat.keys():
		res[k] = stat[k] if not (stat[k] is float) else snappedf(stat[k], 0.1)
	res["end_zone"] = str(mgr.active_zone_id)
	res["portal_log"] = lv.portal_log
	res["end_pos"] = [snappedf(player.global_position.x, 0.1), snappedf(player.global_position.y, 0.1), snappedf(player.global_position.z, 0.1)]
	print("RESULT " + JSON.stringify(res))
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(res))
		f.close()
	_release()
	quit()

# --- plan -----------------------------------------------------------------------------
func _expand_legs(prof: Dictionary) -> Array:
	var legs: Array = []
	for raw: Dictionary in PLANS[prof["plan"]]:
		var leg := raw.duplicate()
		if leg["kind"] == "door":
			for spec: Dictionary in lv.build_result["portals"]:
				if spec["id"] == leg["portal"]:
					leg["pos"] = spec["from_pos"] if leg["side"] == "from" else spec["to_pos"]
					leg["name"] = "%s.%s" % [str(leg["portal"]).replace("portal_", ""), leg["side"]]
		elif leg["kind"] == "goal":
			leg["pos"] = GOAL
			leg["name"] = "goal"
		if prof["detours"] > 0 and leg["kind"] != "goal" and rng.randf() < 0.5:
			legs.append({"zone": leg["zone"], "kind": "detour", "name": "wrong_turn_before_" + str(leg["name"])})
		legs.append(leg)
	return legs

func _scan_active_zone() -> void:
	await physics_frame
	await physics_frame
	var keep: int = player.collision_layer
	player.collision_layer = 0
	await physics_frame
	reach = Reach.new()
	reach.scan(lv.get_world_3d().direct_space_state)
	player.collision_layer = keep
	if str(mgr.active_zone_id) == EXT:
		# players treat the sunken railway trench as a ditch, not a road: keep the planner on the plaza level
		for i in range(reach.nodes_pos.size()):
			if reach.nodes_pos[i].y < -1.0:
				reach.blocked[i] = true

func _do_leg(leg: Dictionary, prof: Dictionary) -> String:
	if str(mgr.active_zone_id) != str(leg["zone"]):
		stat["notes"].append("zone_mismatch want=%s have=%s" % [leg["zone"], mgr.active_zone_id])
		return "wrong_zone"
	await _scan_active_zone()
	if leg["kind"] == "detour":
		var p := _random_floor(10.0, 30.0)
		if p == Vector3.INF:
			return "ok"
		var r: String = await _walk_to(p, leg, prof, false)
		if r == "ok":
			stat["detours"] += 1
			await _dwell(rng.randf_range(1.0, 3.0))
		return "ok"  # a wasted detour never fails the run
	var portals_before: int = lv.portal_log.size()
	var r2: String = await _walk_to(leg["pos"], leg, prof, leg["kind"] == "door")
	if leg["kind"] == "door":
		if lv.portal_log.size() > portals_before:
			stat["zones"].append(str(mgr.active_zone_id))
			return "ok"
		return r2 if r2 != "ok" else "no_portal_fired"
	return r2

# --- driving --------------------------------------------------------------------------
func _walk_to(target: Vector3, leg: Dictionary, prof: Dictionary, door: bool) -> String:
	var portals_before: int = lv.portal_log.size()
	var attempts := 0
	while attempts < 16:
		attempts += 1
		var here_n: int = reach.nearest_node(player.global_position, 4.0, 4.0)
		var tgt_n: int = reach.nearest_node(target, 4.0, 3.0)
		if here_n < 0 or tgt_n < 0:
			stat["notes"].append("no_floor %s here=%s tgt=%s" % [str(leg.get("name", "?")), str(here_n >= 0), str(tgt_n >= 0)])
			return "unreachable"
		var res: Dictionary = reach.dijkstra(here_n)
		if is_inf(res["dist"][tgt_n]) and not reach.blocked.is_empty() and _unblocks < 4:
			# the "no way through" was self-inflicted by spots marked bad earlier: a human just tries again
			_unblocks += 1
			reach.blocked.clear()
			_sprint_pref = false
			continue
		if is_inf(res["dist"][tgt_n]):
			stat["notes"].append("no_path " + str(leg.get("name", "?")))
			return "unreachable"
		var path: Array = reach.path_to(res, tgt_n)
		if trace:
			var pts: Array = []
			for k in range(0, path.size(), 3):
				var q: Vector3 = path[k]["pos"]
				pts.append("(%.1f,%.1f,%.1f)k%d" % [q.x, q.y, q.z, path[k]["kind"]])
			print("PATH from=(%.1f,%.1f,%.1f) %s" % [player.global_position.x, player.global_position.y, player.global_position.z, " ".join(pts)])
		var r: String = await _follow(path, leg, prof, door, portals_before)
		if r == "replan":
			stat["replans"] += 1
			if stat["replans"] > 30:
				return "stuck"
			continue
		return r
	return "stuck"

func _follow(path: Array, leg: Dictionary, prof: Dictionary, door: bool, portals_before: int) -> String:
	var idx := 1
	var last_pos: Vector3 = player.global_position
	var last_check := Engine.get_physics_frames()
	var stuck_run := 0
	var next_pause: float = (prof["pause_every"] * rng.randf_range(0.7, 1.3)) if prof["pause_every"] > 0.0 else INF
	var since_pause := 0.0
	var target: Vector3 = path[path.size() - 1]["pos"]
	_sprint_pref = rng.randf() < prof["sprint"]
	_prev_p = player.global_position
	while idx < path.size():
		if float(Engine.get_physics_frames() - _t0) / 60.0 > max_sec:
			_release()
			return "timeout"
		if door and lv.portal_log.size() > portals_before:
			_release()
			return "ok"
		var p: Vector3 = player.global_position
		var low_y: float = minf(path[min(idx, path.size() - 1)]["pos"].y, path[maxi(idx - 1, 0)]["pos"].y)
		if p.y < low_y - 2.5 and player.is_on_floor() and not (node_drop_ok(path, idx)):
			stat["falls"] += 1
			if trace:
				var fq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, -1.0, 0), 1)
				var fh: Dictionary = lv.get_world_3d().direct_space_state.intersect_ray(fq)
				print("FLOOR ", (fh["collider"] as Node).get_path() if not fh.is_empty() else "none")
				print("FALL idx=%d kind=%d prevk=%d p=%s node=%s prev=%s" % [idx, path[idx]["kind"], path[maxi(idx - 1, 0)]["kind"], str(p), str(path[idx]["pos"]), str(path[maxi(idx - 1, 0)]["pos"])])
			if idx >= 1 and path[idx]["kind"] == 1:
				var key := "%d>%d" % [path[idx - 1]["id"], path[idx]["id"]]
				_leap_fails[key] = int(_leap_fails.get(key, 0)) + 1
				var rise: float = path[idx]["pos"].y - path[idx - 1]["pos"].y
				if _leap_fails[key] >= 3 or rise > 0.5:
					if rise > 0.5:
						reach.ban_jumps_near(path[idx - 1]["pos"], 1.4)
					else:
						reach.ban_edge(path[idx - 1]["id"], path[idx]["id"])
			_release()
			return "replan"
		while idx < path.size() - 1 and Vector2(p.x - path[idx]["pos"].x, p.z - path[idx]["pos"].z).length() < 0.9 and absf(p.y - path[idx]["pos"].y) < 0.7:
			idx += 1
		var node: Dictionary = path[idx]
		var tp: Vector3 = node["pos"]
		if node["kind"] == 1 or (not player.is_on_floor() and idx > 0 and path[idx - 1]["kind"] == 1):
			# leaps aim at the middle of the landing platform, not at the lattice node on its rim
			var lidx: int = idx if node["kind"] == 1 else idx - 1
			if lidx >= 1 and path[lidx]["kind"] == 1:
				tp = _platform_centre(path[lidx]["pos"])
		var flat := Vector2(tp.x - p.x, tp.z - p.z)
		if idx >= path.size() - 1 and flat.length() < 1.0:
			break
		if leg["kind"] == "goal" and Vector2(p.x - GOAL.x, p.z - GOAL.z).length() <= 2.5 and absf(p.y - GOAL.y) < 2.0:
			break
		if node["kind"] == 1:
			# real jump: line up at the take-off node, sprint (a walking jump only clears ~2.3 m), leap
			var takeoff: Vector3 = path[idx - 1]["pos"]
			var d_take := Vector2(p.x - takeoff.x, p.z - takeoff.z).length()
			_force_sprint = d_take < 6.0
			if (d_take < 0.15 or (d_take < 2.5 and _edge_ahead(flat)) or (d_take < 1.0 and Vector2(player.velocity.x, player.velocity.z).length() < 0.8)) and player.is_on_floor():
				Input.action_press("ui_accept")
				stat["jumps"] += 1
				await physics_frame
				Input.action_release("ui_accept")
		else:
			_force_sprint = false
		_stair_walk = node["kind"] != 1 and absf(tp.y - p.y) > 0.45  # nobody sprints up or down a steep stair
		_steer(flat)
		if trace and Engine.get_physics_frames() % 30 == 0:
			print("TRACE t=%.1f zone=%s spd=%.2f pos=(%.1f,%.1f,%.1f) idx=%d/%d" % [float(Engine.get_physics_frames() - _t0) / 60.0, str(mgr.active_zone_id), Vector2(player.velocity.x, player.velocity.z).length(), p.x, p.y, p.z, idx, path.size()])
		if trace and not player.is_on_floor() and str(mgr.active_zone_id) == FOLD and Engine.get_physics_frames() % 3 == 0:
			print("AIR pos=(%.2f,%.2f,%.2f) v=(%.2f,%.2f,%.2f)" % [p.x, p.y, p.z, player.velocity.x, player.velocity.y, player.velocity.z])
		stat["dist_m"] += p.distance_to(_prev_p)
		_prev_p = p
		await physics_frame
		since_pause += 1.0 / 60.0
		if since_pause >= next_pause:
			_release()
			await _dwell(prof.get("pause_len", 1.5) * rng.randf_range(0.8, 1.4))
			since_pause = 0.0
			next_pause = prof["pause_every"] * rng.randf_range(0.7, 1.3)
		if Engine.get_physics_frames() - last_check >= 60:
			var moved := Vector2(player.global_position.x - last_pos.x, player.global_position.z - last_pos.z).length()
			if moved < 0.35:
				stuck_run += 1
				_sprint_pref = false  # a human who keeps stumbling on a steep stair slows down
				stat["stuck"] += 1
				if stat["notes"].size() < 8:
					stat["notes"].append("stuck@%s hit=%s" % [str(player.global_position), _blockers()])
				Input.action_press("ui_accept")
				await physics_frame
				Input.action_release("ui_accept")
				if stuck_run >= 3:
					_release()
					reach.block_around(player.global_position, 0.6)
					return "replan"
			else:
				stuck_run = 0
			last_pos = player.global_position
			last_check = Engine.get_physics_frames()
		if show_hud:
			_update_hud()
	_release()
	if door and lv.portal_log.size() <= portals_before:
		# arrived at the doorway but the trigger has not fired yet: step onto it
		for i in range(90):
			_steer(Vector2(target.x - player.global_position.x, target.z - player.global_position.z))
			await physics_frame
			if lv.portal_log.size() > portals_before:
				break
		_release()
	return "ok"

## true when the floor ends within a stride in the walking direction (the natural place to leap)
func _edge_ahead(flat: Vector2) -> bool:
	if flat.length() < 0.01:
		return false
	var d := flat.normalized()
	var a: Vector3 = player.global_position + Vector3(d.x * 0.05, 0.4, d.y * 0.05)
	var q := PhysicsRayQueryParameters3D.create(a, a + Vector3(0, -1.2, 0), 1)
	return lv.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## centre of the flat platform around a landing node (what a human aims a leap at)
func _platform_centre(land: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	var ix := int(round((land.x - reach.MIN_XZ) / reach.STEP))
	var iz := int(round((land.z - reach.MIN_XZ) / reach.STEP))
	for dx in range(-4, 5):
		for dz in range(-4, 5):
			var k := Vector2i(ix + dx, iz + dz)
			if not reach.col_nodes.has(k):
				continue
			for j: int in reach.col_nodes[k]:
				var q: Vector3 = reach.nodes_pos[j]
				if absf(q.y - land.y) < 0.12:
					sum += q
					n += 1
	return land if n == 0 else sum / float(n)

func node_drop_ok(path: Array, idx: int) -> bool:
	return path[min(idx, path.size() - 1)]["kind"] == 2

func _steer(flat: Vector2) -> void:
	var want := atan2(-flat.x, -flat.y)
	var cur: float = player._yaw + player._look_pending.x
	var err := wrapf(want - cur, -PI, PI)
	player.orbit_by(Vector2(-err / Stage.LOOK_SENSITIVITY, 0.0))
	if absf(err) < 0.7:
		Input.action_press("move_up", 1.0)
		if (_sprint_pref or _force_sprint) and not _stair_walk:
			Input.action_press("rogue_sprint")
		else:
			Input.action_release("rogue_sprint")
	else:
		Input.action_release("move_up")
		Input.action_release("rogue_sprint")

func _release() -> void:
	for act in ["move_up", "move_down", "move_left", "move_right", "rogue_sprint", "ui_accept"]:
		Input.action_release(act)

func _dwell(sec: float) -> void:
	_release()
	var until := Engine.get_physics_frames() + int(sec * 60.0)
	while Engine.get_physics_frames() < until:
		await physics_frame

func _random_floor(min_d: float, max_d: float) -> Vector3:
	var here: Vector3 = player.global_position
	var here_n: int = reach.nearest_node(here, 4.0, 4.0)
	if here_n < 0:
		return Vector3.INF
	var res: Dictionary = reach.dijkstra(here_n, false, false)
	var dist: PackedFloat64Array = res["dist"]
	var pool: Array[int] = []
	for i in range(dist.size()):
		if dist[i] >= min_d and dist[i] <= max_d and absf(reach.nodes_pos[i].y - here.y) < 2.0:
			pool.append(i)
	if pool.is_empty():
		return Vector3.INF
	return reach.nodes_pos[pool[rng.randi() % pool.size()]]

func _blockers() -> String:
	var names: Array = []
	for i in range(player.get_slide_collision_count()):
		var c: Object = player.get_slide_collision(i).get_collider()
		if c is Node:
			var path := str((c as Node).get_path())
			names.append(path.substr(max(0, path.length() - 90)))
	return str(names)

func _make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_color", Color(1, 1, 0.85))
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)

func _update_hud() -> void:
	hud.text = "%s  seed %d   t=%5.1fs\n%s   zones passed: %d" % [persona, seed_v, float(Engine.get_physics_frames() - _t0) / 60.0, str(mgr.active_zone_id).replace("zone_", ""), stat["zones"].size()]
