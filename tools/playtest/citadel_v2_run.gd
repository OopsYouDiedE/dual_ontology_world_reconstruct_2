extends SceneTree
## Citadel V2 real-player evaluation runner. A synthetic player drives the real RoguePlayer
## controller (Input actions + orbit_by + jump) through the unmodified level: it walks into the
## streamed world like a human (doors, stairs, gangways, sealed swap booths), re-scanning the physics-true
## lattice before every leg. One run -> one `RESULT {json}` line.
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

## Route plans: ordered legs through ONE continuous world. "walk" legs go to a world point (the player simply
## walks through whatever door, stair or gangway is on the way; `expect` is the zone he must be in on arrival);
## "swap" legs walk to a sealed booth and step in (the only place the world ever moves the player);
## "goal" is the exit gate. The harness never touches the streaming layer.
const SPAWN_302 := "swap_302_wardrobe_fold"
const PLANS := {
	"direct": [
		{"kind": "walk", "pos": Vector3(-39.5, 0.0, 10.5), "expect": EXT, "name": "cliff_south_door"},
		{"kind": "goal"},
	],
	"tour3": [  # cliff -> plaza -> rotunda -> pit stair -> underworks -> plaza -> exit
		{"kind": "walk", "pos": Vector3(-39.5, 0.0, 10.5), "expect": EXT, "name": "cliff_south_door"},
		{"kind": "walk", "pos": Vector3(0.0, 0.0, 9.0), "expect": ROT, "name": "rotunda_south_door"},
		{"kind": "walk", "pos": Vector3(-18.5, 0.0, 22.0), "expect": EXT, "name": "back_to_plaza"},
		{"kind": "walk", "pos": Vector3(-14.5, -12.04, 0.0), "expect": UNDER, "name": "pit_stair_trunk"},
		{"kind": "walk", "pos": Vector3(-18.5, 0.0, 22.0), "expect": EXT, "name": "pit_stair_up"},
		{"kind": "goal"},
	],
	"tour5": [  # all five zones: 302 wardrobe -> fold -> clock booth -> rotunda dome -> plaza -> underworks -> exit
		{"kind": "swap", "swap": "swap_302_wardrobe_fold", "side": "a", "expect": FOLD, "name": "wardrobe_booth"},
		{"kind": "swap", "swap": "swap_dome_clock_fold", "side": "b", "expect": ROT, "name": "clock_booth"},
		{"kind": "walk", "pos": Vector3(0.0, 0.0, 9.0), "expect": ROT, "name": "rotunda_floor"},
		{"kind": "walk", "pos": Vector3(-18.5, 0.0, 22.0), "expect": EXT, "name": "plaza"},
		{"kind": "walk", "pos": Vector3(-14.5, -12.04, 0.0), "expect": UNDER, "name": "pit_stair_trunk"},
		{"kind": "walk", "pos": Vector3(-18.5, 0.0, 22.0), "expect": EXT, "name": "pit_stair_up"},
		{"kind": "goal"},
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
var st: StreamingWorld
var teleports := 0
var max_step := 0.0
var _frame_prev := Vector3.INF
var _swaps_seen := 0
var reach
var rng := RandomNumberGenerator.new()
var hud: Label
var stat := {"stuck": 0, "swaps": 0, "jumps": 0, "falls": 0, "detours": 0, "replans": 0, "dist_m": 0.0, "zones": [], "notes": []}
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
	st = lv.streaming
	physics_frame.connect(_watch_frame)
	if show_hud:
		_make_hud()
	await _dwell(1.5)  # land, exactly as a human would
	_t0 = Engine.get_physics_frames()
	await _dwell(rng.randf_range(prof["look"][0], prof["look"][1]))  # takes in the room first
	var result := "CLEAR"
	var legs: Array = _expand_legs(prof)
	stat["zones"].append(st.current_zone)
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
	res["end_zone"] = st.current_zone
	res["swaps"] = st.swap_count
	res["teleports"] = teleports
	res["max_step_m"] = snappedf(max_step, 0.001)
	res["stream_log"] = st.stream_log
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
		if leg["kind"] == "goal":
			leg["pos"] = GOAL
			leg["name"] = "goal"
			leg["expect"] = EXT
		if prof["detours"] > 0 and leg["kind"] != "goal" and rng.randf() < 0.5:
			legs.append({"kind": "detour", "name": "wrong_turn_before_" + str(leg["name"])})
		legs.append(leg)
	return legs

## One physics frame of the whole run: the player must never be moved except by a swap booth.
func _watch_frame() -> void:
	if player == null or st == null:
		return
	var p: Vector3 = player.global_position
	if _swaps_seen != st.swap_count:
		_swaps_seen = st.swap_count
		_frame_prev = p
		return
	if _frame_prev != Vector3.INF:
		var d := p - _frame_prev
		var flat := Vector2(d.x, d.z).length()
		max_step = maxf(max_step, flat)
		if flat > 0.35 or absf(d.y) > 0.6:   # sprint is 0.065 m/frame; a depenetration pop is ~0.2; a teleport is metres
			teleports += 1
			if stat["notes"].size() < 8:
				stat["notes"].append("jump %.2f/%.2f at %s" % [flat, d.y, str(p)])
	_frame_prev = p

## Opens (or closes) every booth door so the physics scan sees through them.
func _booths_open(on: bool) -> void:
	for s in st.swaps:
		for side in ["a", "b"]:
			var b: StreamingBooth = s[side]
			b.hold_closed = 0.0
			b.open_amount = 1.0 if on else 0.0
			b.target_open = 1.0 if on else 0.0
			b.step(0.0)

func _scan_active_zone() -> void:
	await physics_frame
	await physics_frame
	var in_fold := st.current_zone == FOLD
	st.set_physics_process(false)
	# the fold is its own island; every other zone shares one continuous lattice
	for id in st.zones.keys():
		(st.zones[id] as StreamingZone).set_active((id == FOLD) == in_fold or st.always_on.has(id))
	_booths_open(true)
	var keep: int = player.collision_layer
	player.collision_layer = 0
	await physics_frame
	await physics_frame
	reach = Reach.new()
	if in_fold:
		reach.scan(lv.get_world_3d().direct_space_state, CitadelV2WorldLayout.FOLD_ORIGIN.x, CitadelV2WorldLayout.FOLD_ORIGIN.z)
	else:
		reach.scan(lv.get_world_3d().direct_space_state)
		# players treat the sunken railway trench as a ditch, not a road: keep the planner on the plaza level
		for i in range(reach.nodes_pos.size()):
			var q: Vector3 = reach.nodes_pos[i]
			if q.y < -0.3 and q.y > -5.2 and absf(q.z) < 9.0 and (q.x < -52.0 or q.x > -26.0):
				reach.blocked[i] = true
	player.collision_layer = keep
	_booths_open(false)
	st.set_physics_process(true)
	st._refresh_active(true)
	await physics_frame

func _do_leg(leg: Dictionary, prof: Dictionary) -> String:
	await _scan_active_zone()
	if leg["kind"] == "detour":
		var p := _random_floor(10.0, 30.0)
		if p == Vector3.INF:
			return "ok"
		var r: String = await _walk_to(p, leg, prof)
		if r == "ok":
			stat["detours"] += 1
			await _dwell(rng.randf_range(1.0, 3.0))
		return "ok"  # a wasted detour never fails the run
	if leg["kind"] == "swap":
		return await _do_swap_leg(leg, prof)
	var r2: String = await _walk_to(leg["pos"], leg, prof)
	if r2 != "ok":
		return r2
	if st.current_zone != str(leg["expect"]):
		stat["notes"].append("zone_mismatch want=%s have=%s" % [leg["expect"], st.current_zone])
		return "wrong_zone"
	if stat["zones"].is_empty() or stat["zones"][stat["zones"].size() - 1] != st.current_zone:
		stat["zones"].append(st.current_zone)
	return "ok"

## Walk to the front of a sealed booth, then straight in until the booth swaps the player.
func _do_swap_leg(leg: Dictionary, prof: Dictionary) -> String:
	var booth: StreamingBooth = null
	for s2 in st.swaps:
		if s2["id"] == leg["swap"]:
			booth = s2[leg["side"]]
	if booth == null:
		return "no_booth"
	var front: Vector3 = booth.global_transform * Vector3(0.0, 0.0, booth.size.z * 0.5 + 1.8)
	var r: String = await _walk_to(front, leg, prof)
	if r != "ok":
		return r
	var n0 := st.swap_count
	var inside: Vector3 = booth.global_transform * Vector3(0.0, 0.0, -1.2)
	for i in range(60 * 8):
		_steer(Vector2(inside.x - player.global_position.x, inside.z - player.global_position.z))
		await physics_frame
		if st.swap_count > n0:
			break
	_release()
	if st.swap_count == n0:
		stat["notes"].append("booth_refused @%s" % str(player.global_position))
		return "booth_refused"
	stat["swaps"] += 1
	await _dwell(0.4)
	if st.current_zone != str(leg["expect"]):
		stat["notes"].append("zone_mismatch want=%s have=%s" % [leg["expect"], st.current_zone])
		return "wrong_zone"
	stat["zones"].append(st.current_zone)
	return "ok"

# --- driving --------------------------------------------------------------------------
func _walk_to(target: Vector3, leg: Dictionary, prof: Dictionary) -> String:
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
		var r: String = await _follow(path, leg, prof)
		if r == "replan":
			stat["replans"] += 1
			if stat["replans"] > 30:
				return "stuck"
			continue
		return r
	return "stuck"

func _follow(path: Array, leg: Dictionary, prof: Dictionary) -> String:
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
			print("TRACE t=%.1f zone=%s spd=%.2f pos=(%.1f,%.1f,%.1f) idx=%d/%d" % [float(Engine.get_physics_frames() - _t0) / 60.0, st.current_zone, Vector2(player.velocity.x, player.velocity.z).length(), p.x, p.y, p.z, idx, path.size()])
		if trace and not player.is_on_floor() and st.current_zone == FOLD and Engine.get_physics_frames() % 3 == 0:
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
	var ix := int(round((land.x - reach.ox - reach.MIN_XZ) / reach.STEP))
	var iz := int(round((land.z - reach.oz - reach.MIN_XZ) / reach.STEP))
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
	hud.text = "%s  seed %d   t=%5.1fs\n%s   zones passed: %d" % [persona, seed_v, float(Engine.get_physics_frames() - _t0) / 60.0, st.current_zone.replace("zone_", ""), stat["zones"].size()]
