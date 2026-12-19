extends SceneTree
## Headless Regression Test: Chongqing V2.1 Prop Scatter Grounding & Clearance Gate
##
## Verifies all 106 prop scatter instances across 12 MultiMesh batches in
## ProloguePropScatterManifest.gd against the live PrologueImperialTower scene:
##   1. All 12 MultiMesh batches (106 total instances) map 1:1 to exact mesh names
##      in UrbanBotanicalPropsKit.glb.
##   2. Zero instances encroach within < 1.30m horizontal XZ distance of the S1..S10
##      walkable mainline polyline (including S6 Leg 1 at Z = -22.0).
##   3. Zero ground-seated prop instances float/sink beyond |dy| > 0.15m from live
##      Layer-1 physics raycast ground (or have no ground beneath them).
##   4. Zero prop instances intersect the 6 context building AABBs from
##      PrologueChongqingManifest.gd.
##
## Run:
##   DOTNET_ROOT="$HOME/.dotnet" PATH="$HOME/.dotnet:$PATH" \
##     /home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64 \
##     --headless --path . -s res://tests/prologue/test_prologue_chongqing_props.gd

const LEVEL_SCRIPT_PATH := "res://levels/prologue_imperial_tower/PrologueImperialTower.gd"
const KIT_GLB_PATH := "res://assets/architecture/prologue/UrbanBotanicalPropsKit.glb"

const PropManifest := preload("res://levels/prologue_imperial_tower/ProloguePropScatterManifest.gd")
const WorldManifest := preload("res://levels/prologue_imperial_tower/PrologueChongqingManifest.gd")

const EXPECTED_BATCH_COUNT: int = 12
const EXPECTED_INSTANCE_COUNT: int = 106
const MIN_CENTERLINE_CLEARANCE_M: float = 1.30
const VERTICAL_REACH_M: float = 3.80
const MAX_GROUND_DELTA_M: float = 0.15
const BUILDING_CLEARANCE_PAD_M: float = 0.25
const WORLD_LAYER_MASK: int = 1
const PHYSICS_WARMUP_FRAMES: int = 5

const SEGMENTS: Array[Dictionary] = [
	{"id": "S1", "start": Vector3(0.0, 0.0, -2.0), "end": Vector3(0.0, 3.0, -26.0)},
	{"id": "S2a", "start": Vector3(0.0, 3.0, -26.0), "end": Vector3(-14.0, 3.6, -26.0)},
	{"id": "S2b", "start": Vector3(-14.0, 3.6, -26.0), "end": Vector3(-14.0, 6.6, -8.0)},
	{"id": "S3", "start": Vector3(-14.0, 6.6, -8.0), "end": Vector3(16.0, 7.2, -8.0)},
	{"id": "S4", "start": Vector3(16.0, 7.2, -8.0), "end": Vector3(16.0, 12.0, -44.0)},
	{"id": "S5a", "start": Vector3(16.0, 12.0, -44.0), "end": Vector3(36.0, 12.0, -44.0)},
	{"id": "S5b", "start": Vector3(36.0, 12.0, -44.0), "end": Vector3(36.0, 12.0, -22.0)},
	{"id": "S6a", "start": Vector3(36.0, 12.0, -22.0), "end": Vector3(54.0, 16.8, -22.0)},
	{"id": "S6b", "start": Vector3(54.0, 16.8, -22.0), "end": Vector3(54.0, 16.8, -56.0)},
	{"id": "S7a", "start": Vector3(54.0, 16.8, -56.0), "end": Vector3(82.0, 17.4, -56.0)},
	{"id": "S7b", "start": Vector3(82.0, 17.4, -56.0), "end": Vector3(82.0, 18.0, -36.0)},
	{"id": "S8", "start": Vector3(82.0, 18.0, -36.0), "end": Vector3(120.0, 18.0, -36.0)},
	{"id": "S9", "start": Vector3(120.0, 18.0, -36.0), "end": Vector3(172.0, 20.0, -36.0)},
	{"id": "S10", "start": Vector3(172.0, 20.0, -36.0), "end": Vector3(204.0, 21.2, -36.0)},
]

# Wall-, cliff-, or eave-mounted props (excluded from downward floor-seat raycast)
const WALL_OR_AIR_PROPS: Dictionary = {
	"HuanggeTree_CliffRoot": true,
	"HuanggeTree_WallSapling": true,
}

var _done: bool = false
var _frames: int = 0
var _level: Node3D = null
var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	var script_res: GDScript = load(LEVEL_SCRIPT_PATH) as GDScript
	if script_res != null:
		_level = script_res.new() as Node3D
		if _level != null:
			root.add_child(_level)


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		if detail.is_empty():
			print("[PASS] %s" % label)
		else:
			print("[PASS] %s — %s" % [label, detail])
	else:
		_failed += 1
		var msg: String = "%s — %s" % [label, detail] if not detail.is_empty() else label
		push_error("[FAIL] " + msg)
		print("[FAIL] " + msg)


func _find_by_name(node: Node, target: String) -> Node:
	if node.name == target:
		return node
	for ch: Node in node.get_children():
		var found: Node = _find_by_name(ch, target)
		if found != null:
			return found
	return null


func _compute_world_aabb(node: Node) -> AABB:
	var res: AABB = AABB()
	var has_aabb: bool = false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
				if not has_aabb:
					res = wa
					has_aabb = true
				else:
					res = res.merge(wa)
		for ch: Node in cur.get_children():
			stack.append(ch)
	return res


func _dist_to_seg_xz(p: Vector3, a: Vector3, b: Vector3) -> Dictionary:
	var pa: Vector2 = Vector2(p.x - a.x, p.z - a.z)
	var ba: Vector2 = Vector2(b.x - a.x, b.z - a.z)
	var denom: float = ba.length_squared()
	var t: float = 0.0 if denom < 1e-6 else clampf(pa.dot(ba) / denom, 0.0, 1.0)
	var closest_xz: Vector2 = Vector2(a.x, a.z) + ba * t
	var seg_y: float = lerpf(a.y, b.y, t)
	var dist_xz: float = Vector2(p.x, p.z).distance_to(closest_xz)
	return {"dist_xz": dist_xz, "seg_y": seg_y}


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < PHYSICS_WARMUP_FRAMES:
		return false
	if _done:
		return true
	_done = true
	_run_suite()
	if _level != null:
		_level.free()
	quit(0 if _failed == 0 else 1)
	return true


func _run_suite() -> void:
	print("=== CHONGQING PROP SCATTER GROUNDING & CLEARANCE REGRESSION TEST ===")

	_check(_level != null, "Instantiate PrologueImperialTower.gd")
	if _level == null:
		_print_summary()
		return

	# 1. Verify UrbanBotanicalPropsKit.glb exact mesh names & 12 MultiMesh batches (106 instances)
	var gltf: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	var glb_abs: String = ProjectSettings.globalize_path(KIT_GLB_PATH)
	var err: Error = gltf.append_from_file(glb_abs, state)
	var mesh_map: Dictionary = {}
	if err == OK:
		var kit_root: Node = gltf.generate_scene(state)
		if kit_root != null:
			PropManifest._collect_meshes(kit_root, mesh_map)
			kit_root.free()

	var missing_meshes: PackedStringArray = PackedStringArray()
	for pname: String in PropManifest.PROP_NAMES:
		if not mesh_map.has(pname):
			missing_meshes.append(pname)
	_check(
		err == OK and PropManifest.PROP_NAMES.size() == EXPECTED_BATCH_COUNT and missing_meshes.is_empty(),
		"UrbanBotanicalPropsKit.glb 12/12 exact mesh names",
		"found=%d/%d missing=%s" % [mesh_map.size(), EXPECTED_BATCH_COUNT, str(missing_meshes)]
	)

	var entries: Dictionary = PropManifest.get_scatter_entries()
	var total_instances: int = 0
	var live_mmi_batches: int = 0
	var live_mmi_instances: int = 0
	var leafy_trees := 0
	for pname: String in PropManifest.PROP_NAMES:
		var arr: Array = entries.get(pname, [])
		total_instances += arr.size()
		var mmi_node: Node = _find_by_name(_level, "MMI_" + pname)
		if mmi_node is MultiMeshInstance3D:
			var mmi: MultiMeshInstance3D = mmi_node as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.instance_count == arr.size():
				live_mmi_batches += 1
				live_mmi_instances += mmi.multimesh.instance_count
				if pname.begins_with("HuanggeTree_"):
					var tree_mesh := mmi.multimesh.mesh as ArrayMesh
					for surface in tree_mesh.get_surface_count():
						var mat := tree_mesh.surface_get_material(surface)
						if mat != null and mat.resource_name == "Mat_FoliageSunlit":
							var format := tree_mesh.surface_get_format(surface)
							if format & Mesh.ARRAY_FORMAT_COLOR and tree_mesh.surface_get_array_index_len(surface) > 30000:
								leafy_trees += arr.size()

	_check(leafy_trees == 21, "W22 curved foliage on all Huangge trees", "instances=%d" % leafy_trees)

	_check(
		entries.size() == EXPECTED_BATCH_COUNT and total_instances == EXPECTED_INSTANCE_COUNT,
		"Manifest batch & instance count",
		"batches=%d (expected %d), instances=%d (expected %d)" % [
			entries.size(), EXPECTED_BATCH_COUNT, total_instances, EXPECTED_INSTANCE_COUNT
		]
	)
	_check(
		live_mmi_batches == EXPECTED_BATCH_COUNT and live_mmi_instances == EXPECTED_INSTANCE_COUNT,
		"Live scene MultiMeshInstance3D population",
		"live_batches=%d/%d, live_instances=%d/%d" % [
			live_mmi_batches, EXPECTED_BATCH_COUNT, live_mmi_instances, EXPECTED_INSTANCE_COUNT
		]
	)

	# 2. Collect live world AABBs for the 6 context buildings in PrologueChongqingManifest
	var ctx_entries: Array[Dictionary] = WorldManifest.get_context_buildings()
	var ctx_aabbs: Array[Dictionary] = []
	for entry: Dictionary in ctx_entries:
		var bname: String = String(entry["name"])
		var bnode: Node = _find_by_name(_level, bname)
		if bnode != null:
			ctx_aabbs.append({"name": bname, "aabb": _compute_world_aabb(bnode)})
	_check(
		ctx_aabbs.size() == 6,
		"Context building AABBs resolved",
		"found=%d/6" % ctx_aabbs.size()
	)

	# 3. Audit every instance for centerline clearance, live Layer-1 grounding, and building collision
	var world_3d: World3D = _level.get_world_3d()
	_check(world_3d != null and world_3d.direct_space_state != null, "World3D physics space available")
	if world_3d == null or world_3d.direct_space_state == null:
		_print_summary()
		return
	var space: PhysicsDirectSpaceState3D = world_3d.direct_space_state

	var center_violations: PackedStringArray = PackedStringArray()
	var ground_violations: PackedStringArray = PackedStringArray()
	var bldg_violations: PackedStringArray = PackedStringArray()
	var ground_checked: int = 0
	var worst_center_dist: float = 1e9
	var worst_ground_dy: float = 0.0

	for pname: String in PropManifest.PROP_NAMES:
		var arr: Array = entries.get(pname, [])
		var is_wall_air: bool = WALL_OR_AIR_PROPS.has(pname)
		for idx: int in range(arr.size()):
			var xf: Transform3D = arr[idx]
			var p: Vector3 = xf.origin

			# 3A. Centerline clearance (< 1.30m horizontal XZ within vertical reach)
			var min_d: float = 1e9
			var min_seg: String = ""
			for seg: Dictionary in SEGMENTS:
				var r: Dictionary = _dist_to_seg_xz(p, seg["start"], seg["end"])
				var d_xz: float = float(r["dist_xz"])
				var sy: float = float(r["seg_y"])
				if d_xz < min_d and absf(p.y - sy) < VERTICAL_REACH_M:
					min_d = d_xz
					min_seg = String(seg["id"])
			if min_d < worst_center_dist:
				worst_center_dist = min_d
			if min_d < MIN_CENTERLINE_CLEARANCE_M:
				center_violations.append("%s[%d] pos=(%.2f,%.2f,%.2f) dist=%.2fm to %s" % [
					pname, idx, p.x, p.y, p.z, min_d, min_seg
				])

			# 3B. Live Layer-1 downward raycast grounding for ground-seated props
			if not is_wall_air:
				ground_checked += 1
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					Vector3(p.x, p.y + 1.8, p.z),
					Vector3(p.x, p.y - 3.5, p.z),
					WORLD_LAYER_MASK
				)
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty():
					ground_violations.append("%s[%d] pos=(%.2f,%.2f,%.2f) NO_GROUND" % [
						pname, idx, p.x, p.y, p.z
					])
				else:
					var hit_pos: Vector3 = hit["position"]
					var dy: float = absf(p.y - hit_pos.y)
					if dy > worst_ground_dy:
						worst_ground_dy = dy
					if dy > MAX_GROUND_DELTA_M:
						ground_violations.append("%s[%d] pos=(%.2f,%.2f,%.2f) ground_y=%.3f dy=%.3f" % [
							pname, idx, p.x, p.y, p.z, hit_pos.y, p.y - hit_pos.y
						])

			# 3C. Context building AABB intersection check
			for cb: Dictionary in ctx_aabbs:
				var aabb: AABB = cb["aabb"]
				if aabb.grow(BUILDING_CLEARANCE_PAD_M).has_point(p):
					bldg_violations.append("%s[%d] pos=(%.2f,%.2f,%.2f) inside %s" % [
						pname, idx, p.x, p.y, p.z, String(cb["name"])
					])

	_check(
		center_violations.is_empty(),
		"Zero S1..S10 centerline encroachments (< %.2fm)" % MIN_CENTERLINE_CLEARANCE_M,
		"checked=%d, violations=%d, min_dist=%.2fm%s" % [
			total_instances,
			center_violations.size(),
			worst_center_dist,
			"" if center_violations.is_empty() else " | " + ", ".join(center_violations),
		]
	)
	_check(
		ground_violations.is_empty(),
		"Zero floating/sunk ground props (|dy| <= %.2fm)" % MAX_GROUND_DELTA_M,
		"ground_checked=%d, violations=%d, max_abs_dy=%.3fm%s" % [
			ground_checked,
			ground_violations.size(),
			worst_ground_dy,
			"" if ground_violations.is_empty() else " | " + ", ".join(ground_violations),
		]
	)
	_check(
		bldg_violations.is_empty(),
		"Zero intersections with 6 context building AABBs",
		"checked=%d, violations=%d%s" % [
			total_instances,
			bldg_violations.size(),
			"" if bldg_violations.is_empty() else " | " + ", ".join(bldg_violations),
		]
	)

	_print_summary()


func _print_summary() -> void:
	print("--------------------------------------------------------------------")
	print("Summary: %d passed, %d failed" % [_passed, _failed])
	if _failed == 0:
		print("ALL PROLOGUE PROP SCATTER TESTS PASSED.")
	else:
		print("PROLOGUE PROP SCATTER TESTS FAILED.")
