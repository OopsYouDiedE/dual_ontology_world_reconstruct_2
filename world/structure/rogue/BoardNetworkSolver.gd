class_name BoardNetworkSolver
extends RefCounted
## Pure-data, side-effect-free, strictly acyclic 4-Pass Deterministic DAG Solver
## for 9x9 multi-level polyomino & multi-network (Walk/Visual/Light/Water/Power/Rail) boards.
## Uses integer-packed voxel IDs & direction indices internally for < 0.5ms solve times on 9x9.

const PORT_NONE: int = 0
const PORT_WALK: int = 1
const PORT_VISUAL: int = 2
const PORT_LIGHT: int = 4
const PORT_WATER: int = 8
const PORT_POWER: int = 16
const PORT_RAIL: int = 32

const DIRS: Array[String] = ["N", "E", "S", "W"]
const DIR_VEC: Dictionary = {
	"N": Vector2i(0, -1),
	"E": Vector2i(1, 0),
	"S": Vector2i(0, 1),
	"W": Vector2i(-1, 0),
}
const OPP_DIR: Dictionary = {
	"N": "S",
	"E": "W",
	"S": "N",
	"W": "E",
}

const _DX: Array[int] = [0, 1, 0, -1]
const _DZ: Array[int] = [-1, 0, 1, 0]
const _OPP_IDX: Array[int] = [2, 3, 0, 1]
const _RIGHT_IDX: Array[int] = [1, 2, 3, 0]
const _LEFT_IDX: Array[int] = [3, 0, 1, 2]
const _DIR_TO_IDX: Dictionary = {"N": 0, "E": 1, "S": 2, "W": 3}


static func rotate_xz(lx: int, lz: int, rotation_steps: int) -> Vector2i:
	var s := posmod(rotation_steps, 4)
	match s:
		1:
			return Vector2i(-lz, lx)
		2:
			return Vector2i(-lx, -lz)
		3:
			return Vector2i(lz, -lx)
		_:
			return Vector2i(lx, lz)


static func rotate_dir(dir: String, rotation_steps: int) -> String:
	var idx: int = _DIR_TO_IDX.get(dir, -1)
	if idx < 0:
		return dir
	return DIRS[(idx + posmod(rotation_steps, 4)) & 3]


static func vkey(gx: int, level: int, gz: int) -> String:
	return "%d,%d,%d" % [gx, level, gz]


static func vkey_vec(v: Vector3i) -> String:
	return "%d,%d,%d" % [v.x, v.y, v.z]


static func parse_vkey(key: String) -> Vector3i:
	var parts := key.split(",")
	if parts.size() != 3:
		return Vector3i.ZERO
	return Vector3i(int(parts[0]), int(parts[1]), int(parts[2]))


static func skey(gx: int, level: int, gz: int, dir: String) -> String:
	return "%d,%d,%d,%s" % [gx, level, gz, dir]


static func _pack(gx: int, lv: int, gz: int) -> int:
	return (gx << 10) | ((lv + 4) << 5) | gz


static func _pack_col(gx: int, gz: int) -> int:
	return (gx << 5) | gz


static func _pack_seam(vid: int, d_idx: int) -> int:
	return (vid << 2) | d_idx


static func preview_placement(board_data: Dictionary, candidate_piece: Dictionary) -> Dictionary:
	var copy_board: Dictionary = board_data.duplicate(false)
	var orig_pieces: Array = board_data.get("placed_pieces", [])
	var next_pieces: Array = orig_pieces.duplicate(false)
	next_pieces.append(candidate_piece)
	copy_board["placed_pieces"] = next_pieces
	return solve(copy_board)


static func solve(board_data: Dictionary) -> Dictionary:
	var t0_usec := Time.get_ticks_usec()
	var grid_size: int = int(board_data.get("grid_size", 9))
	var skip_seams: bool = bool(board_data.get("skip_seams", false))

	# =========================================================================
	# PASS 0: INDEXING (Integer-packed internal tables for < 0.5ms runtime)
	# =========================================================================
	var all_pos: Dictionary = {}             # vid -> Vector3i
	var vid_to_key: Dictionary = {}          # vid -> "gx,lv,gz"
	var solid_ids: Dictionary = {}           # vid -> true
	var virtual_ids: Dictionary = {}         # vid -> true
	var obstacle_cols: Dictionary = {}       # col_id -> true
	var owners: Dictionary = {}              # vid -> int (owner_id)
	var regions: Dictionary = {}             # vid -> String
	var port_masks: Dictionary = {}          # vid -> PackedInt32Array(4)
	var any_mask: Dictionary = {}            # vid -> int (OR of 4 dirs)
	var prism_ids: Dictionary = {}           # vid -> true
	var v_adj: Dictionary = {}               # vid -> Array[int]
	var emitters: Array[Dictionary] = []     # { gx, lv, gz, dir_idx, range, kind, vid }
	var anchor_ids: Dictionary = {}          # vid -> true
	var switches_map: Dictionary = {}        # vid -> Dictionary
	var power_sources: Dictionary = {}       # vid -> true
	var water_sources: Dictionary = {}       # vid -> true
	var rail_sources: Dictionary = {}        # vid -> true
	var hb_ids: Array[int] = []
	var exit_ids: Array[int] = []
	var out_of_bounds: Array[String] = []
	var overlaps: Array[String] = []

	var owner_str_to_id: Dictionary = {}
	var next_owner_id: int = 1

	# 0a. Index fixed_voxels
	var fixed_voxels: Dictionary = board_data.get("fixed_voxels", {})
	for raw_key in fixed_voxels.keys():
		var fk: String = str(raw_key)
		var fpos: Vector3i = parse_vkey(fk)
		var fdata: Dictionary = fixed_voxels[raw_key]
		var region: String = str(fdata.get("region", "FIXED"))
		if region == "OBSTACLE":
			obstacle_cols[_pack_col(fpos.x, fpos.z)] = true
			continue

		var vid: int = _pack(fpos.x, fpos.y, fpos.z)
		var otag := "F:" + region
		var oid: int = owner_str_to_id.get(otag, 0)
		if oid == 0:
			oid = next_owner_id
			next_owner_id += 1
			owner_str_to_id[otag] = oid

		all_pos[vid] = fpos
		vid_to_key[vid] = fk
		solid_ids[vid] = true
		owners[vid] = oid
		regions[vid] = region
		port_masks[vid] = PackedInt32Array([0, 0, 0, 0])
		any_mask[vid] = 0

		if region == "HB":
			hb_ids.append(vid)
		elif region == "EXIT":
			exit_ids.append(vid)

		if bool(fdata.get("power_source", false)):
			power_sources[vid] = true
		if bool(fdata.get("water_source", false)):
			water_sources[vid] = true

		var fports: Array = fdata.get("ports", [])
		if not fports.is_empty():
			var pm: PackedInt32Array = port_masks[vid]
			var am: int = 0
			for p in fports:
				var d_idx: int = _DIR_TO_IDX.get(str(p.get("dir", "N")), -1)
				if d_idx < 0:
					continue
				var m: int = int(p.get("mask", 0))
				pm[d_idx] = pm[d_idx] | m
				am |= m
				var role: String = str(p.get("net_role", "pass"))
				if role == "prism":
					prism_ids[vid] = true
				elif role == "source":
					if (m & PORT_POWER) != 0:
						power_sources[vid] = true
					if (m & PORT_WATER) != 0:
						water_sources[vid] = true
					if (m & PORT_RAIL) != 0:
						rail_sources[vid] = true
			port_masks[vid] = pm
			any_mask[vid] = am

		var fvlinks: Array = fdata.get("vertical_links", [])
		for vl in fvlinks:
			var fp: Vector3i = _resolve_vec3i(vl.get("from", fpos), fpos)
			var tp: Vector3i = _resolve_vec3i(vl.get("to", fpos), fpos)
			var fid: int = _pack(fp.x, fp.y, fp.z)
			var tid: int = _pack(tp.x, tp.y, tp.z)
			_add_vadj(v_adj, fid, tid)
			_add_vadj(v_adj, tid, fid)

		var femitters: Array = fdata.get("light_emitters", [])
		for le in femitters:
			var egx: int = int(le.get("gx", fpos.x))
			var elv: int = int(le.get("level", fpos.y))
			var egz: int = int(le.get("gz", fpos.z))
			var ed_idx: int = _DIR_TO_IDX.get(str(le.get("dir", "N")), 0)
			emitters.append({
				"gx": egx, "lv": elv, "gz": egz,
				"dir_idx": ed_idx,
				"range": int(le.get("range", 5)),
				"kind": str(le.get("kind", "natural")),
				"vid": _pack(egx, elv, egz),
			})

		var fanchors: Array = fdata.get("light_anchors", [])
		for la in fanchors:
			var agx: int = int(la.get("gx", fpos.x))
			var alv: int = int(la.get("level", fpos.y))
			var agz: int = int(la.get("gz", fpos.z))
			var aid: int = _pack(agx, alv, agz)
			anchor_ids[aid] = true
			if bool(la.get("virtual_by_default", true)):
				solid_ids.erase(aid)
				virtual_ids[aid] = true
		if bool(fdata.get("virtual_by_default", false)):
			anchor_ids[vid] = true
			solid_ids.erase(vid)
			virtual_ids[vid] = true

	# 0b. Index placed_pieces
	var placed_pieces: Array = board_data.get("placed_pieces", [])
	for piece_idx in range(placed_pieces.size()):
		var piece: Dictionary = placed_pieces[piece_idx]
		var pid: String = str(piece.get("piece_id", "P%d" % piece_idx))
		var spec: Variant = piece.get("spec", null)
		if spec == null:
			continue
		var anchor: Vector2i = piece.get("anchor", Vector2i.ZERO)
		var rot: int = posmod(int(piece.get("rotation_steps", 0)), 4)
		var switches: Dictionary = piece.get("switches", {})
		var has_sw: bool = not switches.is_empty()
		var oid: int = next_owner_id
		next_owner_id += 1

		var cells_arr: Array = _spec_get(spec, "cells", [])
		for c_raw in cells_arr:
			var c: Vector3i = c_raw
			var gx: int
			var gz: int
			match rot:
				1:
					gx = anchor.x - c.z
					gz = anchor.y + c.x
				2:
					gx = anchor.x - c.x
					gz = anchor.y - c.z
				3:
					gx = anchor.x + c.z
					gz = anchor.y - c.x
				_:
					gx = anchor.x + c.x
					gz = anchor.y + c.z
			var lv: int = c.y
			if gx < 0 or gx >= grid_size or gz < 0 or gz >= grid_size:
				out_of_bounds.append("%s@%d,%d,%d" % [pid, gx, lv, gz])
				continue
			var vid: int = _pack(gx, lv, gz)
			if obstacle_cols.has(_pack_col(gx, gz)) or all_pos.has(vid):
				overlaps.append("%s@%d,%d,%d" % [pid, gx, lv, gz])
				continue

			all_pos[vid] = Vector3i(gx, lv, gz)
			solid_ids[vid] = true
			owners[vid] = oid
			regions[vid] = pid
			port_masks[vid] = PackedInt32Array([0, 0, 0, 0])
			any_mask[vid] = 0
			if has_sw:
				switches_map[vid] = switches

		var vlinks_arr: Array = _spec_get(spec, "vertical_links", [])
		for vl in vlinks_arr:
			var fv: Vector3i = vl["from"]
			var tv: Vector3i = vl["to"]
			var rf: Vector2i = rotate_xz(fv.x, fv.z, rot)
			var rt: Vector2i = rotate_xz(tv.x, tv.z, rot)
			var fid: int = _pack(anchor.x + rf.x, fv.y, anchor.y + rf.y)
			var tid: int = _pack(anchor.x + rt.x, tv.y, anchor.y + rt.y)
			_add_vadj(v_adj, fid, tid)
			_add_vadj(v_adj, tid, fid)

		var ports_arr: Array = _spec_get(spec, "ports", [])
		for p in ports_arr:
			var r: Vector2i = rotate_xz(int(p["lx"]), int(p["lz"]), rot)
			var vid: int = _pack(anchor.x + r.x, int(p["level"]), anchor.y + r.y)
			if not all_pos.has(vid):
				continue
			var d_idx: int = (_DIR_TO_IDX.get(str(p["dir"]), 0) + rot) & 3
			var m: int = int(p["mask"])
			var pm: PackedInt32Array = port_masks[vid]
			pm[d_idx] = pm[d_idx] | m
			port_masks[vid] = pm
			any_mask[vid] = int(any_mask[vid]) | m
			var role: String = str(p.get("net_role", "pass"))
			if role == "prism":
				prism_ids[vid] = true
			elif role == "source":
				if (m & PORT_POWER) != 0:
					power_sources[vid] = true
				if (m & PORT_WATER) != 0:
					water_sources[vid] = true
				if (m & PORT_RAIL) != 0:
					rail_sources[vid] = true

		var emitters_arr: Array = _spec_get(spec, "light_emitters", [])
		for le in emitters_arr:
			var r: Vector2i = rotate_xz(int(le["lx"]), int(le["lz"]), rot)
			var gx: int = anchor.x + r.x
			var gz: int = anchor.y + r.y
			var lv: int = int(le["level"])
			var vid: int = _pack(gx, lv, gz)
			if not all_pos.has(vid):
				continue
			var d_idx: int = (_DIR_TO_IDX.get(str(le["dir"]), 0) + rot) & 3
			emitters.append({
				"gx": gx, "lv": lv, "gz": gz,
				"dir_idx": d_idx,
				"range": int(le.get("range", 5)),
				"kind": str(le.get("kind", "natural")),
				"vid": vid,
			})

		var anchors_arr: Array = _spec_get(spec, "light_anchors", [])
		for la in anchors_arr:
			var r: Vector2i = rotate_xz(int(la["lx"]), int(la["lz"]), rot)
			var vid: int = _pack(anchor.x + r.x, int(la["level"]), anchor.y + r.y)
			if not all_pos.has(vid):
				continue
			anchor_ids[vid] = true
			if bool(la.get("virtual_by_default", true)):
				solid_ids.erase(vid)
				virtual_ids[vid] = true

	# =========================================================================
	# PASS 1: FIRST-ORDER NATURAL SOLIDIFICATION LIGHT (kind == "natural")
	# =========================================================================
	var solidified_ids: Dictionary = {}       # vid -> pass_num (1 or 2)
	var light_segments: Array[Dictionary] = []
	var light_seam_ids: Dictionary = {}       # packed_seam -> true

	for em in emitters:
		if str(em["kind"]) != "natural":
			continue
		if not solid_ids.has(int(em["vid"])):
			continue
		_trace_light_ray_fast(
			int(em["gx"]), int(em["lv"]), int(em["gz"]),
			int(em["dir_idx"]), int(em["range"]), 1, grid_size,
			all_pos, solid_ids, virtual_ids, obstacle_cols,
			owners, port_masks, prism_ids, switches_map,
			anchor_ids, solidified_ids, light_segments, light_seam_ids
		)

	# =========================================================================
	# PASS 2: POWER BFS -> SINGLE SECOND-ORDER ARC LIGHT -> WATER BFS
	# =========================================================================
	# 2a. POWER BFS on current solid_ids (allows |delta_level| <= 1)
	var powered_ids: Dictionary = {}
	var pq: Array[int] = []
	for svid in power_sources.keys():
		if solid_ids.has(svid) and not powered_ids.has(svid):
			powered_ids[svid] = true
			pq.append(svid)

	var phead := 0
	while phead < pq.size():
		var uid: int = pq[phead]
		phead += 1
		var upos: Vector3i = all_pos[uid]
		var uown: int = owners[uid]
		var upm: PackedInt32Array = port_masks[uid]

		if v_adj.has(uid):
			for nid in v_adj[uid]:
				if solid_ids.has(nid) and not powered_ids.has(nid):
					powered_ids[nid] = true
					pq.append(nid)

		if (int(any_mask[uid]) & PORT_POWER) != 0:
			var r_up: int = _pack(upos.x, upos.y + 1, upos.z)
			if solid_ids.has(r_up) and not powered_ids.has(r_up) and (int(any_mask[r_up]) & PORT_POWER) != 0:
				powered_ids[r_up] = true
				pq.append(r_up)
			var r_dn: int = _pack(upos.x, upos.y - 1, upos.z)
			if solid_ids.has(r_dn) and not powered_ids.has(r_dn) and (int(any_mask[r_dn]) & PORT_POWER) != 0:
				powered_ids[r_dn] = true
				pq.append(r_dn)

		for d_idx in range(4):
			var nx: int = upos.x + _DX[d_idx]
			var nz: int = upos.z + _DZ[d_idx]
			if nx < 0 or nx >= grid_size or nz < 0 or nz >= grid_size:
				continue
			var opp_idx: int = _OPP_IDX[d_idx]
			var u_pwr: bool = (upm[d_idx] & PORT_POWER) != 0

			var nid: int = _pack(nx, upos.y, nz)
			if solid_ids.has(nid) and not powered_ids.has(nid):
				if int(owners[nid]) == uown:
					powered_ids[nid] = true
					pq.append(nid)
				elif u_pwr and ((port_masks[nid] as PackedInt32Array)[opp_idx] & PORT_POWER) != 0:
					powered_ids[nid] = true
					pq.append(nid)

			if u_pwr:
				var nid_up: int = _pack(nx, upos.y + 1, nz)
				if solid_ids.has(nid_up) and not powered_ids.has(nid_up):
					if ((port_masks[nid_up] as PackedInt32Array)[opp_idx] & PORT_POWER) != 0:
						powered_ids[nid_up] = true
						pq.append(nid_up)
				var nid_dn: int = _pack(nx, upos.y - 1, nz)
				if solid_ids.has(nid_dn) and not powered_ids.has(nid_dn):
					if ((port_masks[nid_dn] as PackedInt32Array)[opp_idx] & PORT_POWER) != 0:
						powered_ids[nid_dn] = true
						pq.append(nid_dn)

	# 2b. SINGLE SECOND-ORDER ARC LIGHT (pass: 2) — NEVER re-triggers POWER BFS (strict DAG!)
	for em in emitters:
		if str(em["kind"]) != "arc_powered":
			continue
		if not powered_ids.has(int(em["vid"])):
			continue
		_trace_light_ray_fast(
			int(em["gx"]), int(em["lv"]), int(em["gz"]),
			int(em["dir_idx"]), int(em["range"]), 2, grid_size,
			all_pos, solid_ids, virtual_ids, obstacle_cols,
			owners, port_masks, prism_ids, switches_map,
			anchor_ids, solidified_ids, light_segments, light_seam_ids
		)

	# 2c. WATER BFS on final solid_ids (gravity delta_level <= 0, plus +1 lift when pump valve switch is open)
	var owner_water_lift: Dictionary = {}   # owner_id -> int (0 = gravity only, 1+ = pump head lift)
	var owner_valve_closed: Dictionary = {} # owner_id -> bool
	for sw_vid in switches_map.keys():
		var sw: Dictionary = switches_map[sw_vid]
		var sw_own: int = int(owners.get(sw_vid, 0))
		if bool(sw.get("valve_open", false)) or bool(sw.get("handwheel_installed", false)) or int(sw.get("water_lift", 0)) > 0:
			var lift_val: int = maxi(1, int(sw.get("water_lift", 1)))
			owner_water_lift[sw_own] = maxi(int(owner_water_lift.get(sw_own, 0)), lift_val)
		elif bool(sw.get("valve_closed", false)):
			owner_valve_closed[sw_own] = true

	var watered_ids: Dictionary = {}
	var water_flow_seams: Dictionary = {} # packed_seam -> true (exact seams traversed by hydraulic flow)
	var wq: Array[int] = []
	for svid in water_sources.keys():
		if solid_ids.has(svid) and not watered_ids.has(svid):
			watered_ids[svid] = true
			wq.append(svid)

	var whead := 0
	while whead < wq.size():
		var uid: int = wq[whead]
		whead += 1
		var upos: Vector3i = all_pos[uid]
		var uown: int = owners[uid]
		var upm: PackedInt32Array = port_masks[uid]
		var u_lift: int = int(owner_water_lift.get(uown, 0))
		if bool(owner_valve_closed.get(uown, false)) and u_lift <= 0:
			continue

		if v_adj.has(uid):
			for nid in v_adj[uid]:
				if solid_ids.has(nid) and not watered_ids.has(nid):
					if (all_pos[nid] as Vector3i).y <= upos.y + u_lift:
						watered_ids[nid] = true
						wq.append(nid)

		if (int(any_mask[uid]) & PORT_WATER) != 0:
			var r_dn: int = _pack(upos.x, upos.y - 1, upos.z)
			if solid_ids.has(r_dn) and not watered_ids.has(r_dn) and (int(any_mask[r_dn]) & PORT_WATER) != 0:
				watered_ids[r_dn] = true
				wq.append(r_dn)
			if u_lift >= 1:
				var r_up: int = _pack(upos.x, upos.y + 1, upos.z)
				if solid_ids.has(r_up) and not watered_ids.has(r_up) and (int(any_mask[r_up]) & PORT_WATER) != 0:
					watered_ids[r_up] = true
					wq.append(r_up)

		for d_idx in range(4):
			var nx: int = upos.x + _DX[d_idx]
			var nz: int = upos.z + _DZ[d_idx]
			if nx < 0 or nx >= grid_size or nz < 0 or nz >= grid_size:
				continue
			var opp_idx: int = _OPP_IDX[d_idx]
			var u_wat: bool = (upm[d_idx] & PORT_WATER) != 0

			var nid: int = _pack(nx, upos.y, nz)
			if solid_ids.has(nid):
				if int(owners[nid]) == uown:
					if not watered_ids.has(nid):
						watered_ids[nid] = true
						wq.append(nid)
				elif u_wat and ((port_masks[nid] as PackedInt32Array)[opp_idx] & PORT_WATER) != 0:
					water_flow_seams[_pack_seam(uid, d_idx)] = true
					water_flow_seams[_pack_seam(nid, opp_idx)] = true
					if not watered_ids.has(nid):
						watered_ids[nid] = true
						wq.append(nid)

			if u_wat:
				var nid_dn: int = _pack(nx, upos.y - 1, nz)
				if solid_ids.has(nid_dn) and ((port_masks[nid_dn] as PackedInt32Array)[opp_idx] & PORT_WATER) != 0:
					water_flow_seams[_pack_seam(uid, d_idx)] = true
					water_flow_seams[_pack_seam(nid_dn, opp_idx)] = true
					if not watered_ids.has(nid_dn):
						watered_ids[nid_dn] = true
						wq.append(nid_dn)
				if u_lift >= 1:
					var nid_up: int = _pack(nx, upos.y + 1, nz)
					if solid_ids.has(nid_up) and ((port_masks[nid_up] as PackedInt32Array)[opp_idx] & PORT_WATER) != 0:
						water_flow_seams[_pack_seam(uid, d_idx)] = true
						water_flow_seams[_pack_seam(nid_up, opp_idx)] = true
						if not watered_ids.has(nid_up):
							watered_ids[nid_up] = true
							wq.append(nid_up)

	# =========================================================================
	# PASS 3: SEAM STATES + WALK / RAIL DUAL BFS + EXIT EVALUATION
	# =========================================================================
	var walkable_ids: Dictionary = {}
	var walk_q: Array[int] = []
	for hid in hb_ids:
		if solid_ids.has(hid):
			walkable_ids[hid] = true
			walk_q.append(hid)

	var walk_head := 0
	while walk_head < walk_q.size():
		var uid: int = walk_q[walk_head]
		walk_head += 1
		var upos: Vector3i = all_pos[uid]
		var uown: int = owners[uid]
		var upm: PackedInt32Array = port_masks[uid]

		if v_adj.has(uid):
			for nid in v_adj[uid]:
				if solid_ids.has(nid) and not walkable_ids.has(nid):
					walkable_ids[nid] = true
					walk_q.append(nid)

		for d_idx in range(4):
			var nx: int = upos.x + _DX[d_idx]
			var nz: int = upos.z + _DZ[d_idx]
			if nx < 0 or nx >= grid_size or nz < 0 or nz >= grid_size:
				continue
			var nid: int = _pack(nx, upos.y, nz)
			if not solid_ids.has(nid) or walkable_ids.has(nid):
				continue
			if int(owners[nid]) == uown:
				walkable_ids[nid] = true
				walk_q.append(nid)
			elif (upm[d_idx] & PORT_WALK) != 0 and ((port_masks[nid] as PackedInt32Array)[_OPP_IDX[d_idx]] & PORT_WALK) != 0:
				walkable_ids[nid] = true
				walk_q.append(nid)

	# 3b. RAIL BFS
	var rail_ids: Dictionary = {}
	var rail_q: Array[int] = []
	for hid in hb_ids:
		if solid_ids.has(hid) and not rail_ids.has(hid):
			rail_ids[hid] = true
			rail_q.append(hid)
	for rid in rail_sources.keys():
		if solid_ids.has(rid) and not rail_ids.has(rid):
			rail_ids[rid] = true
			rail_q.append(rid)

	var rail_head := 0
	while rail_head < rail_q.size():
		var uid: int = rail_q[rail_head]
		rail_head += 1
		var upos: Vector3i = all_pos[uid]
		var uown: int = owners[uid]
		var upm: PackedInt32Array = port_masks[uid]
		for d_idx in range(4):
			var nx: int = upos.x + _DX[d_idx]
			var nz: int = upos.z + _DZ[d_idx]
			if nx < 0 or nx >= grid_size or nz < 0 or nz >= grid_size:
				continue
			var nid: int = _pack(nx, upos.y, nz)
			if not solid_ids.has(nid) or rail_ids.has(nid):
				continue
			if int(owners[nid]) == uown and (int(any_mask[nid]) & PORT_RAIL) != 0:
				rail_ids[nid] = true
				rail_q.append(nid)
			elif (upm[d_idx] & PORT_RAIL) != 0 and ((port_masks[nid] as PackedInt32Array)[_OPP_IDX[d_idx]] & PORT_RAIL) != 0:
				rail_ids[nid] = true
				rail_q.append(nid)

	# 3c. Reached regions
	var reached_set: Dictionary = {}
	var reached_regions: Array[String] = []
	for uid in walkable_ids.keys():
		var reg: String = regions[uid]
		if reg != "" and not reached_set.has(reg):
			reached_set[reg] = true
			reached_regions.append(reg)
	reached_regions.sort()

	# 3d. Evaluate EXIT requirements
	var req: Dictionary = board_data.get("exit_requirements", {})
	var req_walk := bool(req.get("require_walk", true))
	var req_power := bool(req.get("require_power", false))
	var req_water := bool(req.get("require_water", false))
	var req_light_solid := bool(req.get("require_light_solid", false))
	var req_rail := bool(req.get("require_rail", false))
	var min_level := int(req.get("min_level", 0))

	var exit_walk_reached := false
	var exit_power_reached := false
	var exit_water_reached := false
	var exit_rail_reached := false
	var exit_min_level_met := false
	var exit_highest_reached_level := -99

	for eid in exit_ids:
		var pos: Vector3i = all_pos[eid]
		if walkable_ids.has(eid):
			exit_walk_reached = true
			if pos.y > exit_highest_reached_level:
				exit_highest_reached_level = pos.y
			if pos.y >= min_level:
				exit_min_level_met = true
		if powered_ids.has(eid):
			exit_power_reached = true
		if watered_ids.has(eid):
			exit_water_reached = true
		if rail_ids.has(eid):
			exit_rail_reached = true

	var light_solid_reached := false
	for aid in solidified_ids.keys():
		if walkable_ids.has(aid) or regions.get(aid, "") == "EXIT":
			light_solid_reached = true
			break

	var walk_pass := (not req_walk) or (exit_walk_reached and exit_min_level_met)
	var power_pass := (not req_power) or exit_power_reached
	var water_pass := (not req_water) or exit_water_reached
	var light_solid_pass := (not req_light_solid) or light_solid_reached
	var rail_pass := (not req_rail) or exit_rail_reached
	var exit_reachable := walk_pass and power_pass and water_pass and light_solid_pass and rail_pass

	var exit_conditions: Dictionary = {
		"require_walk": req_walk,
		"walk_reached": exit_walk_reached,
		"min_level": min_level,
		"min_level_met": exit_min_level_met,
		"highest_exit_level": exit_highest_reached_level,
		"require_power": req_power,
		"power_reached": exit_power_reached,
		"require_water": req_water,
		"water_reached": exit_water_reached,
		"require_light_solid": req_light_solid,
		"light_solid_reached": light_solid_reached,
		"require_rail": req_rail,
		"rail_reached": exit_rail_reached,
		"walk_pass": walk_pass,
		"power_pass": power_pass,
		"water_pass": water_pass,
		"light_solid_pass": light_solid_pass,
		"rail_pass": rail_pass,
	}

	# 3e. Seam states (populated unless caller explicitly passes skip_seams = true)
	var seam_states: Dictionary = {}
	if not skip_seams:
		for uid in solid_ids.keys():
			var upos: Vector3i = all_pos[uid]
			var uown: int = owners[uid]
			var upm: PackedInt32Array = port_masks[uid]
			var u_key: String = _get_vkey(vid_to_key, uid, upos)
			var u_pwr_on: bool = powered_ids.has(uid)
			var u_wat_on: bool = watered_ids.has(uid)

			for d_idx in range(4):
				var um: int = upm[d_idx]
				var nx: int = upos.x + _DX[d_idx]
				var nz: int = upos.z + _DZ[d_idx]
				var opp_idx: int = _OPP_IDX[d_idx]
				var in_b: bool = nx >= 0 and nx < grid_size and nz >= 0 and nz < grid_size
				var nid_same: int = _pack(nx, upos.y, nz) if in_b else -1
				var same_solid: bool = in_b and solid_ids.has(nid_same)
				var same_owner: bool = same_solid and int(owners[nid_same]) == uown
				var nm_same: int = (port_masks[nid_same] as PackedInt32Array)[opp_idx] if same_solid else 0

				var walk_open: bool = same_owner or (same_solid and (um & PORT_WALK) != 0 and (nm_same & PORT_WALK) != 0)
				var visual_window: bool = (um & PORT_VISUAL) != 0 and (not same_solid or (nm_same & PORT_VISUAL) != 0)
				var rail_linked: bool = same_solid and (um & PORT_RAIL) != 0 and (nm_same & PORT_RAIL) != 0

				var power_linked := false
				var power_active := false
				if in_b and (um & PORT_POWER) != 0:
					for dlv in [0, -1, 1]:
						var pid_n: int = _pack(nx, upos.y + dlv, nz)
						if solid_ids.has(pid_n) and ((port_masks[pid_n] as PackedInt32Array)[opp_idx] & PORT_POWER) != 0:
							power_linked = true
							if u_pwr_on and powered_ids.has(pid_n):
								power_active = true
							break

				var has_water_port: bool = (um & PORT_WATER) != 0
				var water_linked := false
				var water_active := false
				if in_b and has_water_port:
					var u_lift_seam: int = int(owner_water_lift.get(owners[uid], 0))
					var seam_has_flow: bool = water_flow_seams.has(_pack_seam(uid, d_idx))
					for dlv in [0, -1, 1]:
						# Upward hydraulic link (dlv == 1) requires pump pressurization lift unless water is already flowing down through this seam
						if dlv == 1 and u_lift_seam <= 0 and not seam_has_flow:
							continue
						var wid_n: int = _pack(nx, upos.y + dlv, nz)
						if solid_ids.has(wid_n) and ((port_masks[wid_n] as PackedInt32Array)[opp_idx] & PORT_WATER) != 0:
							water_linked = true
							break
					water_active = water_linked and seam_has_flow
				var water_leaking: bool = has_water_port and u_wat_on and (not water_linked)

				seam_states[u_key + "," + DIRS[d_idx]] = {
					"walk_open": walk_open,
					"visual_window": visual_window,
					"water_port": has_water_port,
					"water_cell_active": u_wat_on,
					"water_linked": water_linked,
					"water_active": water_active,
					"water_leaking": water_leaking,
					"power_linked": power_linked,
					"power_active": power_active,
					"rail_linked": rail_linked,
					"light_active": light_seam_ids.has(_pack_seam(uid, d_idx)),
				}

	# Convert internal int sets to canonical "gx,level,gz" output Dictionaries
	var solid_voxels := _ids_to_key_dict(solid_ids, vid_to_key, all_pos)
	var virtual_voxels := _ids_to_key_dict(virtual_ids, vid_to_key, all_pos)
	var solidified_anchors: Dictionary = {}
	for aid in solidified_ids.keys():
		solidified_anchors[_get_vkey(vid_to_key, aid, all_pos[aid])] = solidified_ids[aid]
	var powered_voxels := _ids_to_key_dict(powered_ids, vid_to_key, all_pos)
	var watered_voxels := _ids_to_key_dict(watered_ids, vid_to_key, all_pos)
	var walkable_voxels := _ids_to_key_dict(walkable_ids, vid_to_key, all_pos)
	var rail_voxels := _ids_to_key_dict(rail_ids, vid_to_key, all_pos)

	var elapsed_ms := float(Time.get_ticks_usec() - t0_usec) / 1000.0
	return {
		"solid_voxels": solid_voxels,
		"virtual_voxels": virtual_voxels,
		"solidified_anchors": solidified_anchors,
		"light_segments": light_segments,
		"powered_voxels": powered_voxels,
		"watered_voxels": watered_voxels,
		"walkable_voxels": walkable_voxels,
		"rail_voxels": rail_voxels,
		"seam_states": seam_states,
		"reached_regions": reached_regions,
		"exit_reachable": exit_reachable,
		"exit_conditions": exit_conditions,
		"out_of_bounds": out_of_bounds,
		"overlaps": overlaps,
		"valid_placement": out_of_bounds.is_empty() and overlaps.is_empty(),
		"elapsed_ms": elapsed_ms,
	}


# =============================================================================
# INTERNAL HELPERS
# =============================================================================

static func _get_vkey(cache: Dictionary, vid: int, pos: Vector3i) -> String:
	if cache.has(vid):
		return cache[vid]
	var k := "%d,%d,%d" % [pos.x, pos.y, pos.z]
	cache[vid] = k
	return k


static func _ids_to_key_dict(id_set: Dictionary, cache: Dictionary, all_pos: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for vid in id_set.keys():
		out[_get_vkey(cache, vid, all_pos[vid])] = true
	return out


static func _spec_get(spec: Variant, field: String, default_val: Variant) -> Variant:
	if spec is Dictionary:
		return (spec as Dictionary).get(field, default_val)
	if spec is Object:
		var val: Variant = (spec as Object).get(field)
		if val != null:
			return val
	return default_val


static func _resolve_vec3i(val: Variant, fallback: Vector3i) -> Vector3i:
	if val is Vector3i:
		return val
	if val is String:
		return parse_vkey(val)
	if val is Array and val.size() >= 3:
		return Vector3i(int(val[0]), int(val[1]), int(val[2]))
	return fallback


static func _add_vadj(v_adj: Dictionary, a: int, b: int) -> void:
	if not v_adj.has(a):
		v_adj[a] = [b]
	else:
		(v_adj[a] as Array).append(b)


static func _trace_light_ray_fast(
	start_gx: int,
	level: int,
	start_gz: int,
	start_dir_idx: int,
	max_range: int,
	pass_num: int,
	grid_size: int,
	all_pos: Dictionary,
	solid_ids: Dictionary,
	virtual_ids: Dictionary,
	obstacle_cols: Dictionary,
	owners: Dictionary,
	port_masks: Dictionary,
	prism_ids: Dictionary,
	switches_map: Dictionary,
	anchor_ids: Dictionary,
	solidified_ids: Dictionary,
	light_segments: Array[Dictionary],
	light_seam_ids: Dictionary
) -> void:
	if max_range <= 0 or start_dir_idx < 0 or start_dir_idx > 3:
		return

	var ray_q: Array[Array] = [[start_gx, start_gz, start_dir_idx, max_range, 1]]
	var visited_states: Dictionary = {}
	var rhead := 0

	while rhead < ray_q.size():
		var ray: Array = ray_q[rhead]
		rhead += 1
		var cx: int = ray[0]
		var cz: int = ray[1]
		var d_idx: int = ray[2]
		var rem: int = ray[3]
		var is_origin: bool = ray[4] == 1

		var st_id: int = (_pack(cx, level, cz) << 2) | d_idx
		if visited_states.has(st_id):
			continue
		visited_states[st_id] = true

		var seg_start := Vector3i(cx, level, cz)
		var seg_end := seg_start
		var dx: int = _DX[d_idx]
		var dz: int = _DZ[d_idx]
		var opp_idx: int = _OPP_IDX[d_idx]

		for step in range(rem):
			var cur_id: int = _pack(cx, level, cz)
			var nx: int = cx + dx
			var nz: int = cz + dz
			if nx < 0 or nx >= grid_size or nz < 0 or nz >= grid_size:
				break
			if obstacle_cols.has(_pack_col(nx, nz)):
				break

			var nxt_id: int = _pack(nx, level, nz)
			var cur_exists: bool = all_pos.has(cur_id)
			var nxt_exists: bool = all_pos.has(nxt_id)
			var same_owner: bool = cur_exists and nxt_exists and int(owners[cur_id]) == int(owners[nxt_id])

			if cur_exists and not same_owner:
				var can_exit: bool = is_origin and step == 0
				if not can_exit:
					can_exit = (((port_masks[cur_id] as PackedInt32Array)[d_idx] & (PORT_LIGHT | PORT_VISUAL)) != 0) or anchor_ids.has(cur_id)
				if not can_exit:
					break

			if nxt_exists and not same_owner:
				var can_enter: bool = (((port_masks[nxt_id] as PackedInt32Array)[opp_idx] & (PORT_LIGHT | PORT_VISUAL)) != 0) or anchor_ids.has(nxt_id)
				if not can_enter:
					break

			if cur_exists:
				light_seam_ids[_pack_seam(cur_id, d_idx)] = true
			if nxt_exists:
				light_seam_ids[_pack_seam(nxt_id, opp_idx)] = true

			cx = nx
			cz = nz
			seg_end = Vector3i(cx, level, cz)

			if anchor_ids.has(nxt_id):
				if not solid_ids.has(nxt_id):
					solid_ids[nxt_id] = true
					virtual_ids.erase(nxt_id)
					solidified_ids[nxt_id] = pass_num
				elif not solidified_ids.has(nxt_id):
					solidified_ids[nxt_id] = pass_num

			var steps_left: int = rem - step - 1
			if nxt_exists and prism_ids.has(nxt_id) and steps_left > 0:
				var npm: PackedInt32Array = port_masks[nxt_id]
				var r_idx: int = _RIGHT_IDX[d_idx]
				var l_idx: int = _LEFT_IDX[d_idx]
				var deflected := false
				if switches_map.has(nxt_id):
					var turn: String = str((switches_map[nxt_id] as Dictionary).get("prism_turn", ""))
					if turn == "left":
						ray_q.append([cx, cz, l_idx, steps_left, 0])
						deflected = true
					elif turn == "right":
						ray_q.append([cx, cz, r_idx, steps_left, 0])
						deflected = true
				if not deflected:
					if (npm[r_idx] & (PORT_LIGHT | PORT_VISUAL)) != 0:
						ray_q.append([cx, cz, r_idx, steps_left, 0])
						deflected = true
					if (npm[l_idx] & (PORT_LIGHT | PORT_VISUAL)) != 0:
						ray_q.append([cx, cz, l_idx, steps_left, 0])
						deflected = true
					if not deflected:
						ray_q.append([cx, cz, r_idx, steps_left, 0])
				if (npm[d_idx] & (PORT_LIGHT | PORT_VISUAL)) == 0:
					break

		if seg_end != seg_start:
			light_segments.append({
				"from": seg_start,
				"to": seg_end,
				"level": level,
				"pass": pass_num,
				"dir": DIRS[d_idx],
			})
