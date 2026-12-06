extends Node
## Endurance walker for the liminal_64 structures (tools only).
##
## Drives the real RoguePlayer (first person, no model) through Input actions inside one
## structure for a long stretch of game time and watches the physics: falling out of the world,
## getting trapped, tunnelling, NaN, being embedded in a collider, slow ticks, object leaks.
## Personas:
##   wanderer  random navmesh goals, random pauses / jumps / sprints
##   tourist   visits every anchor in turn (navmesh reachability), then wanders
##   chaos     no navigation: random headings, wall hugging, jump bursts, sprint
## liminal_soak.gd creates it, calls start() and writes report() into soak.json.

signal finished

const PlayerScene := preload("res://gameplay/player/RoguePlayer.tscn")

const MAX_EVENTS := 200
const MAX_TRACK := 2000
const MAX_CLEARS := 500
const CELL := 2.0
const WALK := 2.4
const FALL_MARGIN := 6.0
const TUNNEL_STEP := 0.9
const EMBED_DEPTH := 0.08
const STUCK_WINDOW := 3.0
const STUCK_MIN_MOVE := 0.2
const SLOW_TICK_MS := 60.0
const BINS := 1000          # step-time histogram: 0.1 ms per bin, last bin = overflow

var persona := "wanderer"
var duration := 300.0
var scene_id := ""
var rng := RandomNumberGenerator.new()
var structure: Node3D
var player: CharacterBody3D

var t := 0.0
var frames := 0
var running := false
var partial := true
var load_s := 0.0

var events: Array = []
var counters := {"goals_reached": 0, "goals_failed": 0, "stuck": 0, "fell": 0, "edge_falls": 0, "respawns": 0, "jumps": 0, "distance_m": 0.0, "level_changes": 0}
var track: Array = []
var reach := {}

var anchors := {}
var levels: Array = []
var cells_total := {}
var cells_seen := {}
var levels_seen := {}
var anchors_seen := {}
## A lap = leave spawn_entry and touch every anchor ("clear"). Durations are game time:
## physics ticks / 60, never wall clock, so they do not depend on how fast the test ran.
var clears: Array = []
var anchor_first := {}
var _nav_fail_logged := {}
var _lap_seen := {}
var _lap_start := 0.0
var _lap_dist0 := 0.0
var _lap_respawns0 := 0
var fall_y := -100.0
var spawn_pos := Vector3.ZERO
var footprint := Rect2()
var _port_pts: Array = []          # splice-port positions in structure space: open ends, not interior holes
var _last_ground := Vector3.ZERO

var nav_map := RID()
var nav_ok := false
var _nav_region: NavigationRegion3D
var _nav_polys: Array = []          # [Vector3, Vector3, Vector3] triangles (world space)

# Per-tick bookkeeping.
var _last_pos := Vector3.ZERO
var _last_level := -2
var _last_tick_us := 0
var _hist := PackedInt32Array()
var _step_max_ms := 0.0
var _step_sum_ms := 0.0
var _slow_logged := 0
var _next_track := 0.0
var _next_safe := 0.0
var _next_mem := 0.0
var _safe: Array = []
var _skip_tunnel := 0
var _mem: Array = []

# Goal following.
var _path := PackedVector3Array()
var _wp := 0
var _goal := Vector3.ZERO
var _goal_anchor := ""
var _goal_deadline := 0.0
var _has_goal := false
var _pause := 0.0
var _sprint := false
var _tour: Array = []
var _replans := 0
var _prog_pos := Vector3.ZERO
var _prog_t := 0.0
var _stuck_stage := 0
var _stuck_last_t := -99.0
var _stuck_spots: Array = []
var _recover := 0.0
var _recover_dir := 1.0

# Chaos.
var _chaos_t := 0.0
var _chaos_mode := "free"
var _chaos_yaw := 0.0
var _chaos_axes := Vector2(0, -1)
var _chaos_sprint := false
var _trap_acc := 0.0
var _trap_dist := 0.0
var _trap_wanted := 0.0

func setup(p_structure: Node3D, p_persona: String, p_seed: int, p_duration: float, p_scene_id: String) -> void:
	structure = p_structure
	persona = p_persona
	duration = p_duration
	scene_id = p_scene_id
	rng.seed = (p_seed * 7919 + persona.hash()) & 0x7fffffff
	_hist.resize(BINS)

# ── start ────────────────────────────────────────────────────────────────────────────────

func start() -> void:
	_analyze()
	_build_nav()
	_spawn_player()
	for i in 3:
		await get_tree().physics_frame
	if nav_ok:
		var waited := 0
		while waited < 300 and NavigationServer3D.map_get_closest_point(nav_map, _probe_point()).distance_to(_probe_point()) > 0.5:
			NavigationServer3D.map_force_update(nav_map)
			await get_tree().physics_frame
			waited += 1
	_compute_reach()
	# 导航地图在高负载下偶尔还没同步完（整个场景的 anchor 全判不可达，连出生点自己都算在内）：重算几次再下结论
	var retries := 0
	while nav_ok and retries < 6 and not bool(reach.get("spawn_entry", true)):
		retries += 1
		for i in 20:
			NavigationServer3D.map_force_update(nav_map)
			await get_tree().physics_frame
		_compute_reach()
	_pick_tour()
	_last_pos = player.global_position
	_prog_pos = _last_pos
	_last_tick_us = Time.get_ticks_usec()
	_sample_mem()
	running = true

func _analyze() -> void:
	anchors = structure.anchor_points() if structure.has_method("anchor_points") else {}
	var ys := {}
	var zones: Array = structure.floors() if structure.has_method("floors") else []
	for z in zones:
		ys[snappedf(structure.relative(z).origin.y, 0.5)] = true
	levels = ys.keys()
	levels.sort()
	if levels.is_empty():
		levels = [0.0]
	# "Fell out of the world" = below every floor zone by FALL_MARGIN AND below the deepest collider, so
	# dropping down a deep shaft onto its bottom is not reported as a void fall.
	fall_y = minf(float(levels[0]) - FALL_MARGIN, _lowest_collider_y() - 4.0)
	for z in zones:
		var xf: Transform3D = structure.relative(z)
		var poly := PackedVector2Array()
		for p: Vector2 in z.polygon:
			var w := xf * Vector3(p.x, 0.0, p.y)
			poly.append(Vector2(w.x, w.z))
		if poly.size() < 3:
			continue
		var box := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			box = box.expand(p)
		var li := _level_index(xf.origin.y)
		for cz in range(floori(box.position.y / CELL), ceili(box.end.y / CELL)):
			for cx in range(floori(box.position.x / CELL), ceili(box.end.x / CELL)):
				if Geometry2D.is_point_in_polygon(Vector2((cx + 0.5) * CELL, (cz + 0.5) * CELL), poly):
					cells_total[Vector3i(cx, cz, li)] = true
	if structure.has_method("liminal_ports"):
		for port in structure.liminal_ports():
			_port_pts.append(structure.relative(port).origin)
	var first := true
	for k in cells_total:
		var r := Rect2(Vector2(k.x * CELL, k.y * CELL), Vector2(CELL, CELL))
		footprint = r if first else footprint.merge(r)
		first = false

## True when a point is on an open rim: outside the footprint, within 2.5 m of its outline, or within
## 4 m (plan view) of a splice port. Those ends join a neighbouring structure once the world is stitched;
## falling there is an open edge, not a hole in the interior.
func _near_rim(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	for pp in _port_pts:
		if Vector2(pp.x, pp.z).distance_to(q) < 4.0:
			return true
	if footprint.size == Vector2.ZERO:
		return true
	if not footprint.has_point(q):
		return true
	var d := minf(minf(q.x - footprint.position.x, footprint.end.x - q.x), minf(q.y - footprint.position.y, footprint.end.y - q.y))
	return d < 2.5

func _lowest_collider_y() -> float:
	var low := 1e9
	var stack: Array = [structure]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is CollisionShape3D and n.shape != null and (n as CollisionShape3D).is_inside_tree():
			low = minf(low, (n as CollisionShape3D).global_position.y)
	return low if low < 1e8 else 0.0

func _level_index(y: float) -> int:
	var best := -1
	var bd := 1e9
	for i in levels.size():
		var d := absf(float(levels[i]) - y)
		if d < bd:
			bd = d
			best = i
	return best

func _build_nav() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nm.agent_radius = 0.3
	nm.region_min_size = 0.0
	nm.region_merge_size = 0.0
	nm.agent_height = 1.4
	nm.agent_max_climb = 0.4
	nm.agent_max_slope = 45.0
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationMeshGenerator.parse_source_geometry_data(nm, src, structure)
	NavigationMeshGenerator.bake_from_source_geometry_data(nm, src)
	var verts := nm.get_vertices()
	if verts.size() < 3 or nm.get_polygon_count() == 0:
		_event("nav_fail", "warn", "navmesh bake produced no polygons")
		return
	for i in nm.get_polygon_count():
		var idx := nm.get_polygon(i)
		for k in range(1, idx.size() - 1):
			_nav_polys.append([verts[idx[0]], verts[idx[k]], verts[idx[k + 1]]])
	_nav_region = NavigationRegion3D.new()
	_nav_region.navigation_mesh = nm
	structure.get_parent().add_child(_nav_region)
	nav_map = _nav_region.get_navigation_map()
	NavigationServer3D.map_force_update(nav_map)
	nav_ok = true

## A point known to lie on the baked navmesh (its first triangle): readiness test for the map sync.
func _probe_point() -> Vector3:
	var tri: Array = _nav_polys[0]
	return (tri[0] + tri[1] + tri[2]) / 3.0

func _spawn_player() -> void:
	player = PlayerScene.instantiate()
	player.first_person = true
	structure.get_parent().add_child(player)
	var a: Vector3 = anchors.get("spawn_entry", Vector3.ZERO)
	var space := structure.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.5, a + Vector3.DOWN * 4.0, 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		_event("spawn_no_floor", "bad", "no floor under spawn_entry %s" % str(a))
		spawn_pos = a + Vector3.UP * 0.1
	else:
		spawn_pos = hit.position + Vector3.UP * 0.05
	player.spawn_at(spawn_pos, rng.randf() * TAU)

func _compute_reach() -> void:
	if not nav_ok:
		return
	var from := NavigationServer3D.map_get_closest_point(nav_map, spawn_pos)
	for id in anchors:
		var a: Vector3 = anchors[id]
		var to := NavigationServer3D.map_get_closest_point(nav_map, a)
		var ok := absf(to.y - a.y) < 1.6 and Vector2(to.x - a.x, to.z - a.z).length() < 2.5
		if ok:
			var p := NavigationServer3D.map_get_path(nav_map, from, to, true)
			ok = p.size() > 0 and p[p.size() - 1].distance_to(to) < 0.8
		reach[id] = ok
		if not ok and persona == "tourist" and not _nav_fail_logged.has(id):
			_nav_fail_logged[id] = true
			_event("nav_fail", "warn", "anchor %s unreachable on navmesh from spawn" % id, a)

func _pick_tour() -> void:
	_tour = anchors.keys()
	_tour.erase("spawn_entry")
	for i in range(_tour.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = _tour[i]
		_tour[i] = _tour[j]
		_tour[j] = tmp

# ── events ───────────────────────────────────────────────────────────────────────────────

func _event(kind: String, severity: String, detail: String, at = null) -> void:
	if events.size() >= MAX_EVENTS:
		return
	var p: Vector3 = at if at is Vector3 else (player.global_position if is_instance_valid(player) else Vector3.ZERO)
	events.append({"t": snappedf(t, 0.01), "kind": kind, "severity": severity, "pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "detail": detail})

# ── tick ─────────────────────────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if not running:
		return
	var now := Time.get_ticks_usec()
	var step_ms := float(now - _last_tick_us) / 1000.0
	_last_tick_us = now
	t += delta
	frames += 1
	_record_step(step_ms)
	if not _watch(delta):
		return
	match persona:
		"chaos":
			_tick_chaos(delta)
		_:
			_tick_nav(delta)
	if t >= duration:
		_finish()

func _record_step(ms: float) -> void:
	_hist[mini(int(ms * 10.0), BINS - 1)] += 1
	_step_sum_ms += ms
	_step_max_ms = maxf(_step_max_ms, ms)
	if ms > SLOW_TICK_MS and frames > 5 and _slow_logged < 10:
		_slow_logged += 1
		_event("physics_slow", "warn", "tick took %.1f ms" % ms)

## Returns false when the player was just put back (the rest of this tick is skipped).
func _watch(delta: float) -> bool:
	var p := player.global_position
	if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)) or not (is_finite(player.velocity.x) and is_finite(player.velocity.y) and is_finite(player.velocity.z)):
		_event("nan", "bad", "player position/velocity not finite", _last_pos)
		_respawn("nan")
		return false
	if p.y < fall_y:
		if _near_rim(_last_ground):
			counters.edge_falls += 1
			_event("edge_fall", "warn", "walked off an open rim at (%.1f, %.1f, %.1f) and fell to y=%.1f" % [_last_ground.x, _last_ground.y, _last_ground.z, p.y], _last_ground)
		else:
			counters.fell += 1
			_event("fell", "bad", "fell through the interior to y=%.1f (< %.1f), last ground (%.1f, %.1f, %.1f)" % [p.y, fall_y, _last_ground.x, _last_ground.y, _last_ground.z], _last_ground)
		_respawn("fell")
		return false
	var step := p.distance_to(_last_pos)
	if _skip_tunnel > 0:
		_skip_tunnel -= 1
	elif step > TUNNEL_STEP:
		_event("tunnel", "bad", "moved %.2f m in one tick" % step, _last_pos)
	if _skip_tunnel == 0:
		counters.distance_m += Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length()
	_last_pos = p
	var on_floor := player.is_on_floor()
	if on_floor:
		_last_ground = p
		var li := _level_index(p.y)
		if absf(float(levels[li]) - p.y) <= 1.2:
			cells_seen[Vector3i(floori(p.x / CELL), floori(p.z / CELL), li)] = true
			levels_seen[li] = true
			if _last_level >= 0 and li != _last_level:
				counters.level_changes += 1
			_last_level = li
	for id in anchors:
		if not anchors_seen.has(id):
			var a: Vector3 = anchors[id]
			if Vector2(p.x - a.x, p.z - a.z).length() < 1.5 and absf(p.y - a.y) < 1.6:
				anchors_seen[id] = true
				anchor_first[id] = snappedf(t, 0.01)
	for id in anchors:
		if not _lap_seen.has(id):
			var a2: Vector3 = anchors[id]
			if Vector2(p.x - a2.x, p.z - a2.z).length() < 1.5 and absf(p.y - a2.y) < 1.6:
				_lap_seen[id] = true
	if not anchors.is_empty() and _lap_seen.size() == anchors.size() and clears.size() < MAX_CLEARS:
		_complete_lap()
		return false
	if t >= _next_track:
		_next_track = t + 1.0
		track.append([snappedf(t, 0.01), snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)])
		if track.size() > MAX_TRACK:
			var thin: Array = []
			for i in range(0, track.size(), 2):
				thin.append(track[i])
			track = thin
	if on_floor and t >= _next_safe:
		_next_safe = t + 1.0
		_safe.append(p + Vector3.UP * 0.05)
		if _safe.size() > 40:
			_safe.pop_front()
	if frames % 20 == 0:
		_check_embedded()
	if t >= _next_mem:
		_next_mem = t + 60.0
		_sample_mem()
	return true

func _check_embedded() -> void:
	var params := PhysicsTestMotionParameters3D.new()
	params.from = player.global_transform
	params.motion = Vector3.ZERO
	params.recovery_as_collision = true
	var res := PhysicsTestMotionResult3D.new()
	if PhysicsServer3D.body_test_motion(player.get_rid(), params, res):
		var depth := 0.0
		for i in res.get_collision_count():
			depth = maxf(depth, res.get_collision_depth(i))
		if depth > EMBED_DEPTH:
			_event("embedded", "warn", "overlapping a collider by %.2f m" % depth)

func _sample_mem() -> void:
	_mem.append({"t": snappedf(t, 0.1), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))})

# ── input ────────────────────────────────────────────────────────────────────────────────

func _walk_dir(dir: Vector3, sprint: bool) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.0001:
		_release()
		return
	flat = flat.normalized()
	player._yaw = atan2(-flat.x, -flat.z)
	_set_keys(Vector2(0, -1), sprint)

func _set_keys(axes: Vector2, sprint: bool) -> void:
	_key("move_up", axes.y < -0.1)
	_key("move_down", axes.y > 0.1)
	_key("move_left", axes.x < -0.1)
	_key("move_right", axes.x > 0.1)
	_key("rogue_sprint", sprint)

func _key(action: String, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)

func _release() -> void:
	_set_keys(Vector2.ZERO, false)

func _jump() -> void:
	counters.jumps += 1
	player.request_jump()

# ── laps (clears) ────────────────────────────────────────────────────────────────────────

func _complete_lap() -> void:
	var lap_respawns: int = counters.respawns - _lap_respawns0
	clears.append({"t": snappedf(t, 0.01), "duration": snappedf(t - _lap_start, 0.01),
		"distance_m": snappedf(counters.distance_m - _lap_dist0, 0.1), "respawns": lap_respawns, "clean": lap_respawns == 0})
	if clears.size() == 1:
		_event("clear", "info", "first clear: every anchor touched in %.1f game s" % (t - _lap_start))
	# Start the next lap from the entrance, as a new player would.
	_release()
	player.spawn_at(spawn_pos, rng.randf() * TAU)
	_last_pos = spawn_pos
	_skip_tunnel = 3
	_has_goal = false
	_path = PackedVector3Array()
	_prog_pos = spawn_pos
	_prog_t = t
	_stuck_stage = 0
	_lap_seen = {}
	_lap_start = t
	_lap_dist0 = counters.distance_m
	_lap_respawns0 = counters.respawns
	_pick_tour()

# ── respawn ──────────────────────────────────────────────────────────────────────────────

func _respawn(why: String) -> void:
	counters.respawns += 1
	var to := spawn_pos
	if not _safe.is_empty():
		to = _safe[maxi(0, _safe.size() - 1 - rng.randi_range(2, 6))] if _safe.size() > 6 else _safe[0]
	if why == "nan" or why == "fell" or why == "trapped":
		to = _safe[0] if not _safe.is_empty() else spawn_pos
	_event("respawn", "info", "put back after %s" % why, to)
	_release()
	player.spawn_at(to, rng.randf() * TAU)
	_last_pos = to
	_skip_tunnel = 3
	_has_goal = false
	_path = PackedVector3Array()
	_prog_pos = to
	_prog_t = t
	_stuck_stage = 0
	_trap_acc = 0.0
	_trap_dist = 0.0
	_trap_wanted = 0.0

# ── navigation personas ──────────────────────────────────────────────────────────────────

func _tick_nav(delta: float) -> void:
	if _pause > 0.0:
		_pause -= delta
		_release()
		return
	if _recover > 0.0:
		_recover -= delta
		_walk_dir(Vector3(_recover_dir, 0.0, -_recover_dir).rotated(Vector3.UP, player._yaw), false)
		if int(_recover * 6.0) % 3 == 0:
			_jump()
		return
	if not _has_goal:
		if not _new_goal():
			_chaos_fallback(delta)
			return
	var p := player.global_position
	if t > _goal_deadline:
		counters.goals_failed += 1
		_event("goal_timeout", "warn", "goal %s not reached in time" % (_goal_anchor if _goal_anchor != "" else str(_goal)), _goal)
		_has_goal = false
		return
	var flat_goal := Vector2(_goal.x - p.x, _goal.z - p.z).length()
	if flat_goal < 0.6 and absf(_goal.y - p.y) < 1.4:
		counters.goals_reached += 1
		_has_goal = false
		if rng.randf() < 0.35:
			_pause = rng.randf_range(0.5, 3.0)
		return
	while _wp < _path.size() - 1 and Vector2(_path[_wp].x - p.x, _path[_wp].z - p.z).length() < 0.45:
		_wp += 1
	var target := _path[_wp] if _wp < _path.size() else _goal
	if Vector2(target.x - p.x, target.z - p.z).length() > 3.5 and _replans < 3 and _off_path(p):
		_replans += 1
		_plan(p, _goal)
		return
	_walk_dir(target - p, _sprint)
	if persona == "wanderer" and rng.randf() < 0.3 * delta:
		_jump()
	_watch_progress(p)

func _off_path(p: Vector3) -> bool:
	var best := 1e9
	for q in _path:
		best = minf(best, Vector2(q.x - p.x, q.z - p.z).length())
	return best > 2.0

func _watch_progress(p: Vector3) -> void:
	if t - _prog_t < STUCK_WINDOW:
		return
	var moved := p.distance_to(_prog_pos)
	_prog_pos = p
	_prog_t = t
	if moved >= STUCK_MIN_MOVE:
		_stuck_stage = 0
		return
	counters.stuck += 1
	_stuck_stage += 1
	_stuck_spots.append(p)
	if _stuck_spots.size() > 6:
		_stuck_spots.pop_front()
	var same := 0
	for s in _stuck_spots:
		if s.distance_to(p) < 3.0:
			same += 1
	if _stuck_stage == 1:
		_event("stuck", "warn", "no progress for %.0f s (moved %.2f m)" % [STUCK_WINDOW, moved])
		_recover = 1.2
		_recover_dir = 1.0 if rng.randf() < 0.5 else -1.0
	elif _stuck_stage == 2:
		_event("stuck", "warn", "still no progress after sidestep/jump; replanning", p)
		_has_goal = false
	if same >= 4 or _stuck_stage >= 4:
		_event("stuck", "bad", "trapped: %d stalls within 3 m" % same)
		_stuck_spots.clear()
		_respawn("trapped")

func _new_goal() -> bool:
	var p := player.global_position
	_goal_anchor = ""
	var to := Vector3.ZERO
	while persona == "tourist" and not _tour.is_empty() and _lap_seen.has(_tour[0]):
		_tour.pop_front()
	if persona == "tourist" and not _tour.is_empty():
		_goal_anchor = _tour.pop_front()
		to = anchors[_goal_anchor]
	elif nav_ok and not _nav_polys.is_empty():
		var tri: Array = _nav_polys[rng.randi_range(0, _nav_polys.size() - 1)]
		var a: Vector3 = tri[0]
		var b: Vector3 = tri[1]
		var c: Vector3 = tri[2]
		var r1 := sqrt(rng.randf())
		var r2 := rng.randf()
		to = a * (1.0 - r1) + b * (r1 * (1.0 - r2)) + c * (r1 * r2)
	else:
		return false
	_sprint = rng.randf() < 0.4
	_replans = 0
	if not nav_ok:
		return false
	if not _plan(p, to):
		if _goal_anchor != "":
			_event("nav_fail", "warn", "no path to anchor %s" % _goal_anchor, to)
			counters.goals_failed += 1
		return _new_goal_retry()
	return true

func _new_goal_retry() -> bool:
	# One more random goal so a single unreachable pick does not stall the walker.
	if _nav_polys.is_empty():
		return false
	var tri: Array = _nav_polys[rng.randi_range(0, _nav_polys.size() - 1)]
	var to: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
	_goal_anchor = ""
	return _plan(player.global_position, to)

func _plan(from: Vector3, to: Vector3) -> bool:
	var f := NavigationServer3D.map_get_closest_point(nav_map, from)
	var g := NavigationServer3D.map_get_closest_point(nav_map, to)
	var path := NavigationServer3D.map_get_path(nav_map, f, g, true)
	if path.size() < 2 or path[path.size() - 1].distance_to(g) > 0.8:
		return false
	_path = path
	_wp = 1
	_goal = g
	var plen := 0.0
	for i in range(1, path.size()):
		plen += path[i - 1].distance_to(path[i])
	_goal_deadline = t + plen / (WALK * 0.55) + 15.0
	_has_goal = true
	_prog_pos = from
	_prog_t = t
	return true

## No navmesh (or no goal): behave like chaos so the run still stresses the physics.
func _chaos_fallback(delta: float) -> void:
	_tick_chaos(delta)

# ── chaos persona ────────────────────────────────────────────────────────────────────────

func _tick_chaos(delta: float) -> void:
	var p := player.global_position
	_chaos_t -= delta
	if _chaos_t <= 0.0:
		_chaos_t = rng.randf_range(0.25, 1.6)
		var r := rng.randf()
		_chaos_sprint = rng.randf() < 0.5
		_chaos_axes = [Vector2(0, -1), Vector2(0, -1), Vector2(0, -1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)][rng.randi_range(0, 7)]
		if r < 0.1:
			_chaos_mode = "idle"
		elif r < 0.4:
			_chaos_mode = "wall"
			_chaos_yaw = _nearest_wall_yaw(p)
		else:
			_chaos_mode = "free"
			_chaos_yaw = rng.randf() * TAU
	if _chaos_mode == "idle":
		_release()
	else:
		player._yaw = _chaos_yaw
		_set_keys(_chaos_axes, _chaos_sprint)
	if rng.randf() < 1.2 * delta:
		_jump()
		if rng.randf() < 0.3:
			_chaos_t = minf(_chaos_t, 0.2)
	# Trap detection: a long window of wanting to move while hardly moving at all.
	_trap_acc += delta
	if _prev_flat != Vector2.INF:
		_trap_dist += Vector2(p.x - _prev_flat.x, p.z - _prev_flat.y).length()
	_prev_flat = Vector2(p.x, p.z)
	if _chaos_mode != "idle":
		_trap_wanted += delta
	if _trap_acc >= 30.0:
		if _trap_wanted > 24.0 and _trap_dist < 1.5:
			counters.stuck += 1
			_event("stuck", "bad", "trapped: moved %.2f m in 30 s of pushing" % _trap_dist)
			_respawn("trapped")
		_trap_acc = 0.0
		_trap_dist = 0.0
		_trap_wanted = 0.0

var _prev_flat := Vector2.INF

func _nearest_wall_yaw(p: Vector3) -> float:
	var space := player.get_world_3d().direct_space_state
	var best_d := 1e9
	var best_yaw := rng.randf() * TAU
	for i in 8:
		var ang := float(i) / 8.0 * TAU + rng.randf() * 0.2
		var dir := Vector3(-sin(ang), 0.0, -cos(ang))
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.UP * 0.8 + dir * 4.0, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var d: float = p.distance_to(hit.position)
			if d < best_d:
				best_d = d
				best_yaw = ang
	return best_yaw

# ── finish / report ──────────────────────────────────────────────────────────────────────

func _finish() -> void:
	running = false
	partial = false
	_release()
	_sample_mem()
	if _mem.size() >= 3:
		var a: Dictionary = _mem[1]      # [0] is taken before the first frame; [1] is after one minute of settling
		var b: Dictionary = _mem[_mem.size() - 1]
		if int(b.objects) - int(a.objects) > maxi(2000, int(a.objects) / 4) or float(b.mem_mb) - float(a.mem_mb) > maxf(64.0, float(a.mem_mb) * 0.5):
			_event("leak", "warn", "objects %d -> %d, static memory %.1f -> %.1f MB over %.0f s" % [a.objects, b.objects, a.mem_mb, b.mem_mb, float(b.t) - float(a.t)])
	finished.emit()

func verdict() -> String:
	var worst := "ok"
	for e in events:
		if e.severity != "bad":
			continue
		match e.kind:
			"nan":
				return "nan"
			"fell":
				worst = "fell" if worst != "nan" else worst
			"stuck", "tunnel", "spawn_no_floor":
				if worst == "ok":
					worst = "stuck" if e.kind == "stuck" else "error"
	return worst

func _anchor_pos_json() -> Dictionary:
	var out := {}
	for id in anchors:
		var a: Vector3 = anchors[id]
		out[id] = [snappedf(a.x, 0.01), snappedf(a.y, 0.01), snappedf(a.z, 0.01)]
	return out

func report() -> Dictionary:
	var p99 := 0.0
	var acc := 0
	var target := int(ceil(float(maxi(frames, 1)) * 0.99))
	for i in BINS:
		acc += _hist[i]
		if acc >= target:
			p99 = float(i + 1) / 10.0
			break
	var anchor_ids: Array = anchors.keys()
	anchor_ids.sort()
	var seen_ids: Array = anchors_seen.keys()
	seen_ids.sort()
	var seen_levels: Array = levels_seen.keys().map(func(i): return float(levels[i]))
	seen_levels.sort()
	return {
		"game_seconds": snappedf(t, 0.01), "frames": frames, "partial": partial,
		"verdict": verdict(), "events": events, "counters": {
			"goals_reached": counters.goals_reached, "goals_failed": counters.goals_failed, "stuck": counters.stuck,
			"fell": counters.fell, "edge_falls": counters.edge_falls, "respawns": counters.respawns, "jumps": counters.jumps,
			"distance_m": snappedf(counters.distance_m, 0.1), "level_changes": counters.level_changes},
		"coverage": {"cells_visited": cells_seen.size(), "cells_total": cells_total.size(),
			"levels_visited": seen_levels, "levels_total": levels, "anchors_visited": seen_ids, "anchors_total": anchor_ids},
		"clears": clears, "anchor_first": anchor_first,
		"reach": reach, "anchor_pos": _anchor_pos_json(), "nav_ok": nav_ok, "nav_polys": _nav_polys.size(),
		"perf": {"step_ms_avg": snappedf(_step_sum_ms / maxf(1.0, float(frames)), 0.001), "step_ms_p99": p99,
			"step_ms_max": snappedf(_step_max_ms, 0.01), "load_s": snappedf(load_s, 0.01), "mem": _mem},
		"track": track}
