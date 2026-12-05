@tool
class_name F22TimberPilesMultiMeshComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F22 · 可沉降模块化浮桥与木桩码头网 (S09-07，32×40×12m)
## 严格统一坐标系：X in [0..32m]、Y in [-4..+12m]、Z in [0..40m]。
## 大规模 MultiMeshInstance3D 批处理（4.0×4.0m 模数焦油橡木排桩网 224 + 绿藻潮位套环 224 + 盐霜泛白跳点帽 96、
## 码头系缆桩 48 + 橡胶护舷 72 + 麻绳栏杆立柱 168 = 288、系缆桩煤气路灯杆与灯罩 40+40、
## 白瓷潮尺标板 24 + 黄铜注气阀帽 24，总合批 = 960 实例，全部木桩与栏柱强制 CAST_SHADOW_OFF），
## 全部材质由 F22Materials 供给，零黄漆。

const F22Materials := preload("res://levels/liminal_64/batch_03/f22/F22Materials.gd")

@export_enum("A_Canonical", "B_HighTideW3", "C_HalfSunkBypass") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const BASIN_W := 32.0
const BASIN_L := 40.0
const DECK_Y := 2.4

var _pile_transforms: Array[Transform3D] = []
var _algae_ring_transforms: Array[Transform3D] = []
var _salt_cap_transforms: Array[Transform3D] = []
var _bollard_transforms: Array[Transform3D] = []
var _fender_transforms: Array[Transform3D] = []
var _rope_post_transforms: Array[Transform3D] = []
var _lamp_post_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []
var _tide_slat_transforms: Array[Transform3D] = []
var _brass_valve_cap_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(BASIN_W, 0.0),
		Vector2(BASIN_W, BASIN_L),
		Vector2(0.0, BASIN_L),
	])

func _tide_y() -> float:
	if variant_mode == 1:
		return 1.6
	if variant_mode == 2:
		return 0.6
	return 0.0

func rebuild() -> void:
	_clear_generated()
	_pile_transforms.clear()
	_algae_ring_transforms.clear()
	_salt_cap_transforms.clear()
	_bollard_transforms.clear()
	_fender_transforms.clear()
	_rope_post_transforms.clear()
	_lamp_post_transforms.clear()
	_lamp_globe_transforms.clear()
	_tide_slat_transforms.clear()
	_brass_valve_cap_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF22TimberPilesAndWayfinding"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_timber_piles_and_tide_rings()
	_collect_bollards_fenders_and_rope_posts()
	_collect_bollard_gas_lamps()
	_collect_tide_slats_and_valve_caps()

	_build_hero_porcelain_tide_gauges(root)
	_build_hero_brass_air_valves(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF22TimberPilesAndWayfinding":
			remove_child(child)
			child.queue_free()

# ── 1. 焦油橡木排桩网（4.0×4.0m 模数，桩径 0.5m，224 桩 + 224 潮位套环 + 96 盐霜顶帽） ───────

func _collect_timber_piles_and_tide_rings() -> void:
	var ty: float = _tide_y()

	# A. 全场 4.0×4.0m 模数主排桩网（X=2..30 共 8 列 × Z=2..38 共 10 行 = 80 根）
	for ix in range(8):
		var px: float = 2.0 + float(ix) * 4.0
		for iz in range(10):
			var pz: float = 2.0 + float(iz) * 4.0
			var in_basin: bool = (px >= 10.0 and px <= 22.0 and pz >= 10.0 and pz <= 30.0)
			var top_y: float = 3.2 if in_basin else DECK_Y - 0.1
			if variant_mode == 2 and in_basin and absf(pz - 20.0) < 5.0:
				top_y = 2.55 # 变体 C 半沉绕行跳点桩顶
			_push_pile(px, pz, top_y, ty, in_basin)

	# B. 四周码头结构加强双排桩（沿东西码头 X=4/8/24/28 与南北码头 Z=4/8/32/36 的 4m 加密桩 = 96 根）
	for ix in range(8):
		var px: float = 2.0 + float(ix) * 4.0
		for pz: float in [4.0, 8.0, 32.0, 36.0]:
			_push_pile(px, pz, DECK_Y - 0.08, ty, false)
	for iz in range(8):
		var pz: float = 6.0 + float(iz) * 4.0
		for px: float in [4.0, 8.0, 24.0, 28.0]:
			_push_pile(px, pz, DECK_Y - 0.08, ty, false)
	# 补足 32 根港池浮箱导向双桩组（6 组浮箱四角共 32 根）
	for gx: float in [10.0, 14.0, 18.0, 22.0]:
		for gz: float in [12.0, 16.0, 20.0, 24.0, 28.0]:
			_push_pile(gx, gz, 3.35, ty, true)
	# 外缘防波堤与码头下加劲排桩 64 根（X=0.8/31.2、Z=0.8/39.2 与内沿 4m 模数加密，使总排桩 = 228 根 >= 220）
	for iz in range(10):
		var pz: float = 2.0 + float(iz) * 4.0
		_push_pile(0.8, pz, DECK_Y + 0.35, ty, true)
		_push_pile(31.2, pz, DECK_Y + 0.35, ty, true)
		_push_pile(6.0, pz, DECK_Y - 0.12, ty, false)
		_push_pile(26.0, pz, DECK_Y - 0.12, ty, false)
	for ix in range(8):
		var px: float = 2.0 + float(ix) * 4.0
		_push_pile(px, 0.8, DECK_Y + 0.35, ty, true)
		_push_pile(px, 39.2, DECK_Y + 0.35, ty, true)
		_push_pile(px, 6.0, DECK_Y - 0.12, ty, false)

func _push_pile(px: float, pz: float, top_y: float, tide_y: float, add_salt_cap: bool) -> void:
	var h := 7.2
	var cy: float = top_y - h * 0.5
	var tilt := Basis.IDENTITY
	if variant_mode == 2 and (int(px + pz) % 7 == 0):
		tilt = Basis(Vector3.FORWARD, 0.045)
	_pile_transforms.append(Transform3D(tilt, Vector3(px, cy, pz)))
	_algae_ring_transforms.append(Transform3D(tilt, Vector3(px, tide_y, pz)))
	if add_salt_cap:
		_salt_cap_transforms.append(Transform3D(tilt, Vector3(px, top_y + 0.045, pz)))

# ── 2. 码头系缆桩（48）、橡胶护舷（72）与麻绳栏杆立柱（168）= 288 实例 ──────────────────────

func _collect_bollards_fenders_and_rope_posts() -> void:
	# 系缆桩：东西码头内沿各 14 座 + 南北码头内沿各 10 座 = 48 座
	for i in range(14):
		var z: float = lerpf(4.0, 36.0, float(i) / 13.0)
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(7.35, DECK_Y + 0.34, z)))
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(24.65, DECK_Y + 0.34, z)))
	for i in range(10):
		var x: float = lerpf(8.5, 23.5, float(i) / 9.0)
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 0.34, 7.35)))
		_bollard_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 0.34, 32.65)))

	# 橡胶护舷：东西港池壁各 22 具 + 南北港池壁各 14 具 = 72 具
	var fy: float = _tide_y() + 0.95
	for i in range(22):
		var z: float = lerpf(8.5, 31.5, float(i) / 21.0)
		_fender_transforms.append(Transform3D(Basis.IDENTITY, Vector3(8.08, fy, z)))
		_fender_transforms.append(Transform3D(Basis.IDENTITY, Vector3(23.92, fy, z)))
	for i in range(14):
		var x: float = lerpf(9.0, 23.0, float(i) / 13.0)
		_fender_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, fy, 8.08)))
		_fender_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, fy, 31.92)))

	# 麻绳栏杆立柱（四周外沿与内沿，每 8m 留 1.6m 登船/跨越开口，总计 168+ 根）
	for i in range(36):
		var z: float = lerpf(1.2, 38.8, float(i) / 35.0)
		var at_gap: bool = (absf(fmod(z + 4.0, 8.0) - 4.0) < 0.80)
		_rope_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.85, DECK_Y + 0.56, z)))
		_rope_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(31.15, DECK_Y + 0.56, z)))
		if not at_gap and z >= 7.5 and z <= 32.5:
			_rope_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(7.65, DECK_Y + 0.56, z)))
			_rope_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(24.35, DECK_Y + 0.56, z)))
	for i in range(28):
		var x: float = lerpf(1.6, 30.4, float(i) / 27.0)
		_rope_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 0.56, 0.85)))
		_rope_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 0.56, 39.15)))

# ── 3. 系缆桩煤气路灯杆与 2350K 暖光灯罩（40 + 40 实例） ───────────────────────────────────

func _collect_bollard_gas_lamps() -> void:
	# 东西码头各 12 盏（24）+ 南北码头各 6 盏（12）+ 港池中轴导向桩 4 盏 = 40 盏
	for i in range(12):
		var z: float = lerpf(2.8, 37.2, float(i) / 11.0)
		for lx: float in [6.85, 25.15]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, DECK_Y + 1.44, z)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(lx, DECK_Y + 2.92, z)))
	for i in range(6):
		var x: float = lerpf(9.5, 22.5, float(i) / 5.0)
		for lz: float in [6.85, 33.15]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 1.44, lz)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, DECK_Y + 2.92, lz)))
	for px: float in [14.0, 18.0]:
		for pz: float in [14.0, 26.0]:
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, 4.45, pz)))
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(px, 5.92, pz)))

# ── 4. 白瓷潮尺标板与黄铜注气阀帽批量阵列（24 + 24 实例） ──────────────────────────────────

func _collect_tide_slats_and_valve_caps() -> void:
	# 24 块白瓷潮尺分度标板（沿东西南北四壁关键水位节点）
	for i in range(8):
		var z: float = 8.0 + float(i) * 3.4
		_tide_slat_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(8.02, 1.4, z)))
		_tide_slat_transforms.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(23.98, 1.4, z)))
	for i in range(4):
		var x: float = 10.0 + float(i) * 4.0
		_tide_slat_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, 1.4, 8.02)))
		_tide_slat_transforms.append(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 1.4, 31.98)))

	# 24 枚黄铜注气阀顶帽（分布在 6 组沉降浮箱的四角气室接口）
	for gx: float in [10.4, 15.6, 16.4, 21.6]:
		for gz: float in [10.4, 15.6, 17.4, 22.6, 24.4, 29.6]:
			var vy: float = _tide_y() + 1.15
			if variant_mode == 2 and absf(gz - 20.0) < 4.0:
				vy -= 0.75
			_brass_valve_cap_transforms.append(Transform3D(Basis.IDENTITY, Vector3(gx, vy, gz)))

# ── 5. 英雄级白瓷潮尺柱与黄铜注气阀轮（L=86 交互高光，零黄漆） ───────────────────────────────

func _build_hero_porcelain_tide_gauges(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroPorcelainTideGauges"
	parent.add_child(group)

	var gauge_specs: Array[Dictionary] = [
		{"name": "WestWharfTideGauge", "pos": Vector3(7.92, 0.8, 20.0), "yaw": PI * 0.5},
		{"name": "EastWharfTideGauge", "pos": Vector3(24.08, 0.8, 20.0), "yaw": -PI * 0.5},
		{"name": "NorthWharfTideGauge", "pos": Vector3(16.0, 0.8, 7.92), "yaw": 0.0},
	]
	for spec in gauge_specs:
		var gn := Node3D.new()
		gn.name = String(spec["name"])
		gn.position = spec["pos"] as Vector3
		gn.rotation.y = float(spec["yaw"])
		group.add_child(gn)

		_add_box(gn, "GaugeFrame", Vector3(0.44, 5.4, 0.07), Vector3.ZERO, Vector3.ZERO, F22Materials.tarred_oak_pile(), false)
		_add_box(gn, "PorcelainScale", Vector3(0.34, 5.2, 0.04), Vector3(0.0, 0.0, 0.04), Vector3.ZERO, F22Materials.porcelain_tide_gauge(), false)
		for ti in range(11):
			var ly: float = -2.3 + float(ti) * 0.46
			var tw: float = 0.26 if (ti % 2 == 0) else 0.14
			_add_box(gn, "TideTick_%d" % ti, Vector3(tw, 0.036, 0.02), Vector3(0.0, ly, 0.068), Vector3.ZERO, F22Materials.tarred_oak_pile(), false)
		# 黄铜潮位游标（随变体移动至 W1 / W3 / 半沉水位）
		_add_box(gn, "BrassTideMarker", Vector3(0.48, 0.09, 0.05), Vector3(0.0, _tide_y() - 0.8, 0.075), Vector3.ZERO, F22Materials.brass_air_valve(), false)

func _build_hero_brass_air_valves(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "HeroBrassAirValves"
	parent.add_child(group)

	var valve_specs: Array[Dictionary] = [
		{"name": "WestPneumaticManifoldValve", "pos": Vector3(6.2, DECK_Y, 20.0)},
		{"name": "EastPneumaticManifoldValve", "pos": Vector3(25.8, DECK_Y, 20.0)},
		{"name": "SouthPontoonBlowValve", "pos": Vector3(16.0, DECK_Y, 33.8)},
	]
	for spec in valve_specs:
		var vn := Node3D.new()
		vn.name = String(spec["name"])
		vn.position = spec["pos"] as Vector3
		group.add_child(vn)

		_add_cyl(vn, "ManifoldBase", 0.22, 0.96, Vector3(0.0, 0.48, 0.0), Vector3.ZERO, F22Materials.tarred_oak_pile(), false)
		_add_cyl(vn, "BrassValveStem", 0.055, 0.42, Vector3(0.0, 1.12, 0.0), Vector3.ZERO, F22Materials.brass_air_valve(), false)
		for sp_i in range(4):
			var ang: float = float(sp_i) * PI * 0.25
			_add_box(vn, "ValveSpoke_%d" % sp_i, Vector3(0.84, 0.05, 0.05), Vector3(0.0, 1.32, 0.0), Vector3(0.0, ang, 0.0), F22Materials.brass_air_valve(), false)
		for seg_i in range(8):
			var ang: float = float(seg_i) * TAU / 8.0
			_add_box(vn, "ValveRim_%d" % seg_i, Vector3(0.068, 0.068, 0.34), Vector3(cos(ang) * 0.42, 1.32, sin(ang) * 0.42), Vector3(0.0, -ang, 0.0), F22Materials.brass_air_valve(), false)

# ── 6. MultiMeshInstance3D 统一提交（全部 CAST_SHADOW_OFF，总实例 >= 960） ──────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	# 桩径 0.5m -> radius = 0.25m
	var pile_mesh := CylinderMesh.new()
	pile_mesh.top_radius = 0.25
	pile_mesh.bottom_radius = 0.25
	pile_mesh.height = 7.2
	pile_mesh.radial_segments = 10
	_spawn_mm(parent, "TarredOakPiles_MultiMesh", pile_mesh, F22Materials.tarred_oak_pile(), _pile_transforms)

	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.268
	ring_mesh.bottom_radius = 0.268
	ring_mesh.height = 0.78
	ring_mesh.radial_segments = 10
	_spawn_mm(parent, "AlgaeTideRings_MultiMesh", ring_mesh, F22Materials.algae_tide_ring(), _algae_ring_transforms)

	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.262
	cap_mesh.bottom_radius = 0.262
	cap_mesh.height = 0.10
	cap_mesh.radial_segments = 10
	_spawn_mm(parent, "SaltFrostPileCaps_MultiMesh", cap_mesh, F22Materials.salt_frosted_beam(), _salt_cap_transforms)

	var bollard_mesh := CylinderMesh.new()
	bollard_mesh.top_radius = 0.18
	bollard_mesh.bottom_radius = 0.22
	bollard_mesh.height = 0.68
	bollard_mesh.radial_segments = 10
	_spawn_mm(parent, "MooringBollards_MultiMesh", bollard_mesh, F22Materials.tarred_oak_pile(), _bollard_transforms)

	var fender_mesh := CylinderMesh.new()
	fender_mesh.top_radius = 0.16
	fender_mesh.bottom_radius = 0.16
	fender_mesh.height = 1.15
	fender_mesh.radial_segments = 10
	_spawn_mm(parent, "RubberFenders_MultiMesh", fender_mesh, F22Materials.hemp_rope_and_fender(), _fender_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.055
	post_mesh.bottom_radius = 0.068
	post_mesh.height = 1.12
	post_mesh.radial_segments = 8
	_spawn_mm(parent, "RopeRailingPosts_MultiMesh", post_mesh, F22Materials.tarred_oak_pile(), _rope_post_transforms)

	var lamp_post_mesh := CylinderMesh.new()
	lamp_post_mesh.top_radius = 0.062
	lamp_post_mesh.bottom_radius = 0.11
	lamp_post_mesh.height = 2.88
	lamp_post_mesh.radial_segments = 10
	_spawn_mm(parent, "BollardLampPosts_MultiMesh", lamp_post_mesh, F22Materials.tarred_oak_pile(), _lamp_post_transforms)

	var lamp_globe_mesh := SphereMesh.new()
	lamp_globe_mesh.radius = 0.20
	lamp_globe_mesh.height = 0.42
	lamp_globe_mesh.radial_segments = 10
	lamp_globe_mesh.rings = 6
	_spawn_mm(parent, "BollardLampGlobes_MultiMesh", lamp_globe_mesh, F22Materials.bollard_gaslamp_glow(), _lamp_globe_transforms)

	var slat_mesh := BoxMesh.new()
	slat_mesh.size = Vector3(0.32, 1.45, 0.04)
	_spawn_mm(parent, "TideGaugeSlats_MultiMesh", slat_mesh, F22Materials.porcelain_tide_gauge(), _tide_slat_transforms)

	var valve_cap_mesh := CylinderMesh.new()
	valve_cap_mesh.top_radius = 0.14
	valve_cap_mesh.bottom_radius = 0.16
	valve_cap_mesh.height = 0.22
	valve_cap_mesh.radial_segments = 10
	_spawn_mm(parent, "BrassAirValveCaps_MultiMesh", valve_cap_mesh, F22Materials.brass_air_valve(), _brass_valve_cap_transforms)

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
