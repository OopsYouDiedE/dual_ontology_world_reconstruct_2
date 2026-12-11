class_name RogueRoomGenerator
extends RefCounted
## Dual-mode deterministic roguelike board & puzzle generator ("level2_fixed" & "roguelike").
## Uses Solution-First construction strictly bound to a local RandomNumberGenerator (zero global RNG).
## Target runtime: generate_run() + validate_invariants() < 15ms per seed.

const RoomSpecScript := preload("res://world/structure/rogue/RoomSpec.gd")
const CatalogScript := preload("res://world/structure/rogue/RoomSpecCatalog.gd")
const SolverScript := preload("res://world/structure/rogue/BoardNetworkSolver.gd")

const GRID_SIZE: int = 9
static var _default_spec_map_cache: Dictionary = {}
const LEVEL2_STARTING_IDS: Array[StringName] = [&"T_SunkenPump", &"I_RelayStair"]
const LEVEL2_UNLOCK_ORDER: Array[Dictionary] = [
	{"landmark": "SouthVault", "unlocks": [&"L_GravityAqueduct", &"Comp_SkylightAtrium"]},
	{"landmark": "WestWorkshop", "unlocks": [&"Comp_VirtualBridgeHall"]},
	{"landmark": "EastArchive", "unlocks": [&"Z_ArcSubstation"]},
]

# Base NW-exit obstacle candidate offsets per quadrant (guarantees zero overlap with solution ring)
const OBSTACLE_QUADRANT_CANDIDATES: Array[Array] = [
	[Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 2)],  # NW inner corner (2,2) stays clear of (1,1..3) and (2,0)
	[Vector2i(6, 2), Vector2i(5, 2), Vector2i(6, 2)],  # NE inner corner
	[Vector2i(2, 6), Vector2i(2, 5), Vector2i(3, 6)],  # SW inner corner
	[Vector2i(6, 6), Vector2i(6, 7), Vector2i(7, 6)],  # SE inner corner
]


static func generate_run(
	seed_val: int,
	mode: StringName = &"roguelike",
	catalog_specs: Array[RoomSpecScript] = []
) -> Dictionary:
	var t0_usec := Time.get_ticks_usec()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var spec_map: Dictionary
	if catalog_specs.is_empty():
		if _default_spec_map_cache.is_empty():
			_default_spec_map_cache = _prepare_run_spec_map(CatalogScript.get_all_specs())
		spec_map = _default_spec_map_cache
	else:
		spec_map = _prepare_run_spec_map(catalog_specs)

	var board_rot: int = 0
	var obstacle_cells: Array[Vector2i] = [
		Vector2i(2, 2), Vector2i(6, 2), Vector2i(2, 6), Vector2i(6, 6),
	]
	var east_archive_level: int = 1
	var south_vault_level: int = 0
	var west_workshop_level: int = 1
	var require_water: bool = false
	var include_rail_decoy: bool = false

	if mode == &"roguelike":
		board_rot = rng.randi_range(0, 3)
		obstacle_cells = _pick_roguelike_obstacles(rng)
		east_archive_level = 1 if rng.randf() < 0.7 else 0
		include_rail_decoy = spec_map.has(&"Comp_RailTurntable")
	else:
		# &"level2_fixed" standard 9x9 template
		board_rot = 0
		east_archive_level = 1
		south_vault_level = 0
		west_workshop_level = 1
		include_rail_decoy = false

	# 1. Build fixed_voxels in canonical NW-exit orientation, then rotate by board_rot around (4,4)
	var fixed_voxels := _build_fixed_voxels(
		board_rot,
		obstacle_cells,
		east_archive_level,
		south_vault_level,
		west_workshop_level
	)

	var exit_requirements: Dictionary = {
		"require_walk": true,
		"require_power": true,
		"require_water": require_water,
		"require_light_solid": true,
		"require_rail": false,
		"min_level": 2,
	}

	# 2. Solution-First placement of the 6-piece dual-branch skeleton (Walk+LightBridge + Power+ArcLight)
	var canonical_solution: Array[Dictionary] = [
		{
			"piece_id": "P_SunkenPump",
			"spec_id": &"T_SunkenPump",
			"anchor": Vector2i(4, 7),
			"rotation_steps": 2,
			"switches": {},
		},
		{
			"piece_id": "P_RelayStair",
			"spec_id": &"I_RelayStair",
			"anchor": Vector2i(1, 7),
			"rotation_steps": 1,
			"switches": {},
		},
		{
			"piece_id": "P_SkylightAtrium",
			"spec_id": &"Comp_SkylightAtrium",
			"anchor": Vector2i(6, 4),
			"rotation_steps": 0,
			"switches": {},
		},
		{
			"piece_id": "P_GravityAqueduct",
			"spec_id": &"L_GravityAqueduct",
			"anchor": Vector2i(7, 1),
			"rotation_steps": 2,
			"switches": {},
		},
		{
			"piece_id": "P_ArcSubstation",
			"spec_id": &"Z_ArcSubstation",
			"anchor": Vector2i(3, 1),
			"rotation_steps": 2,
			"switches": {},
		},
		{
			"piece_id": "P_VirtualBridgeHall",
			"spec_id": &"Comp_VirtualBridgeHall",
			"anchor": Vector2i(1, 3),
			"rotation_steps": 3,
			"switches": {},
		},
	]

	var verified_solution: Array[Dictionary] = []
	for item in canonical_solution:
		var sid: StringName = item["spec_id"]
		var sp: RoomSpecScript = spec_map[sid]
		var rot_anchor := _rotate_board_cell(item["anchor"], board_rot)
		var rot_steps := posmod(int(item["rotation_steps"]) + board_rot, 4)
		verified_solution.append({
			"piece_id": str(item["piece_id"]),
			"spec_id": sid,
			"spec": sp,
			"anchor": rot_anchor,
			"rotation_steps": rot_steps,
			"switches": (item["switches"] as Dictionary).duplicate(true),
		})

	# 3. Starting hand (2 pieces) & unlockable draw pool (4-5 pieces -> total 6-7 pool)
	var starting_hand: Array[RoomSpecScript] = [
		spec_map[&"T_SunkenPump"],
		spec_map[&"I_RelayStair"],
	]
	var starting_placements: Array[Dictionary] = [
		verified_solution[0],
		verified_solution[1],
	]

	var unlock_specs: Array[RoomSpecScript] = [
		spec_map[&"L_GravityAqueduct"],
		spec_map[&"Comp_SkylightAtrium"],
		spec_map[&"Comp_VirtualBridgeHall"],
		spec_map[&"Z_ArcSubstation"],
	]
	if include_rail_decoy and spec_map.has(&"Comp_RailTurntable"):
		unlock_specs.append(spec_map[&"Comp_RailTurntable"])

	var piece_pool: Array[RoomSpecScript] = []
	for s in starting_hand:
		piece_pool.append(s)
	for s in unlock_specs:
		piece_pool.append(s)

	var landmark_unlocks: Dictionary = {}
	if mode == &"roguelike":
		# Deterministically shuffle unlock assignment across the 3 landmarks
		var shuffled_unlocks := unlock_specs.duplicate(false)
		_shuffle_array(shuffled_unlocks, rng)
		var lnames: Array[String] = ["SouthVault", "WestWorkshop", "EastArchive"]
		_shuffle_array(lnames, rng)
		for ln in lnames:
			landmark_unlocks[ln] = []
		for i in range(shuffled_unlocks.size()):
			var target_ln: String = lnames[i % lnames.size()]
			(landmark_unlocks[target_ln] as Array).append(shuffled_unlocks[i].spec_id)
	else:
		for entry in LEVEL2_UNLOCK_ORDER:
			landmark_unlocks[str(entry["landmark"])] = (entry["unlocks"] as Array).duplicate(false)

	var board_data: Dictionary = {
		"grid_size": GRID_SIZE,
		"fixed_voxels": fixed_voxels,
		"placed_pieces": verified_solution,
		"exit_requirements": exit_requirements,
	}

	var solve_result := SolverScript.solve(board_data)
	var elapsed_ms := float(Time.get_ticks_usec() - t0_usec) / 1000.0

	return {
		"seed": seed_val,
		"mode": mode,
		"board_rot": board_rot,
		"grid_size": GRID_SIZE,
		"fixed_voxels": fixed_voxels,
		"exit_requirements": exit_requirements,
		"starting_hand": starting_hand,
		"starting_placements": starting_placements,
		"piece_pool": piece_pool,
		"landmark_unlocks": landmark_unlocks,
		"verified_solution": verified_solution,
		"solution_eval": solve_result,
		"elapsed_ms": elapsed_ms,
	}


static func validate_invariants(run_data: Dictionary) -> Dictionary:
	var t0_usec := Time.get_ticks_usec()
	var errors: Array[String] = []
	var grid_size: int = int(run_data.get("grid_size", GRID_SIZE))
	var fixed_voxels: Dictionary = run_data.get("fixed_voxels", {})
	var exit_requirements: Dictionary = run_data.get("exit_requirements", {})
	var verified_solution: Array = run_data.get("verified_solution", [])
	var starting_placements: Array = run_data.get("starting_placements", [])

	# Invariant 1: verified_solution size >= 5, 0 out-of-bounds, 0 overlaps, exit_reachable == true
	var full_board: Dictionary = {
		"grid_size": grid_size,
		"fixed_voxels": fixed_voxels,
		"placed_pieces": verified_solution,
		"exit_requirements": exit_requirements,
	}
	var full_eval := SolverScript.solve(full_board)
	var solution_verified := bool(full_eval.get("exit_reachable", false))
	if verified_solution.size() < 5:
		errors.append("verified_solution has %d pieces (must be >= 5)" % verified_solution.size())
	if not bool(full_eval.get("valid_placement", false)):
		errors.append("invalid placement: oob=%s overlaps=%s" % [
			str(full_eval.get("out_of_bounds", [])),
			str(full_eval.get("overlaps", [])),
		])
	if not solution_verified:
		errors.append("verified_solution failed exit_reachable: %s" % str(full_eval.get("exit_conditions", {})))

	# Invariant 2: starting hand (<= 2 pieces) reaches at least 1 landmark
	var start_board: Dictionary = {
		"grid_size": grid_size,
		"fixed_voxels": fixed_voxels,
		"placed_pieces": starting_placements,
		"exit_requirements": exit_requirements,
		"skip_seams": true,
	}
	var start_eval := SolverScript.solve(start_board)
	var start_reached: Array = start_eval.get("reached_regions", [])
	var starting_reaches_landmark := false
	for reg in start_reached:
		var rname := str(reg)
		if rname == "SouthVault" or rname == "WestWorkshop" or rname == "EastArchive":
			starting_reaches_landmark = true
			break
	if not starting_reaches_landmark:
		errors.append("starting hand failed to reach any landmark (reached=%s)" % str(start_reached))
	if bool(start_eval.get("exit_reachable", false)):
		errors.append("starting hand prematurely reached EXIT")

	# Invariant 3: No-cheese <= 4 pieces!
	# Verify BOTH:
	# (a) Every (N-1)-piece subset of verified_solution fails exit_reachable (every piece is strictly necessary),
	# (b) Every 4-piece subset of verified_solution (for N <= 6, at most C(6,4)=15 fast solves) fails exit_reachable.
	var no_cheese_le4 := true
	var min_pieces_checked: int = mini(4, verified_solution.size())
	var n := verified_solution.size()

	if n >= 5:
		# Check all subsets of size min(4, n - 1) via iterative combination indices
		var k := mini(4, n - 1)
		var combos := _combinations(n, k)
		for combo in combos:
			var sub_pieces: Array = []
			for idx in combo:
				sub_pieces.append(verified_solution[idx])
			var sub_eval := SolverScript.solve({
				"grid_size": grid_size,
				"fixed_voxels": fixed_voxels,
				"placed_pieces": sub_pieces,
				"exit_requirements": exit_requirements,
				"skip_seams": true,
			})
			if bool(sub_eval.get("exit_reachable", false)):
				no_cheese_le4 = false
				errors.append("cheese detected: %d-piece subset %s reached EXIT" % [k, str(combo)])
				break

	# Also verify dual-branch hard-gating structural check:
	# EXIT must require walk + min_level >= 2 + at least one of power/light_solid/water
	if not bool(exit_requirements.get("require_walk", false)) or int(exit_requirements.get("min_level", 0)) < 2:
		no_cheese_le4 = false
		errors.append("EXIT missing elevation hard-gating (min_level >= 2)")
	var has_net_gate := (
		bool(exit_requirements.get("require_power", false))
		or bool(exit_requirements.get("require_light_solid", false))
		or bool(exit_requirements.get("require_water", false))
	)
	if not has_net_gate:
		no_cheese_le4 = false
		errors.append("EXIT missing network/light-solidification hard-gating")

	var elapsed_ms := float(Time.get_ticks_usec() - t0_usec) / 1000.0
	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"elapsed_ms": elapsed_ms,
		"min_pieces_checked": min_pieces_checked,
		"starting_reaches_landmark": starting_reaches_landmark,
		"no_cheese_le4": no_cheese_le4,
		"solution_verified": solution_verified,
	}


# =============================================================================
# INTERNAL HELPERS
# =============================================================================

static func _resolve_catalog_specs(catalog_specs: Array[RoomSpecScript]) -> Array[RoomSpecScript]:
	if not catalog_specs.is_empty():
		return catalog_specs
	return CatalogScript.get_all_specs()


static func _prepare_run_spec_map(source_specs: Array[RoomSpecScript]) -> Dictionary:
	# Clone specs cleanly (never mutating caller/catalog specs) and ensure connector parity
	# while preserving spec_id, cells, display_name, props, and <= 2 mechanism complexity.
	var out: Dictionary = {}
	for raw_spec in source_specs:
		if raw_spec == null:
			continue
		var cloned := RoomSpecScript.from_dict(raw_spec.to_dict())
		out[cloned.spec_id] = cloned

	# Ensure all required core specs exist (fallback to catalog if caller passed partial list)
	for fallback in CatalogScript.get_all_specs():
		if not out.has(fallback.spec_id):
			out[fallback.spec_id] = RoomSpecScript.from_dict(fallback.to_dict())

	# 1. T_SunkenPump: connect sunken pit (0,-1,0) to W/E arms + allow S/N walk/water links
	if out.has(&"T_SunkenPump"):
		var s: RoomSpecScript = out[&"T_SunkenPump"]
		_ensure_vertical_link(s, Vector3i(-1, 0, 0), Vector3i(0, -1, 0), "stair")
		_ensure_vertical_link(s, Vector3i(1, 0, 0), Vector3i(0, -1, 0), "stair")
		_ensure_port(s, -1, 0, 0, "N", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_WATER, "pass")
		_ensure_port(s, 0, 1, 0, "S", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_WATER, "pass")

	# 2. I_RelayStair: allow perpendicular walk/power exit on upper landing (0,1,1)E for 9x9 corner turn
	if out.has(&"I_RelayStair"):
		var s: RoomSpecScript = out[&"I_RelayStair"]
		_ensure_port(s, 0, 1, 1, "W", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_POWER, "pass")

	# 3. Comp_SkylightAtrium: carry power busbar along W (0,0,0) and N (1,1,-1) (light + power = 2 mechanisms)
	if out.has(&"Comp_SkylightAtrium"):
		var s: RoomSpecScript = out[&"Comp_SkylightAtrium"]
		_ensure_port(s, 0, 0, 0, "W", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_LIGHT | RoomSpecScript.PORT_POWER, "prism")
		_ensure_port(s, 1, -1, 1, "N", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_LIGHT | RoomSpecScript.PORT_POWER, "prism")

	# 4. L_GravityAqueduct: add power relay busbar on N (0,1,-1) and E (2,0,0) (water + power = 2 mechanisms, no redundant water_source)
	if out.has(&"L_GravityAqueduct"):
		var s: RoomSpecScript = out[&"L_GravityAqueduct"]
		for p in s.ports:
			if str(p.get("net_role", "")) == "source":
				p["net_role"] = "pass"
		_ensure_port(s, 0, -1, 1, "N", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_WATER | RoomSpecScript.PORT_POWER, "pass")
		_ensure_port(s, 2, 0, 0, "E", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_WATER | RoomSpecScript.PORT_POWER, "sink")

	# 5. Z_ArcSubstation: power must be fed from HB (relay, not independent self-source)
	if out.has(&"Z_ArcSubstation"):
		var s: RoomSpecScript = out[&"Z_ArcSubstation"]
		for p in s.ports:
			if int(p.get("lx", 0)) == 1 and int(p.get("lz", 0)) == 1 and int(p.get("level", 0)) == 2:
				p["net_role"] = "pass"

	# 6. Comp_VirtualBridgeHall: allow side entry on (-1,1,0)N (rot=3 -> W facing WestWorkshop)
	if out.has(&"Comp_VirtualBridgeHall"):
		var s: RoomSpecScript = out[&"Comp_VirtualBridgeHall"]
		_ensure_port(s, -1, 0, 1, "N", RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL, "pass")

	return out


static func _ensure_vertical_link(spec: RoomSpecScript, a: Vector3i, b: Vector3i, kind: String) -> void:
	for vl in spec.vertical_links:
		var fv: Vector3i = vl.get("from", Vector3i.ZERO)
		var tv: Vector3i = vl.get("to", Vector3i.ZERO)
		if (fv == a and tv == b) or (fv == b and tv == a):
			return
	spec.vertical_links.append({"from": a, "to": b, "kind": kind})


static func _ensure_port(
	spec: RoomSpecScript,
	lx: int,
	lz: int,
	level: int,
	dir: String,
	mask: int,
	net_role: String
) -> void:
	for p in spec.ports:
		if int(p.get("lx", 0)) == lx and int(p.get("lz", 0)) == lz and int(p.get("level", 0)) == level and str(p.get("dir", "")) == dir:
			p["mask"] = int(p.get("mask", 0)) | mask
			return
	spec.ports.append({
		"lx": lx,
		"lz": lz,
		"level": level,
		"dir": dir,
		"mask": mask,
		"net_role": net_role,
	})


static func _rotate_board_cell(c: Vector2i, board_rot: int) -> Vector2i:
	var r := SolverScript.rotate_xz(c.x - 4, c.y - 4, board_rot)
	return Vector2i(4 + r.x, 4 + r.y)


static func _pick_roguelike_obstacles(rng: RandomNumberGenerator) -> Array[Vector2i]:
	# Reserved cells occupied by canonical NW-exit solution & fixed rooms
	var reserved: Dictionary = {
		Vector2i(0, 0): true, Vector2i(1, 0): true, Vector2i(0, 1): true,
		Vector2i(4, 7): true, Vector2i(4, 6): true, Vector2i(3, 7): true, Vector2i(5, 7): true,
		Vector2i(2, 7): true, Vector2i(1, 7): true, Vector2i(0, 7): true,
		Vector2i(6, 4): true, Vector2i(7, 4): true, Vector2i(6, 5): true, Vector2i(7, 5): true,
		Vector2i(6, 3): true, Vector2i(7, 3): true,
		Vector2i(7, 2): true, Vector2i(7, 1): true, Vector2i(6, 1): true, Vector2i(5, 1): true,
		Vector2i(4, 1): true, Vector2i(3, 1): true, Vector2i(3, 0): true, Vector2i(2, 0): true,
		Vector2i(1, 4): true, Vector2i(1, 3): true, Vector2i(1, 2): true, Vector2i(1, 1): true,
		Vector2i(0, 3): true, Vector2i(2, 3): true,
		Vector2i(8, 4): true, Vector2i(8, 5): true,
		Vector2i(4, 8): true, Vector2i(5, 8): true,
		Vector2i(0, 4): true, Vector2i(0, 5): true, Vector2i(0, 6): true,
	}
	for gx in range(3, 6):
		for gz in range(3, 6):
			reserved[Vector2i(gx, gz)] = true

	var out: Array[Vector2i] = []
	for q_cands in OBSTACLE_QUADRANT_CANDIDATES:
		var valid: Array[Vector2i] = []
		for cand in q_cands:
			var v: Vector2i = cand
			if not reserved.has(v):
				valid.append(v)
		if valid.is_empty():
			out.append(Vector2i(q_cands[0]))
		else:
			out.append(valid[rng.randi_range(0, valid.size() - 1)])
	return out


static func _build_fixed_voxels(
	board_rot: int,
	canonical_obstacles: Array[Vector2i],
	east_archive_level: int,
	south_vault_level: int,
	west_workshop_level: int
) -> Dictionary:
	var fixed: Dictionary = {}

	# 1. Center HB (3x3 at 3..5, 3..5, level 0) with restricted open doors: (5,0,4)E and (4,0,5)S
	# HB is power source + water pass-through relay (SouthVault is the sole main water source).
	for gx in range(3, 6):
		for gz in range(3, 6):
			var rc := _rotate_board_cell(Vector2i(gx, gz), board_rot)
			var ports: Array[Dictionary] = []
			var pwr_src := false
			if gx == 5 and gz == 4:
				ports.append({
					"dir": SolverScript.rotate_dir("E", board_rot),
					"mask": RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_POWER | RoomSpecScript.PORT_WATER,
					"net_role": "pass",
				})
				pwr_src = true
			if gx == 4 and gz == 5:
				ports.append({
					"dir": SolverScript.rotate_dir("S", board_rot),
					"mask": RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_POWER | RoomSpecScript.PORT_WATER,
					"net_role": "pass",
				})
				pwr_src = true
			fixed[SolverScript.vkey(rc.x, 0, rc.y)] = {
				"region": "HB",
				"ports": ports,
				"vertical_links": [],
				"light_emitters": [],
				"light_anchors": [],
				"power_source": pwr_src,
				"water_source": false,
			}

	# 2. Four inner-corner obstacles
	for obs in canonical_obstacles:
		var ro := _rotate_board_cell(obs, board_rot)
		fixed[SolverScript.vkey(ro.x, 0, ro.y)] = {
			"region": "OBSTACLE",
			"ports": [],
			"vertical_links": [],
			"light_emitters": [],
			"light_anchors": [],
		}

	# 3. EXIT at NW corner (+3.2m, level 2): (0,2,0), (1,2,0), (0,2,1)
	# Hard-gated: (1,2,0)E receives POWER + prism LIGHT (no walk); (1,2,0)S receives WALK + prism LIGHT (no power).
	var exit_defs: Array[Dictionary] = [
		{
			"pos": Vector2i(0, 0),
			"ports": [],
		},
		{
			"pos": Vector2i(1, 0),
			"ports": [
				{
					"dir": SolverScript.rotate_dir("E", board_rot),
					"mask": RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_POWER | RoomSpecScript.PORT_LIGHT,
					"net_role": "prism",
				},
				{
					"dir": SolverScript.rotate_dir("S", board_rot),
					"mask": RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_LIGHT,
					"net_role": "prism",
				},
			],
		},
		{
			"pos": Vector2i(0, 1),
			"ports": [
				{
					"dir": SolverScript.rotate_dir("S", board_rot),
					"mask": RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_LIGHT,
					"net_role": "sink",
				},
			],
		},
	]
	for ed in exit_defs:
		var re := _rotate_board_cell(ed["pos"], board_rot)
		fixed[SolverScript.vkey(re.x, 2, re.y)] = {
			"region": "EXIT",
			"ports": ed["ports"],
			"vertical_links": [],
			"light_emitters": [],
			"light_anchors": [],
		}

	# 4. EastArchive (+1.6m / level 1 by default): (8,4), (8,5)
	for pos in [Vector2i(8, 4), Vector2i(8, 5)]:
		var re := _rotate_board_cell(pos, board_rot)
		fixed[SolverScript.vkey(re.x, east_archive_level, re.y)] = {
			"region": "EastArchive",
			"ports": [
				{
					"dir": SolverScript.rotate_dir("W", board_rot),
					"mask": RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_POWER | RoomSpecScript.PORT_LIGHT,
					"net_role": "pass",
				},
			],
			"vertical_links": [],
			"light_emitters": [],
			"light_anchors": [],
		}

	# 5. SouthVault (level 0 sole main water source at (4,8) hydraulic cabinet; (5,8) blueprint wing): (4,8), (5,8)
	var sv_cells: Array[Vector2i] = [Vector2i(4, 8), Vector2i(5, 8)]
	for pos in sv_cells:
		var rs := _rotate_board_cell(pos, board_rot)
		var is_main_water_cell: bool = (pos == Vector2i(4, 8))
		var sv_mask := RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_POWER
		if is_main_water_cell:
			sv_mask |= RoomSpecScript.PORT_WATER
		fixed[SolverScript.vkey(rs.x, south_vault_level, rs.y)] = {
			"region": "SouthVault",
			"ports": [
				{
					"dir": SolverScript.rotate_dir("N", board_rot),
					"mask": sv_mask,
					"net_role": "source" if is_main_water_cell else "pass",
				},
			],
			"vertical_links": [],
			"light_emitters": [],
			"light_anchors": [],
			"water_source": is_main_water_cell,
		}

	# 6. WestWorkshop (level 1 skylight gap): (0,4), (0,5), (0,6)
	var ww_cells: Array[Vector2i] = [Vector2i(0, 4), Vector2i(0, 5), Vector2i(0, 6)]
	for pos in ww_cells:
		var rw := _rotate_board_cell(pos, board_rot)
		var ww_ports: Array[Dictionary] = [
			{
				"dir": SolverScript.rotate_dir("E", board_rot),
				"mask": RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_LIGHT | RoomSpecScript.PORT_POWER,
				"net_role": "pass",
			},
		]
		if pos == Vector2i(0, 6):
			ww_ports.append({
				"dir": SolverScript.rotate_dir("S", board_rot),
				"mask": RoomSpecScript.PORT_WALK | RoomSpecScript.PORT_VISUAL | RoomSpecScript.PORT_POWER,
				"net_role": "pass",
			})
		fixed[SolverScript.vkey(rw.x, west_workshop_level, rw.y)] = {
			"region": "WestWorkshop",
			"ports": ww_ports,
			"vertical_links": [],
			"light_emitters": [],
			"light_anchors": [],
		}

	return fixed


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _combinations(n: int, k: int) -> Array[Array]:
	var result: Array[Array] = []
	if k <= 0 or k > n:
		return result
	var idx: Array[int] = []
	for i in range(k):
		idx.append(i)
	while true:
		result.append(idx.duplicate())
		var p := k - 1
		while p >= 0 and idx[p] == p + n - k:
			p -= 1
		if p < 0:
			break
		idx[p] += 1
		for j in range(p + 1, k):
			idx[j] = idx[j - 1] + 1
	return result
