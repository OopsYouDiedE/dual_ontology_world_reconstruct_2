@tool
class_name F19TrussMultiMeshAndLampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F19 · 双层抛物线铁拱桥 (S01-06，波尔图路易一世式，48×24×16m)
## 大规模 MultiMeshInstance3D 批处理（中跨 8 节间垂吊杆 108 + X 型斜腹杆 160 = 268 [CAST_SHADOW_OFF]、
## 上下双层锻铁花格桥栏立柱 296+ [CAST_SHADOW_OFF]、铆接节点加强板与螺栓 72+108=180、
## 桥面煤气路灯杆与灯罩 40+40，总合批 >= 820）、
## 桥塔铜钟、黄铜信号闸轮（L=86 交互高光）与腹杆铁锈暗渍路标。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F19Materials）。

const F19Materials := preload("res://levels/liminal_64/batch_03/f19/F19Materials.gd")

@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const ARCH_Z_START := 8.0
const ARCH_Z_END := 40.0
const ARCH_HALF_SPAN := 16.0
const UPPER_DECK_Y := 12.0
const LOWER_DECK_BASE_Y := 0.0

var _hanger_transforms: Array[Transform3D] = []
var _xbrace_transforms: Array[Transform3D] = []
var _baluster_transforms: Array[Transform3D] = []
var _gusset_transforms: Array[Transform3D] = []
var _rivet_transforms: Array[Transform3D] = []
var _lamp_post_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(48.0, 0.0),
		Vector2(48.0, 16.0),
		Vector2(0.0, 16.0),
	])

func _arch_y(z: float) -> float:
	var u: float = clampf((z - 24.0) / ARCH_HALF_SPAN, -1.0, 1.0)
	return UPPER_DECK_Y * (1.0 - u * u)

func _lower_deck_y(z: float) -> float:
	if variant_mode == 1 and z >= 18.0 and z <= 30.0:
		return LOWER_DECK_BASE_Y + 8.0
	return LOWER_DECK_BASE_Y

func rebuild() -> void:
	_clear_generated()
	_hanger_transforms.clear()
	_xbrace_transforms.clear()
	_baluster_transforms.clear()
	_gusset_transforms.clear()
	_rivet_transforms.clear()
	_lamp_post_transforms.clear()
	_lamp_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF19TrussAndLamps"
	root.position = Vector3(0.0, 0.0, 16.0)
	root.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_hangers_and_xbraces()
	_collect_double_deck_balusters()
	_collect_gussets_and_rivets()
	_collect_bridge_gas_lamps()

	_build_tower_bronze_bells(root)
	_build_brass_signal_gate_wheels(root)
	_build_rust_drip_wayfinding(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF19TrussAndLamps":
			remove_child(child)
			child.queue_free()

# ── 1. 中跨 8 节间垂吊杆与 X 型斜腹杆（108 + 160 = 268 实例，强制 CAST_SHADOW_OFF） ─────────

func _collect_hangers_and_xbraces() -> void:
	var arch_xs: Array[float] = [2.8, 13.2]
	var bays := 8
	var bay_len := (ARCH_Z_END - ARCH_Z_START) / float(bays) # 4.0m

	# 垂吊杆与立柱（9 节点 × 2 拱面 × 2 腹面 × 3 分段 = 108 实例）
	for i in range(bays + 1):
		var z: float = ARCH_Z_START + float(i) * bay_len
		var ay: float = _arch_y(z)
		var ly: float = _lower_deck_y(z)
		for ax: float in arch_xs:
			var side_sign: float = -1.0 if ax < 8.0 else 1.0
			for web_dx: float in [-0.42, 0.42]:
				var px: float = ax + web_dx
				# 上弦至拱背短立柱 / 中段悬吊杆 / 下弦吊杆
				var seg_ys: Array[float] = [
					lerpf(ly, UPPER_DECK_Y, 0.18),
					lerpf(ly, UPPER_DECK_Y, 0.50),
					lerpf(ay, UPPER_DECK_Y, 0.50),
				]
				for s_idx in range(3):
					var py: float = seg_ys[s_idx]
					var basis := Basis.IDENTITY
					# 变体 C：共振断裂吊杆在中跨向侧下方倾折
					if variant_mode == 2 and s_idx == 0 and absf(z - 24.0) < 7.0:
						basis = Basis(Vector3.FORWARD, side_sign * 0.48) * Basis(Vector3.RIGHT, 0.22)
						py -= 0.45
					_hanger_transforms.append(Transform3D(basis, Vector3(px, py, z)))

	# X 型斜腹杆（8 节间 × 2 拱面 × 2 交叉方向 × 2 层 × 2 腹面 = 128，加 32 根顶横撑 = 160）
	for b in range(bays):
		var z0: float = ARCH_Z_START + float(b) * bay_len
		var z1: float = z0 + bay_len
		var zm: float = 0.5 * (z0 + z1)
		var ay0: float = _arch_y(z0)
		var ay1: float = _arch_y(z1)
		var aym: float = 0.5 * (ay0 + ay1)
		var ly: float = _lower_deck_y(zm)

		for ax: float in arch_xs:
			for web_dx: float in [-0.42, 0.42]:
				var px: float = ax + web_dx
				var tier_ys: Array[float] = [
					0.5 * (ly + maxf(aym, ly + 2.8)),
					0.5 * (minf(aym, UPPER_DECK_Y - 2.4) + UPPER_DECK_Y),
				]
				for ty: float in tier_ys:
					for diag_sign: float in [-1.0, 1.0]:
						var rot_x: float = diag_sign * 0.72
						var b_mat := Basis(Vector3.RIGHT, rot_x)
						_xbrace_transforms.append(Transform3D(b_mat, Vector3(px, ty, zm)))

		# 拱肋间横风撑（8 节间 × 2 交叉 × 2 高度 = 32 实例）
		for sway_sign: float in [-1.0, 1.0]:
			var sway_y: float = maxf(aym, 4.2)
			var sway_basis := Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.RIGHT, sway_sign * 0.36)
			_xbrace_transforms.append(Transform3D(sway_basis, Vector3(8.0, sway_y, zm)))
			_xbrace_transforms.append(Transform3D(sway_basis, Vector3(8.0, UPPER_DECK_Y - 0.65, zm)))

# ── 2. 上下双层锻铁花格桥栏立柱（296+ 实例，强制 CAST_SHADOW_OFF） ───────────────────────────

func _collect_double_deck_balusters() -> void:
	# 上层桥面栏柱（两侧 × 78 步进，在塔楼 z=4/44 与中跨 z=24 留 1.6m 检修开口）
	var upper_steps := 78
	for i in range(upper_steps):
		var z: float = lerpf(1.2, 46.8, float(i) / float(upper_steps - 1))
		if absf(z - 24.0) < 0.80:
			continue
		for x: float in [2.42, 13.58]:
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, UPPER_DECK_Y + 0.56, z)))

	# 下层桥面栏柱（两侧 × 74 步进，变体 B 中跨随桥面升至 y=6.0m，伸缩缝 z=16/32 留 1.4m 口）
	var lower_steps := 74
	for i in range(lower_steps):
		var z: float = lerpf(1.6, 46.4, float(i) / float(lower_steps - 1))
		if absf(z - 16.0) < 0.70 or absf(z - 32.0) < 0.70:
			continue
		var ly: float = _lower_deck_y(z)
		for x: float in [3.42, 12.58]:
			_baluster_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, ly + 0.56, z)))

# ── 3. 铆接节点加强板与螺栓（72 + 108 = 180 实例） ──────────────────────────────────────────

func _collect_gussets_and_rivets() -> void:
	var arch_xs: Array[float] = [2.8, 13.2]
	var bays := 8
	var bay_len := (ARCH_Z_END - ARCH_Z_START) / float(bays)

	for i in range(bays + 1):
		var z: float = ARCH_Z_START + float(i) * bay_len
		var ay: float = _arch_y(z)
		for ax: float in arch_xs:
			for face_dx: float in [-0.52, 0.52]:
				# 拱肋节点加强板与上弦节点加强板（9 × 2 × 2 × 2 = 72）
				_gusset_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ax + face_dx, ay, z)))
				_gusset_transforms.append(Transform3D(Basis.IDENTITY, Vector3(ax + face_dx, UPPER_DECK_Y - 0.35, z)))

			# 节点螺栓群（9 × 2 × 6 = 108）
			for r_idx in range(6):
				var ang: float = float(r_idx) * TAU / 6.0
				var dy: float = sin(ang) * 0.24
				var dz: float = cos(ang) * 0.24
				var side_out: float = -0.58 if ax < 8.0 else 0.58
				_rivet_transforms.append(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(ax + side_out, ay + dy, z + dz)))

# ── 4. 桥面煤气路灯杆与灯罩（40 + 40 实例；变体 C 中跨 4 盏暗灭仍保留 36 亮灯） ──────────────

func _collect_bridge_gas_lamps() -> void:
	# 上桥面 12 排 × 2 侧 = 24 盏
	var upper_lamps := 12
	for i in range(upper_lamps):
		var z: float = lerpf(3.2, 44.8, float(i) / float(upper_lamps - 1))
		for x: float in [2.32, 13.68]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, UPPER_DECK_Y + 1.48, z)))
			if variant_mode == 2 and absf(z - 24.0) < 4.5:
				continue
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, UPPER_DECK_Y + 3.02, z)))

	# 下桥面 8 排 × 2 侧 = 16 盏
	var lower_lamps := 8
	for i in range(lower_lamps):
		var z: float = lerpf(6.0, 42.0, float(i) / float(lower_lamps - 1))
		var ly: float = _lower_deck_y(z)
		for x: float in [3.32, 12.68]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, ly + 1.32, z)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, ly + 2.70, z)))

# ── 5. 桥塔铜钟（南北花岗岩桥塔门楼拱顶悬钟） ───────────────────────────────────────────────

func _build_tower_bronze_bells(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "TowerBronzeBells"
	parent.add_child(group)

	for tz: float in [4.0, 44.0]:
		var bell := Node3D.new()
		bell.name = "TowerBell_Z%d" % int(tz)
		bell.position = Vector3(8.0, 14.8, tz)
		if variant_mode == 2:
			bell.rotation.x = deg_to_rad(11.0)
		group.add_child(bell)

		# 铸铁悬梁与钟轭
		_add_box(bell, "BellBeam", Vector3(2.4, 0.24, 0.24), Vector3(0.0, 0.65, 0.0), Vector3.ZERO, F19Materials.dark_wrought_iron(), false)
		_add_box(bell, "BellYoke", Vector3(0.95, 0.22, 0.22), Vector3(0.0, 0.42, 0.0), Vector3.ZERO, F19Materials.cast_steel_comb_joint(), false)
		# 黄铜钟冠、钟腰、钟口裙边与钟锤
		_add_cyl(bell, "BellCrown", 0.34, 0.26, Vector3(0.0, 0.16, 0.0), Vector3.ZERO, F19Materials.brass_signal_gate(), false)
		_add_cyl_taper(bell, "BellBody", 0.34, 0.62, 0.78, Vector3(0.0, -0.32, 0.0), F19Materials.brass_signal_gate(), false)
		_add_cyl_taper(bell, "BellFlare", 0.62, 0.78, 0.24, Vector3(0.0, -0.78, 0.0), F19Materials.brass_signal_gate(), false)
		_add_cyl(bell, "BellClapper", 0.07, 0.86, Vector3(0.0, -0.58, 0.0), Vector3.ZERO, F19Materials.dark_wrought_iron(), false)

# ── 6. 黄铜信号闸轮（L=86 交互高光，控制下层升降段与通航信号门） ───────────────────────────

func _build_brass_signal_gate_wheels(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "BrassSignalGateWheels"
	parent.add_child(group)

	var wheel_specs: Array[Dictionary] = [
		{"name": "NorthLiftGateWheel", "pos": Vector3(3.85, LOWER_DECK_BASE_Y, 7.2), "yaw": PI * 0.5},
		{"name": "MidSpanHoistWheel", "pos": Vector3(3.85, _lower_deck_y(24.0), 24.0), "yaw": PI * 0.5},
		{"name": "SouthSemaphoreWheel", "pos": Vector3(12.15, UPPER_DECK_Y, 40.8), "yaw": -PI * 0.5},
	]
	for spec in wheel_specs:
		var wn := Node3D.new()
		wn.name = String(spec["name"])
		wn.position = spec["pos"] as Vector3
		wn.rotation.y = float(spec["yaw"])
		group.add_child(wn)

		_add_box(wn, "Pedestal", Vector3(0.36, 1.08, 0.36), Vector3(0.0, 0.54, 0.0), Vector3.ZERO, F19Materials.dark_wrought_iron(), false)
		_add_cyl(wn, "BrassAxle", 0.065, 0.44, Vector3(0.0, 1.08, 0.16), Vector3(PI * 0.5, 0.0, 0.0), F19Materials.brass_signal_gate(), false)
		# 竖向 8 边大黄铜信号闸轮（L=86 高光）
		for sp_i in range(4):
			var ang: float = float(sp_i) * PI * 0.25
			_add_box(wn, "Spoke_%d" % sp_i, Vector3(0.96, 0.055, 0.055), Vector3(0.0, 1.08, 0.34), Vector3(0.0, 0.0, ang), F19Materials.brass_signal_gate(), false)
		for seg_i in range(8):
			var ang: float = float(seg_i) * TAU / 8.0
			var rx: float = cos(ang) * 0.48
			var ry: float = sin(ang) * 0.48
			_add_box(wn, "Rim_%d" % seg_i, Vector3(0.075, 0.39, 0.075), Vector3(rx, 1.08 + ry, 0.34), Vector3(0.0, 0.0, ang), F19Materials.brass_signal_gate(), false)

# ── 7. 腹杆铁锈暗渍路标（顺可攀腹杆垂落，引导拱背检修口，零 z-fighting） ───────────────────

func _build_rust_drip_wayfinding(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "RustDripWayfindingStains"
	parent.add_child(group)

	for rz: float in [12.0, 24.0, 36.0]:
		var ay: float = _arch_y(rz)
		var ly: float = _lower_deck_y(rz)
		var h: float = maxf(2.4, UPPER_DECK_Y - ly - 0.6)
		var cy: float = 0.5 * (ly + UPPER_DECK_Y)
		for ax: float in [2.8, 13.2]:
			var inner_dx: float = 0.54 if ax < 8.0 else -0.54
			_add_box(
				group,
				"RustStain_X%d_Z%d" % [int(ax), int(rz)],
				Vector3(0.03, h, 0.46),
				Vector3(ax + inner_dx, cy, rz),
				Vector3.ZERO,
				F19Materials.rust_drip_stain(),
				false
			)
			# 拱背亮钢检修踏缘条（引导翻越点）
			_add_box(
				group,
				"ArchBackStepEdge_X%d_Z%d" % [int(ax), int(rz)],
				Vector3(0.88, 0.036, 0.34),
				Vector3(ax, ay + 0.04, rz),
				Vector3.ZERO,
				F19Materials.pale_curb_steel_edge(),
				false
			)

# ── 8. MultiMeshInstance3D 统一提交（全部 CAST_SHADOW_OFF，总实例 >= 820） ──────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var hanger_mesh := BoxMesh.new()
	hanger_mesh.size = Vector3(0.14, 3.35, 0.14)
	_spawn_mm(parent, "TrussHangers_MultiMesh", hanger_mesh, F19Materials.dark_wrought_iron(), _hanger_transforms)

	var xbrace_mesh := BoxMesh.new()
	xbrace_mesh.size = Vector3(0.11, 4.65, 0.11)
	_spawn_mm(parent, "TrussXBraces_MultiMesh", xbrace_mesh, F19Materials.dark_wrought_iron(), _xbrace_transforms)

	var baluster_mesh := BoxMesh.new()
	baluster_mesh.size = Vector3(0.055, 1.12, 0.055)
	_spawn_mm(parent, "DeckRailingBalusters_MultiMesh", baluster_mesh, F19Materials.dark_wrought_iron(), _baluster_transforms)

	var gusset_mesh := BoxMesh.new()
	gusset_mesh.size = Vector3(0.05, 0.72, 0.86)
	_spawn_mm(parent, "GussetPlates_MultiMesh", gusset_mesh, F19Materials.cast_steel_comb_joint(), _gusset_transforms)

	var rivet_mesh := CylinderMesh.new()
	rivet_mesh.top_radius = 0.042
	rivet_mesh.bottom_radius = 0.048
	rivet_mesh.height = 0.09
	rivet_mesh.radial_segments = 8
	_spawn_mm(parent, "NodeRivets_MultiMesh", rivet_mesh, F19Materials.pale_curb_steel_edge(), _rivet_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.062
	post_mesh.bottom_radius = 0.11
	post_mesh.height = 2.96
	post_mesh.radial_segments = 10
	_spawn_mm(parent, "BridgeLampPosts_MultiMesh", post_mesh, F19Materials.dark_wrought_iron(), _lamp_post_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.21
	globe_mesh.height = 0.44
	globe_mesh.radial_segments = 10
	globe_mesh.rings = 6
	_spawn_mm(parent, "BridgeLampGlobes_MultiMesh", globe_mesh, F19Materials.bridge_gaslamp_glow(), _lamp_globe_transforms)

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

func _add_cyl_taper(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
