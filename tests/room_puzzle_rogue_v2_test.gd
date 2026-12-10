extends SceneTree

const RoomSpecScript = preload("res://world/structure/rogue/RoomSpec.gd")
const RoomSpecCatalogScript = preload("res://world/structure/rogue/RoomSpecCatalog.gd")
const BoardNetworkSolverScript = preload("res://world/structure/rogue/BoardNetworkSolver.gd")
const RogueRoomGeneratorScript = preload("res://world/structure/rogue/RogueRoomGenerator.gd")
const ProceduralRoomBuilderScript = preload("res://world/structure/rogue/ProceduralRoomBuilder3D.gd")
const RoomPuzzleBoardScript = preload("res://world/structure/RoomPuzzleBoard3D.gd")
const RoomPuzzlePieceScript = preload("res://world/structure/RoomPuzzlePiece3D.gd")

const FORBIDDEN_KEYWORDS := ["怀表", "提灯", "pocket_watch", "pocketwatch", "lantern"]

var _failed: int = 0
var _passed: int = 0


func _init() -> void:
	print("=== room_puzzle_rogue_v2_test START ===")
	_test_1_500_seeds()
	_test_2_anti_cheese()
	_test_3_zero_coplanar_and_no_forbidden_props()
	_test_4_collision_layer_zero_pollution()
	_test_5_solver_dag_and_speed()
	_test_6_level2_scene_end_to_end()
	print("=== room_puzzle_rogue_v2_test SUMMARY: %d PASS, %d FAIL ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, ("" if detail.is_empty() else " — " + detail)])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, ("" if detail.is_empty() else " — " + detail)])


func _test_1_500_seeds() -> void:
	var t0: int = Time.get_ticks_usec()
	var ok_count: int = 0
	var first_err: String = ""
	for s in range(1, 501):
		var run_data: Dictionary = RogueRoomGeneratorScript.generate_run(s, &"roguelike")
		var v: Dictionary = RogueRoomGeneratorScript.validate_invariants(run_data)
		if bool(v.get("ok", false)):
			ok_count += 1
		elif first_err.is_empty():
			first_err = "seed=%d errs=%s" % [s, str(v.get("errors", []))]
	var total_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var avg_ms: float = total_ms / 500.0
	_check(
		ok_count == 500 and avg_ms < 150.0,
		"Test 1: 500-seed roguelike stress test",
		"%d/500 ok, total=%.1fms, avg=%.2fms/seed (<150ms)%s" % [ok_count, total_ms, avg_ms, ("" if first_err.is_empty() else " | " + first_err)]
	)


func _test_2_anti_cheese() -> void:
	var run_data: Dictionary = RogueRoomGeneratorScript.generate_run(202602, &"level2_fixed")
	var v: Dictionary = RogueRoomGeneratorScript.validate_invariants(run_data)
	var ok: bool = bool(v.get("ok", false)) \
		and bool(v.get("starting_reaches_landmark", false)) \
		and bool(v.get("no_cheese_le4", false)) \
		and bool(v.get("solution_verified", false))
	_check(
		ok,
		"Test 2: level2_fixed anti-cheese (<=4 pieces cannot reach EXIT)",
		"starting_reaches_landmark=%s, no_cheese_le4=%s, solution_verified=%s" % [
			str(v.get("starting_reaches_landmark", false)),
			str(v.get("no_cheese_le4", false)),
			str(v.get("solution_verified", false)),
		]
	)


func _test_3_zero_coplanar_and_no_forbidden_props() -> void:
	var specs: Array = RoomSpecCatalogScript.get_all_specs()
	var coplanar_violations: int = 0
	var forbidden_hits: Array[String] = []
	var complexity_fails: int = 0
	var samples: Array[String] = []

	for spec in specs:
		var cv: Dictionary = spec.validate_complexity()
		if not bool(cv.get("ok", false)):
			complexity_fails += 1
		var spec_blob: String = JSON.stringify(spec.to_dict()).to_lower()
		for kw in FORBIDDEN_KEYWORDS:
			if spec_blob.find(kw) != -1:
				forbidden_hits.append("%s:%s" % [String(spec.spec_id), kw])

		var holder := Node3D.new()
		holder.name = "SpecCheck_" + String(spec.spec_id)
		ProceduralRoomBuilderScript.build_piece_geometry(holder, spec)
		coplanar_violations += _count_coplanar_in_branch(holder, samples)
		holder.free()

	if not samples.is_empty():
		print("  [COPLANAR SAMPLES]: ", samples)
	_check(
		specs.size() == 7 and complexity_fails == 0 and coplanar_violations == 0 and forbidden_hits.is_empty(),
		"Test 3: Zero-coplanar geometry & zero forbidden props across all 7 archetypes",
		"specs=%d, complexity_fails=%d, coplanar=%d, forbidden=%s" % [specs.size(), complexity_fails, coplanar_violations, str(forbidden_hits)]
	)


func _count_coplanar_in_branch(root_node: Node3D, samples: Array[String]) -> int:
	var violations: int = 0
	var queue: Array[Node] = [root_node]
	while not queue.is_empty():
		var parent: Node = queue.pop_front()
		var boxes: Array[Dictionary] = []
		for child in parent.get_children():
			queue.append(child)
			if child is MeshInstance3D and child.visible and child.mesh is BoxMesh:
				var bm: BoxMesh = child.mesh as BoxMesh
				var half: Vector3 = bm.size * 0.5
				var pos: Vector3 = child.position
				boxes.append({ "name": child.name, "min": pos - half, "max": pos + half })
		for i in range(boxes.size()):
			for j in range(i + 1, boxes.size()):
				var a: Dictionary = boxes[i]
				var b: Dictionary = boxes[j]
				if _boxes_have_coplanar_zfight(a["min"], a["max"], b["min"], b["max"]):
					violations += 1
					if samples.size() < 6:
						samples.append("%s/%s vs %s" % [parent.name, a["name"], b["name"]])
	return violations


func _boxes_have_coplanar_zfight(a_min: Vector3, a_max: Vector3, b_min: Vector3, b_max: Vector3) -> bool:
	var eps := 0.0005
	var ov_x: float = minf(a_max.x, b_max.x) - maxf(a_min.x, b_min.x)
	var ov_y: float = minf(a_max.y, b_max.y) - maxf(a_min.y, b_min.y)
	var ov_z: float = minf(a_max.z, b_max.z) - maxf(a_min.z, b_min.z)
	if (absf(a_min.x - b_min.x) < eps or absf(a_max.x - b_max.x) < eps) and ov_y > 0.05 and ov_z > 0.05 and ov_x > 0.001:
		return true
	if (absf(a_min.y - b_min.y) < eps or absf(a_max.y - b_max.y) < eps) and ov_x > 0.05 and ov_z > 0.05 and ov_y > 0.001:
		return true
	if (absf(a_min.z - b_min.z) < eps or absf(a_max.z - b_max.z) < eps) and ov_x > 0.05 and ov_y > 0.05 and ov_z > 0.001:
		return true
	return false


func _test_4_collision_layer_zero_pollution() -> void:
	var board := RoomPuzzleBoardScript.new()
	board.use_rogue_solver = true
	var run_data: Dictionary = RogueRoomGeneratorScript.generate_run(202602, &"level2_fixed")
	board.configure_from_run_data(run_data)

	var piece := RoomPuzzlePieceScript.new()
	piece.piece_id = "Test_CollisionPiece"
	piece.room_spec = RoomSpecCatalogScript.get_spec(&"Comp_VirtualBridgeHall")
	piece.spec_id = &"Comp_VirtualBridgeHall"
	piece.unlocked_at_start = true
	ProceduralRoomBuilderScript.build_piece_geometry(piece, piece.room_spec)

	var custom_body := StaticBody3D.new()
	custom_body.name = "CustomInteractableBody"
	custom_body.collision_layer = 4
	custom_body.collision_mask = 8
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 0.5, 0.5)
	cs.shape = shape
	custom_body.add_child(cs)
	piece.add_child(custom_body)

	var anchor := Vector2i(2, 2)
	var rot_deg := 0
	for sol in run_data["verified_solution"]:
		if String(sol["spec"].spec_id) == "Comp_VirtualBridgeHall":
			anchor = sol["anchor"]
			rot_deg = int(sol["rotation_steps"]) * 90
			break

	var pieces_root := Node3D.new()
	pieces_root.name = "Pieces"
	board.add_child(pieces_root)
	var reg_ok: bool = board.register_piece(piece, anchor, rot_deg)

	# Place -> Remove -> Place cycle
	piece.placed = true
	piece.grid_pos = anchor
	piece.grid_rot = rot_deg
	board.apply_board_state()

	piece.placed = false
	board.apply_board_state()
	var disabled_ok: bool = (custom_body.collision_layer == 0 and custom_body.collision_mask == 0)

	piece.placed = true
	board.apply_board_state()
	var restored_ok: bool = (custom_body.collision_layer == 4 and custom_body.collision_mask == 8)

	var virtual_shell_clean: bool = true
	var vroot: Node = piece.get_node_or_null("VirtualVoxels")
	if vroot != null:
		for vchild in vroot.get_children():
			var vshell: Node = vchild.get_node_or_null("VirtualShell")
			if vshell != null:
				for sub in vshell.get_children():
					if sub is CollisionObject3D and (sub.collision_layer != 0 or sub.collision_mask != 0):
						virtual_shell_clean = false

	_check(
		reg_ok and disabled_ok and restored_ok and virtual_shell_clean,
		"Test 4: Collision layer zero-pollution across place/remove/place",
		"disabled_ok=%s, restored_ok=%s (layer=%d,mask=%d), virtual_shell_clean=%s" % [
			str(disabled_ok), str(restored_ok), custom_body.collision_layer, custom_body.collision_mask, str(virtual_shell_clean)
		]
	)
	board.free()


func _test_5_solver_dag_and_speed() -> void:
	var run_data: Dictionary = RogueRoomGeneratorScript.generate_run(202602, &"level2_fixed")
	var board_data: Dictionary = {
		"grid_size": 9,
		"fixed_voxels": run_data["fixed_voxels"],
		"placed_pieces": run_data["verified_solution"],
		"exit_requirements": run_data["exit_requirements"],
	}

	var total_usec: int = 0
	var last_res: Dictionary = {}
	for _i in range(20):
		var t0: int = Time.get_ticks_usec()
		last_res = BoardNetworkSolverScript.solve(board_data)
		total_usec += Time.get_ticks_usec() - t0
	var avg_ms: float = (float(total_usec) / 20.0) / 1000.0

	var before_count: int = board_data["placed_pieces"].size()
	var preview_res: Dictionary = BoardNetworkSolverScript.preview_placement(board_data, {
		"piece_id": "PreviewDummy",
		"spec": RoomSpecCatalogScript.get_spec(&"Comp_RailTurntable"),
		"anchor": Vector2i(7, 7),
		"rotation_steps": 0,
		"switches": {},
	})
	var preview_clean: bool = (board_data["placed_pieces"].size() == before_count and preview_res.has("exit_reachable"))

	_check(
		bool(last_res.get("exit_reachable", false)) and avg_ms < 5.0 and preview_clean,
		"Test 5: 4-Pass DAG solver (<5.0ms on 2-vCPU VM) & zero-side-effect preview",
		"avg=%.3fms, exit_reachable=%s, light_segs=%d, preview_clean=%s" % [
			avg_ms, str(last_res.get("exit_reachable", false)), (last_res.get("light_segments", []) as Array).size(), str(preview_clean)
		]
	)


func _test_6_level2_scene_end_to_end() -> void:
	var packed: PackedScene = load("res://levels/sandbox/test_room_puzzle_hub/test_room_puzzle_hub.tscn")
	if packed == null:
		_check(false, "Test 6: Load baked test_room_puzzle_hub.tscn", "PackedScene failed to load")
		return
	var scene_root: Node = packed.instantiate()
	var board: Node = scene_root.find_child("RoomPuzzleBoard", true, false)
	var forbidden_in_scene: Array[String] = []
	var q: Array[Node] = [scene_root]
	while not q.is_empty():
		var n: Node = q.pop_front()
		var low: String = n.name.to_lower()
		for kw in FORBIDDEN_KEYWORDS:
			if low.find(kw) != -1:
				forbidden_in_scene.append(n.name)
		for c in n.get_children():
			q.append(c)

	if board == null or not (board is RoomPuzzleBoardScript):
		_check(false, "Test 6: Find RoomPuzzleBoard in baked scene", "Missing board")
		scene_root.free()
		return

	var b: RoomPuzzleBoardScript = board as RoomPuzzleBoardScript
	var run_data: Dictionary = RogueRoomGeneratorScript.generate_run(202602, &"level2_fixed")
	b.configure_from_run_data(run_data)

	var pieces_by_spec: Dictionary = {}
	for p in b.get_pieces():
		var sid: String = String(p.spec_id)
		if not sid.is_empty():
			pieces_by_spec[sid] = p

	# Stage 1: Initial 2 pieces only -> exit_reachable must be false
	b.apply_board_state()
	var stage1_blocked: bool = not bool(b.last_eval.get("exit_reachable", true))

	# Stage 2: Place full verified_solution -> exit_reachable must be true & SolidifiedCore visible
	for p in b.get_pieces():
		p.placed = false
	for sol in run_data["verified_solution"]:
		var spec_obj: RoomSpecScript = sol["spec"]
		var sid: String = String(spec_obj.spec_id)
		if pieces_by_spec.has(sid):
			var p: RoomPuzzlePieceScript = pieces_by_spec[sid]
			p.unlocked_at_start = true
			p.room_spec = spec_obj
			p.placed = true
			p.grid_pos = sol["anchor"]
			p.grid_rot = int(sol["rotation_steps"]) * 90
	b.apply_board_state()
	var stage2_exit_ok: bool = bool(b.last_eval.get("exit_reachable", false))

	var solid_bridge_ok: bool = false
	if pieces_by_spec.has("Comp_VirtualBridgeHall"):
		var vb_piece: RoomPuzzlePieceScript = pieces_by_spec["Comp_VirtualBridgeHall"]
		var vroot: Node = vb_piece.get_node_or_null("VirtualVoxels")
		if vroot != null:
			for vc in vroot.get_children():
				var sc: Node3D = vc.get_node_or_null("SolidifiedCore") as Node3D
				var vs: Node3D = vc.get_node_or_null("VirtualShell") as Node3D
				if sc != null and vs != null and sc.visible and not vs.visible:
					solid_bridge_ok = true

	_check(
		b.use_rogue_solver and stage1_blocked and stage2_exit_ok and solid_bridge_ok and forbidden_in_scene.is_empty(),
		"Test 6: Baked test_room_puzzle_hub.tscn E2E progression & solidified light bridge",
		"use_rogue=%s, stage1_blocked=%s, stage2_exit=%s, solid_bridge=%s, forbidden=%s" % [
			str(b.use_rogue_solver), str(stage1_blocked), str(stage2_exit_ok), str(solid_bridge_ok), str(forbidden_in_scene)
		]
	)
	scene_root.free()
