@tool
class_name F24CablesRivetsMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F24 · 峡谷铁索吊桥与输水压力管 (S10-05，16×48×24m)
## 严格统一坐标系：X in [0..16m]、Y in [-8..+16m]、Z in [0..48m]。
## 大规模 MultiMeshInstance3D 批处理（铁索吊桥垂吊索 132 + 加劲桁架斜腹杆 128 = 260、
## 双列压力管铆钉环 46 + 法兰螺栓 276 + 青铜/红铜流向环 24 = 346、
## 管顶格栅护栏立柱 140+ + 每 4m 滑车标桩 24 + 沿桥煤气灯杆与灯罩 44+44 = 252+、
## 吊桥木板浅白踩道 80 + 白碱/铜锈垂痕路标 48 = 128，总合批 >= 980，全部强制 CAST_SHADOW_OFF），
## 全部材质由 F24Materials 供给，零黄漆。

const F24Materials := preload("res://levels/liminal_64/batch_03/f24/F24Materials.gd")

@export_enum("A_Canonical", "B_PressurizedH1C3", "C_RupturedWaterCurtain") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const BRIDGE_W := 16.0
const BRIDGE_L := 48.0
const DECK_BASE_Y := 4.0
const PIPE_CENTER_Y := 3.6
const PIPE_CATWALK_Y := 4.65

var _hanger_transforms: Array[Transform3D] = []
var _truss_diag_transforms: Array[Transform3D] = []
var _pipe_ring_transforms: Array[Transform3D] = []
var _flange_bolt_transforms: Array[Transform3D] = []
var _flow_ring_transforms: Array[Transform3D] = []
var _catwalk_post_transforms: Array[Transform3D] = []
var _trolley_stake_transforms: Array[Transform3D] = []
var _lamp_post_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []
var _pale_plank_transforms: Array[Transform3D] = []
var _stain_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(BRIDGE_W, 0.0),
		Vector2(BRIDGE_W, BRIDGE_L),
		Vector2(0.0, BRIDGE_L),
	])

func _catenary_y(z: float) -> float:
	var u: float = clampf((z - 24.0) / 16.0, -1.0, 1.0)
	return 6.2 + 6.0 * (u * u)

func _deck_y(z: float) -> float:
	if variant_mode == 1 and z >= 18.0 and z <= 30.0:
		return DECK_BASE_Y + 2.0
	return DECK_BASE_Y

func rebuild() -> void:
	_clear_generated()
	_hanger_transforms.clear()
	_truss_diag_transforms.clear()
	_pipe_ring_transforms.clear()
	_flange_bolt_transforms.clear()
	_flow_ring_transforms.clear()
	_catwalk_post_transforms.clear()
	_trolley_stake_transforms.clear()
	_lamp_post_transforms.clear()
	_lamp_globe_transforms.clear()
	_pale_plank_transforms.clear()
	_stain_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF24CablesAndRivets"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_bridge_hangers_and_truss_diagonals()
	_collect_penstock_rings_bolts_and_flow_bands()
	_collect_catwalk_posts_trolley_stakes_and_lamps()
	_collect_pale_planks_and_verdigris_stains()

	_build_hero_brass_relief_valves(root)
	if variant_mode == 2:
		_build_variant_c_water_curtains(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF24CablesAndRivets":
			remove_child(child)
			child.queue_free()

# ── 1. 铁索吊桥垂吊索（132）与加劲桁架斜腹杆（128）= 260 实例（沿 x=2.0/5.0, Z in [8..40]） ──

func _collect_bridge_hangers_and_truss_diagonals() -> void:
	# 垂吊索：33 节点（1m 间距）× 2 侧 × 2 分段 = 132 实例
	for i in range(33):
		var z: float = 8.0 + float(i) * 1.0
		var cy: float = _catenary_y(z)
		var dy: float = _deck_y(z)
		var span_h: float = maxf(1.2, cy - dy)
		for bx: float in [2.0, 5.0]:
			var sway: float = 0.0
			if variant_mode == 2 and absf(z - 24.0) < 7.0:
				sway = -0.10 # 变体 C 侧喷水幕冲击使垂吊索微偏
			var b_top := Basis(Vector3.FORWARD, sway).scaled(Vector3(1.0, maxf(0.4, span_h * 0.52), 1.0))
			var b_bot := Basis(Vector3.FORWARD, sway).scaled(Vector3(1.0, maxf(0.4, span_h * 0.48), 1.0))
			_hanger_transforms.append(Transform3D(b_top, Vector3(bx, dy + span_h * 0.74, z)))
			_hanger_transforms.append(Transform3D(b_bot, Vector3(bx, dy + span_h * 0.24, z)))

	# 加劲桁架斜腹杆：32 节间 × 2 侧 × 2 交叉斜杆 = 128 实例
	for i in range(32):
		var zm: float = 8.5 + float(i) * 1.0
		var dy: float = _deck_y(zm)
		for bx: float in [2.0, 5.0]:
			for diag_sign: float in [-1.0, 1.0]:
				var rot := Basis(Vector3.RIGHT, diag_sign * 0.68)
				_truss_diag_transforms.append(Transform3D(rot, Vector3(bx, dy + 0.62, zm)))

# ── 2. 双列压力管铆钉环（46）、法兰螺栓（276）与青铜/红铜流向环（24）= 346 实例（沿 x=10.8/13.2, Z in [2..46]） ──

func _collect_penstock_rings_bolts_and_flow_bands() -> void:
	var pipe_xs: Array[float] = [10.8, 13.2]
	var pipe_r := 0.88

	# 23 道法兰铆钉环（每 2m 一道）× 2 列管道 = 46 环；每环 6 枚周向法兰螺栓 = 276 枚
	for i in range(23):
		var z: float = 2.0 + float(i) * 2.0
		for px: float in pipe_xs:
			var ring_rot := Basis(Vector3.RIGHT, PI * 0.5)
			_pipe_ring_transforms.append(Transform3D(ring_rot, Vector3(px, PIPE_CENTER_Y, z)))
			for bi in range(6):
				var ang: float = float(bi) * TAU / 6.0 + 0.25
				var bx: float = px + cos(ang) * (pipe_r + 0.06)
				var by: float = PIPE_CENTER_Y + sin(ang) * (pipe_r + 0.06)
				var b_rot := Basis(Vector3.RIGHT, PI * 0.5)
				_flange_bolt_transforms.append(Transform3D(b_rot, Vector3(bx, by, z)))

	# 青铜/红铜流向环：每 4m 一道（Z=2..46 共 12 处）× 2 列管道 = 24 环
	for i in range(12):
		var z: float = 2.0 + float(i) * 4.0 + 0.45
		for px: float in pipe_xs:
			var ring_rot := Basis(Vector3.RIGHT, PI * 0.5)
			_flow_ring_transforms.append(Transform3D(ring_rot, Vector3(px, PIPE_CENTER_Y, z)))

# ── 3. 管顶格栅护栏立柱（140+）、每 4m 滑车标桩（24）与沿桥煤气灯杆/灯罩（44+44）= 252+ 实例 ──

func _collect_catwalk_posts_trolley_stakes_and_lamps() -> void:
	# 管顶检修格栅护栏立柱（沿 X=9.7 与 X=14.3，Z in [2..46]，在 Z=12/24/36 留 1.6m 跨越开口）
	var post_steps := 76
	for i in range(post_steps):
		var z: float = lerpf(2.0, 46.0, float(i) / float(post_steps - 1))
		if absf(z - 12.0) < 0.80 or absf(z - 24.0) < 0.80 or absf(z - 36.0) < 0.80:
			continue
		for cx: float in [9.7, 14.3]:
			_catwalk_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(cx, PIPE_CATWALK_Y + 0.56, z)))

	# 每 4m 管顶气动滑车标桩（Z=2..46 共 12 处 × 2 侧 = 24 根）
	for i in range(12):
		var z: float = 2.0 + float(i) * 4.0
		for sx: float in [9.55, 14.45]:
			_trolley_stake_transforms.append(Transform3D(Basis.IDENTITY, Vector3(sx, PIPE_CATWALK_Y + 0.42, z)))

	# 沿铁索吊桥（16 排 × 2 侧 = 32）+ 沿压力管顶格栅中轴（12 盏）= 44 杆 + 44 罩
	for i in range(16):
		var z: float = lerpf(4.0, 44.0, float(i) / 15.0)
		var dy: float = _deck_y(z)
		for lx: float in [1.85, 5.15]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, dy + 1.38, z)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, dy + 2.78, z)))
	for i in range(12):
		var z: float = 2.0 + float(i) * 4.0
		_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(12.0, PIPE_CATWALK_Y + 1.38, z)))
		_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(12.0, PIPE_CATWALK_Y + 2.78, z)))

# ── 4. 吊桥木板浅白踩道（80）与白碱/铜锈垂痕路标（48）= 128 实例 ────────────────────────────

func _collect_pale_planks_and_verdigris_stains() -> void:
	# 吊桥中央浅白磨损踩道木板（沿 X=3.5, Z=4..44 共 80 块，抬升 16mm 防 z-fighting，零黄漆）
	for i in range(80):
		var z: float = lerpf(4.2, 43.8, float(i) / 79.0)
		var dy: float = _deck_y(z)
		_pale_plank_transforms.append(Transform3D(Basis.IDENTITY, Vector3(3.5, dy + 0.016, z)))

	# 压力管铆钉缝白碱水渍与铜锈垂痕路标（24 处 × 2 列管 = 48 条，标定可踩管墩与攀爬位）
	for i in range(24):
		var z: float = lerpf(3.0, 45.0, float(i) / 23.0)
		for px: float in [10.8, 13.2]:
			var face_x: float = px - 0.89 if px < 12.0 else px + 0.89
			_stain_transforms.append(Transform3D(Basis.IDENTITY, Vector3(face_x, PIPE_CENTER_Y - 0.35, z)))

# ── 5. 黄铜泄压阀与白瓷压力表站（L=88 交互高光）及变体 C 高压侧喷水幕 ────────────────────────

func _build_hero_brass_relief_valves(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroBrassReliefValves"
	parent.add_child(group)

	for vz: float in [12.0, 24.0, 36.0]:
		var vn := Node3D.new()
		vn.name = "BrassReliefValve_Z%d" % int(vz)
		vn.position = Vector3(12.0, PIPE_CATWALK_Y, vz)
		group.add_child(vn)

		_add_cyl(vn, "ValveBody", 0.22, 0.88, Vector3(0.0, 0.44, 0.0), Vector3.ZERO, F24Materials.black_steel_cable_and_pipe(), false)
		_add_cyl(vn, "BrassStem", 0.055, 0.46, Vector3(0.0, 1.05, 0.0), Vector3.ZERO, F24Materials.brass_relief_valve(), false)
		for sp_i in range(4):
			var ang: float = float(sp_i) * PI * 0.25
			_add_box(vn, "WheelSpoke_%d" % sp_i, Vector3(0.86, 0.05, 0.05), Vector3(0.0, 1.26, 0.0), Vector3(0.0, ang, 0.0), F24Materials.brass_relief_valve(), false)
		for seg_i in range(8):
			var ang: float = float(seg_i) * TAU / 8.0
			_add_box(vn, "WheelRim_%d" % seg_i, Vector3(0.068, 0.068, 0.35), Vector3(cos(ang) * 0.43, 1.26, sin(ang) * 0.43), Vector3(0.0, -ang, 0.0), F24Materials.brass_relief_valve(), false)
		# 白瓷/亮钢压力表盘
		_add_cyl(vn, "PressureDial", 0.16, 0.06, Vector3(-0.34, 0.96, 0.0), Vector3(0.0, 0.0, PI * 0.5), F24Materials.brushed_steel_tread(), false)

func _build_variant_c_water_curtains(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "VariantC_RupturedWaterCurtains"
	parent.add_child(group)

	for wz: float in [18.0, 24.0, 30.0]:
		_add_box(
			group,
			"RuptureWaterJet_Z%d" % int(wz),
			Vector3(4.8, 1.85, 0.28),
			Vector3(7.6, PIPE_CENTER_Y + 0.15, wz),
			Vector3(0.0, 0.0, 0.12),
			F24Materials.high_pressure_water_jet(),
			false
		)

# ── 6. MultiMeshInstance3D 统一提交（全部强制 CAST_SHADOW_OFF，总实例 >= 980） ─────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var hanger_mesh := CylinderMesh.new()
	hanger_mesh.top_radius = 0.028
	hanger_mesh.bottom_radius = 0.028
	hanger_mesh.height = 1.0
	hanger_mesh.radial_segments = 6
	_spawn_mm(parent, "BridgeHangerCables_MultiMesh", hanger_mesh, F24Materials.black_steel_cable_and_pipe(), _hanger_transforms)

	var diag_mesh := BoxMesh.new()
	diag_mesh.size = Vector3(0.065, 1.38, 0.065)
	_spawn_mm(parent, "StiffeningTrussDiagonals_MultiMesh", diag_mesh, F24Materials.black_steel_cable_and_pipe(), _truss_diag_transforms)

	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.96
	ring_mesh.bottom_radius = 0.96
	ring_mesh.height = 0.16
	ring_mesh.radial_segments = 14
	_spawn_mm(parent, "PipeRivetRings_MultiMesh", ring_mesh, F24Materials.black_steel_cable_and_pipe(), _pipe_ring_transforms)

	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.042
	bolt_mesh.bottom_radius = 0.048
	bolt_mesh.height = 0.24
	bolt_mesh.radial_segments = 6
	_spawn_mm(parent, "FlangeBolts_MultiMesh", bolt_mesh, F24Materials.brushed_steel_tread(), _flange_bolt_transforms)

	var flow_mesh := CylinderMesh.new()
	flow_mesh.top_radius = 0.93
	flow_mesh.bottom_radius = 0.93
	flow_mesh.height = 0.28
	flow_mesh.radial_segments = 14
	_spawn_mm(parent, "CopperFlowRings_MultiMesh", flow_mesh, F24Materials.bronze_copper_flow_ring(), _flow_ring_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.038
	post_mesh.bottom_radius = 0.050
	post_mesh.height = 1.12
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "PipeCatwalkStanchions_MultiMesh", post_mesh, F24Materials.black_steel_cable_and_pipe(), _catwalk_post_transforms)

	var stake_mesh := BoxMesh.new()
	stake_mesh.size = Vector3(0.12, 0.84, 0.12)
	_spawn_mm(parent, "TrolleyMarkerStakes_MultiMesh", stake_mesh, F24Materials.brass_relief_valve(), _trolley_stake_transforms)

	var lamp_post_mesh := CylinderMesh.new()
	lamp_post_mesh.top_radius = 0.055
	lamp_post_mesh.bottom_radius = 0.095
	lamp_post_mesh.height = 2.76
	lamp_post_mesh.radial_segments = 8
	_spawn_mm(parent, "BridgeGasLampPosts_MultiMesh", lamp_post_mesh, F24Materials.black_steel_cable_and_pipe(), _lamp_post_transforms)

	var lamp_globe_mesh := SphereMesh.new()
	lamp_globe_mesh.radius = 0.19
	lamp_globe_mesh.height = 0.40
	lamp_globe_mesh.radial_segments = 8
	lamp_globe_mesh.rings = 6
	_spawn_mm(parent, "BridgeGasLampGlobes_MultiMesh", lamp_globe_mesh, F24Materials.anchor_gaslamp_glow(), _lamp_globe_transforms)

	var plank_mesh := BoxMesh.new()
	plank_mesh.size = Vector3(1.15, 0.024, 0.34)
	_spawn_mm(parent, "BridgePaleTreadPlanks_MultiMesh", plank_mesh, F24Materials.brushed_steel_tread(), _pale_plank_transforms)

	var stain_mesh := BoxMesh.new()
	stain_mesh.size = Vector3(0.03, 1.35, 0.38)
	_spawn_mm(parent, "VerdigrisAlkaliStains_MultiMesh", stain_mesh, F24Materials.verdigris_alkali_stain(), _stain_transforms)

func _spawn_mm(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, xforms: Array[Transform3D]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _add_box(parent: Node3D, node_name: String, sz: Vector3, pos: Vector3, rot: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, radius: float, height: float, pos: Vector3, rot: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
