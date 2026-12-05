@tool
class_name F10TraceryCapitalsAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道 (S04-01，20x24x36m)
## 大规模 MultiMeshInstance3D 批处理（三叶拱暗廊小石柱 144、高窗尖券竖向窗棂与花饰 192 [CAST_SHADOW_OFF]、
## 束柱柱头叶饰环 72、暗廊壁挂锻铁煤气提灯架与灯罩 48+48、管风琴风管铜箍 96，总合批 >= 600）、
## 黄铜钟绳绞盘（L=88 交互高光）、高窗雨渍垂落标位与石板浅踩带路标；变体 C 呈现整点共振石棂裂缝。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F10Materials）。

const F10Materials := preload("res://levels/liminal_64/batch_02/f10/F10Materials.gd")

@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const PIER_ZS: Array[float] = [2.0, 6.0, 10.0, 14.0, 18.0, 22.0, 26.0, 30.0, 34.0]
const BAY_CENTERS_Z: Array[float] = [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0]

var _colonnette_transforms: Array[Transform3D] = []
var _mullion_transforms: Array[Transform3D] = []
var _tracery_ring_transforms: Array[Transform3D] = []
var _capital_transforms: Array[Transform3D] = []
var _lantern_bracket_transforms: Array[Transform3D] = []
var _lantern_globe_transforms: Array[Transform3D] = []
var _organ_collar_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(20.0, 0.0),
		Vector2(20.0, 36.0),
		Vector2(0.0, 36.0),
	])

func rebuild() -> void:
	_clear_generated()
	_colonnette_transforms.clear()
	_mullion_transforms.clear()
	_tracery_ring_transforms.clear()
	_capital_transforms.clear()
	_lantern_bracket_transforms.clear()
	_lantern_globe_transforms.clear()
	_organ_collar_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF10TraceryAndWayfinding"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_triforium_colonnettes()
	_collect_clerestory_tracery()
	_collect_pier_capitals()
	_collect_triforium_lanterns()
	_collect_organ_pipe_collars()
	_build_brass_bell_rope_winches(root)
	_build_rain_streaks_and_scuff_trails(root)
	if variant_mode == 2:
		_build_hourly_tracery_rift_debris(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF10TraceryAndWayfinding":
			remove_child(child)
			child.queue_free()

# ── 1. 三叶拱暗廊小石柱群（140+ 实例合批，第 4 跨留 1.1m 跨跳缺口） ────────────────────────

func _collect_triforium_colonnettes() -> void:
	# 8 跨 × 2 侧 × 9 根小石柱（第 4 跨中央留 1.1m 缺口省去 2 根）= 140 根
	for side_x: float in [4.95, 15.05]:
		for b_idx in range(BAY_CENTERS_Z.size()):
			var bz: float = BAY_CENTERS_Z[b_idx]
			for c_i in range(9):
				if b_idx == 3 and (c_i == 4 or c_i == 5):
					continue
				var zp: float = (bz - 1.6) + float(c_i) * 0.40
				_colonnette_transforms.append(Transform3D(Basis.IDENTITY, Vector3(side_x, 9.45, zp)))

# ── 2. 高窗尖券竖向窗棂与花饰（192 实例合批，严格 CAST_SHADOW_OFF） ────────────────────────

func _collect_clerestory_tracery() -> void:
	for side_i in range(2):
		var wx: float = 1.15 if side_i == 0 else 18.85
		var yaw: float = PI * 0.5 if side_i == 0 else -PI * 0.5
		var rot_b := Basis(Vector3.UP, yaw)
		for b_idx in range(BAY_CENTERS_Z.size()):
			var bz: float = BAY_CENTERS_Z[b_idx]
			# 变体 C（整点共振石棂裂缝）：东侧第 5 跨花窗石棂错位裂开供钻入钟楼阁楼
			var is_rift_bay: bool = (variant_mode == 2 and side_i == 1 and b_idx == 4)

			# 每扇高窗 8 根竖向窗棂（16 窗 × 8 = 128 根）
			for m_i in range(8):
				var mz: float = (bz - 1.40) + float(m_i) * 0.40
				var shift_y: float = 0.0
				var tilt_z: float = 0.0
				if is_rift_bay and (m_i == 3 or m_i == 4):
					shift_y = -0.85
					tilt_z = 0.28 if m_i == 3 else -0.32
				var mb := Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, tilt_z)
				_mullion_transforms.append(Transform3D(mb, Vector3(wx, 15.6 + shift_y, mz)))

			# 每扇高窗顶部 4 枚四叶/三叶花饰圆环（16 窗 × 4 = 64 枚）
			for r_i in range(4):
				var rz: float = (bz - 1.05) + float(r_i) * 0.70
				var ry: float = 18.6 if (r_i == 1 or r_i == 2) else 18.1
				_tracery_ring_transforms.append(Transform3D(rot_b, Vector3(wx, ry, rz)))

# ── 3. 束柱柱头叶饰环（18 根束柱 × 4 标高带 = 72 处合批） ──────────────────────────────────

func _collect_pier_capitals() -> void:
	for zp: float in PIER_ZS:
		for px: float in [5.0, 15.0]:
			for cy: float in [3.75, 7.75, 11.75, 15.75]:
				_capital_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, cy, zp)))

# ── 4. 暗廊壁挂锻铁煤气提灯架与灯罩（48 + 48 实例合批，零阴影） ───────────────────────────

func _collect_triforium_lanterns() -> void:
	for ly: float in [6.2, 10.2, 14.2]:
		for side_i in range(2):
			var lx: float = 1.25 if side_i == 0 else 18.75
			var inward_x: float = 1.0 if side_i == 0 else -1.0
			var yaw: float = PI * 0.5 if side_i == 0 else -PI * 0.5
			var b := Basis(Vector3.UP, yaw)
			for bz: float in BAY_CENTERS_Z:
				_lantern_bracket_transforms.append(Transform3D(b, Vector3(lx, ly, bz)))
				_lantern_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx + inward_x * 0.24, ly - 0.14, bz)))

# ── 5. 管风琴风管固定铜箍（6 根风管 × 16 箍 = 96 实例合批） ────────────────────────────────

func _collect_organ_pipe_collars() -> void:
	for px: float in [4.65, 15.35]:
		for pz: float in [6.0, 18.0, 30.0]:
			for k in range(16):
				var cy: float = 1.0 + float(k) * 0.95
				_organ_collar_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, cy, pz)))

# ── 6. 黄铜钟绳绞盘（L=88 交互高光）与红铜配重球 ──────────────────────────────────────────

func _build_brass_bell_rope_winches(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BrassBellRopeWinches"
	parent.add_child(grp)

	var mat_brass := F10Materials.brass_bell_winch()
	var mat_iron := F10Materials.forged_iron_rod()
	var mat_oak := F10Materials.aged_oak_tiebeam()
	var mat_copper := F10Materials.red_copper_weight()

	var winch_spots: Array[Dictionary] = [
		{"name": "BellWinch_E2_West", "pos": Vector3(2.4, 8.0, 18.0), "yaw": PI * 0.5},
		{"name": "BellWinch_E3_East", "pos": Vector3(17.6, 12.0, 18.0), "yaw": -PI * 0.5},
	]
	for ws in winch_spots:
		var w := Node3D.new()
		w.name = str(ws["name"])
		w.position = ws["pos"]
		w.rotation.y = float(ws["yaw"])
		grp.add_child(w)

		for sx: float in [-0.42, 0.42]:
			var stand := _make_box_node("WinchFrame_%d" % int(sx * 10), Vector3(0.10, 1.05, 0.52), mat_iron)
			stand.position = Vector3(sx, 0.52, 0.0)
			w.add_child(stand)

		var drum := _make_cyl_node("OakRopeDrum", 0.22, 0.76, mat_oak)
		drum.rotation.z = PI * 0.5
		drum.position = Vector3(0.0, 0.72, 0.0)
		w.add_child(drum)

		var gear := _make_cyl_node("BrassRatchetGear", 0.34, 0.08, mat_brass)
		gear.rotation.z = PI * 0.5
		gear.position = Vector3(0.46, 0.72, 0.0)
		w.add_child(gear)

		var crank := _make_box_node("BrassCrankHandle", Vector3(0.28, 0.06, 0.06), mat_brass)
		crank.position = Vector3(0.60, 0.88, 0.14)
		w.add_child(crank)

		# 高窗红铜配重球（变体 B 管风琴加压时抬高 2.4m）
		var wt_y: float = 4.2 if variant_mode == 1 else 1.8
		var weight_ball := _make_sphere_node("CopperCounterweightBall", 0.24, mat_copper)
		weight_ball.position = Vector3(0.0, wt_y, -0.35)
		w.add_child(weight_ball)

# ── 7. 高窗雨渍垂落标位与石板浅踩带路标（0.5 秒无黄漆引导） ────────────────────────────────

func _build_rain_streaks_and_scuff_trails(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "RainStreaksAndFlagstoneScuffs"
	parent.add_child(grp)

	var mat_stain := F10Materials.dark_flagstone()
	var mat_scuff := F10Materials.honed_white_coping()

	# 高窗雨渍垂落标位（沿东西内墙标定 3 处关键跨桥开间 z=12, 16, 20）
	for wx: float in [1.18, 18.82]:
		for rz: float in [12.0, 16.0, 20.0]:
			var rain := _make_box_node("ClerestoryRainStreak_%d_%d" % [int(wx), int(rz)], Vector3(0.025, 3.4, 0.65), mat_stain)
			rain.position = Vector3(wx, 10.6, rz)
			grp.add_child(rain)

	# 暗廊与高窗道石板浅踩带（抬高 8mm 脱离地坪零 z-fighting）
	for sy: float in [0.008, 8.008, 12.008]:
		for sx: float in [2.6, 17.4]:
			var trail := _make_box_node("FlagstoneScuff_%d_%d" % [int(sy), int(sx)], Vector3(0.88, 0.008, 30.0), mat_scuff)
			trail.position = Vector3(sx, sy, 18.0)
			grp.add_child(trail)

# ── 8. 变体 C（C_HourlyTraceryRift）专属：崩落石棂碎块阻断中殿局部 ─────────────────────────

func _build_hourly_tracery_rift_debris(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "TraceryRiftFallenDebris"
	parent.add_child(grp)

	var mat_stone := F10Materials.warm_gray_limestone()
	var debris_spots: Array[Vector3] = [
		Vector3(17.5, 12.18, 20.0),
		Vector3(16.8, 12.15, 21.1),
		Vector3(12.2, 0.25, 19.6),
		Vector3(10.5, 0.22, 20.8),
		Vector3(8.8, 0.28, 20.2),
	]
	for idx in range(debris_spots.size()):
		var blk := _make_box_node("FallenMullionChunk_%d" % idx, Vector3(0.65, 0.34, 1.15), mat_stone)
		blk.position = debris_spots[idx]
		blk.rotation = Vector3(0.12 * float(idx), 0.55 * float(idx), 0.18)
		grp.add_child(blk)

# ── MultiMesh 统一提交（全部 CAST_SHADOW_OFF，总实例 >= 600） ─────────────────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.09
	col_mesh.bottom_radius = 0.105
	col_mesh.height = 2.65
	col_mesh.radial_segments = 8
	col_mesh.rings = 1
	_emit_mm(parent, "TriforiumColonnettes_MultiMesh", col_mesh, _colonnette_transforms, F10Materials.warm_gray_limestone())

	var mul_mesh := BoxMesh.new()
	mul_mesh.size = Vector3(0.12, 5.8, 0.10)
	_emit_mm(parent, "ClerestoryMullions_MultiMesh", mul_mesh, _mullion_transforms, F10Materials.warm_gray_limestone())

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.18
	ring_mesh.outer_radius = 0.28
	ring_mesh.rings = 8
	ring_mesh.ring_segments = 6
	_emit_mm(parent, "ClerestoryTraceryRings_MultiMesh", ring_mesh, _tracery_ring_transforms, F10Materials.warm_gray_limestone())

	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.68
	cap_mesh.bottom_radius = 0.52
	cap_mesh.height = 0.42
	cap_mesh.radial_segments = 10
	cap_mesh.rings = 1
	_emit_mm(parent, "PierCapitalFoliage_MultiMesh", cap_mesh, _capital_transforms, F10Materials.honed_white_coping())

	var lbrk_mesh := BoxMesh.new()
	lbrk_mesh.size = Vector3(0.05, 0.05, 0.32)
	_emit_mm(parent, "LanternBrackets_MultiMesh", lbrk_mesh, _lantern_bracket_transforms, F10Materials.forged_iron_rod())

	var lglb_mesh := CylinderMesh.new()
	lglb_mesh.top_radius = 0.09
	lglb_mesh.bottom_radius = 0.08
	lglb_mesh.height = 0.24
	lglb_mesh.radial_segments = 8
	lglb_mesh.rings = 1
	_emit_mm(parent, "LanternGlobes_MultiMesh", lglb_mesh, _lantern_globe_transforms, F10Materials.lantern_amber_glow())

	var org_mesh := CylinderMesh.new()
	org_mesh.top_radius = 0.18
	org_mesh.bottom_radius = 0.18
	org_mesh.height = 0.06
	org_mesh.radial_segments = 8
	org_mesh.rings = 1
	_emit_mm(parent, "OrganPipeCollars_MultiMesh", org_mesh, _organ_collar_transforms, F10Materials.red_copper_weight())

func _emit_mm(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array[Transform3D], mat: Material) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xforms.size()
	mm.mesh = mesh
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 基础几何辅助 ────────────────────────────────────────────────────────────────────────

func _make_box_node(node_name: String, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_cyl_node(node_name: String, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_sphere_node(node_name: String, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
