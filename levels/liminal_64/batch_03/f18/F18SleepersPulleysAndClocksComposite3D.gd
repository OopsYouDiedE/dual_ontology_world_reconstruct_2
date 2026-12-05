@tool
class_name F18SleepersPulleysAndClocksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F18 · 水压重力斜坡缆道 (S10-04，16×48×24m，1:2 斜坡)
## 大规模 MultiMeshInstance3D 批处理（斜坡双轨黑木轨枕 144 + 中轴齿条齿块 120 = 264、
## 钢缆托轮滑轮组 72、全长检修坡铸铁护栏立柱 184+、煤气柱灯架与灯罩 40+40，总合批 >= 600）、
## 上下站房同停双调度挂钟（公理 08）、车顶偏心垂灯（公理 H1）、黄铜注水阀轮（L=86 交互高光）与石阶浅灰亮踩带。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F18Materials）。

const F18Materials := preload("res://levels/liminal_64/batch_03/f18/F18Materials.gd")

@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			if Engine.is_editor_hint():
				mesh_changed()

const SLOPE_Z_START := 6.0
const SLOPE_Z_END := 42.0
const SLOPE_RATIO := 0.5
const SLOPE_PITCH := 0.4636476090008061 # atan2(1.0, 2.0)

var _sleeper_transforms: Array[Transform3D] = []
var _rack_tooth_transforms: Array[Transform3D] = []
var _pulley_transforms: Array[Transform3D] = []
var _stanchion_transforms: Array[Transform3D] = []
var _lamp_post_transforms: Array[Transform3D] = []
var _lamp_globe_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(16.0, 0.0),
		Vector2(16.0, 48.0),
		Vector2(0.0, 48.0),
	])

func _slope_y(z: float) -> float:
	var zc := clampf(z, SLOPE_Z_START, SLOPE_Z_END)
	return (SLOPE_Z_END - zc) * SLOPE_RATIO

func _track_x(z: float, side_sign: float) -> float:
	# 中段会车环（z=19..29）向东西外展至 5.2 / 10.8m，上下段收敛至 6.1 / 9.9m
	var d_mid: float = absf(z - 24.0)
	var expand: float = 0.0
	if d_mid < 7.0:
		var t: float = clampf(1.0 - d_mid / 7.0, 0.0, 1.0)
		expand = 0.90 * (t * t * (3.0 - 2.0 * t))
	return 8.0 + side_sign * (1.90 + expand)

func rebuild() -> void:
	_clear_generated()
	_sleeper_transforms.clear()
	_rack_tooth_transforms.clear()
	_pulley_transforms.clear()
	_stanchion_transforms.clear()
	_lamp_post_transforms.clear()
	_lamp_globe_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF18SleepersPulleysClocks"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_collect_sleepers_and_rack_teeth()
	_collect_cable_sheave_pulleys()
	_collect_service_ramp_stanchions()
	_collect_station_gas_lamps()

	_build_stopped_dispatch_clocks(root)
	_build_eccentric_car_roof_lanterns(root)
	_build_brass_water_valve_wheels(root)
	_build_granite_step_bright_treads(root)

	_finalize_all_multimeshes(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF18SleepersPulleysClocks":
			remove_child(child)
			child.queue_free()

# ── 1. 斜坡双轨黑木轨枕与中轴齿条齿块（144 + 120 = 264 实例） ─────────────────────────────

func _collect_sleepers_and_rack_teeth() -> void:
	var slope_basis := Basis(Vector3.RIGHT, SLOPE_PITCH)
	# 双轨黑木轨枕：每轨 72 根，总 144 根
	var sleeper_steps := 72
	for i in range(sleeper_steps):
		var t: float = float(i) / float(sleeper_steps - 1)
		var z: float = lerpf(4.5, 43.5, t)
		var y: float = _slope_y(z)
		var b := slope_basis if (z >= SLOPE_Z_START and z <= SLOPE_Z_END) else Basis.IDENTITY
		for side_sign: float in [-1.0, 1.0]:
			var x: float = _track_x(z, side_sign)
			_sleeper_transforms.append(Transform3D(b, Vector3(x, y + 0.08, z)))

	# 中轴 Abt 齿条齿块：每轨 60 组，总 120 组
	var rack_steps := 60
	for i in range(rack_steps):
		var t: float = float(i) / float(rack_steps - 1)
		var z: float = lerpf(SLOPE_Z_START + 0.4, SLOPE_Z_END - 0.4, t)
		var y: float = _slope_y(z)
		for side_sign: float in [-1.0, 1.0]:
			var x: float = _track_x(z, side_sign)
			var yaw_jam: float = 0.0
			if variant_mode == 2 and absf(z - 24.0) < 3.0:
				yaw_jam = side_sign * 0.14
			var b := slope_basis * Basis(Vector3.UP, yaw_jam)
			_rack_tooth_transforms.append(Transform3D(b, Vector3(x, y + 0.19, z)))

# ── 2. 钢缆托轮滑轮组（72 实例） ──────────────────────────────────────────────────────────

func _collect_cable_sheave_pulleys() -> void:
	var base_rot := Basis(Vector3.RIGHT, SLOPE_PITCH) * Basis(Vector3.FORWARD, PI * 0.5)
	var pulley_steps := 36
	for i in range(pulley_steps):
		var t: float = float(i) / float(pulley_steps - 1)
		var z: float = lerpf(SLOPE_Z_START + 0.6, SLOPE_Z_END - 0.6, t)
		var y: float = _slope_y(z)
		for side_sign: float in [-1.0, 1.0]:
			var x: float = _track_x(z, side_sign) + side_sign * 0.34
			var jam_tilt := Basis.IDENTITY
			if variant_mode == 2 and absf(z - 24.0) < 3.5:
				jam_tilt = Basis(Vector3.UP, side_sign * 0.24)
			_pulley_transforms.append(Transform3D(jam_tilt * base_rot, Vector3(x, y + 0.24, z)))

# ── 3. 全长检修坡铸铁护栏立柱（184+ 实例，站台与中段会车桥留 1.6m 开口） ─────────────────────

func _collect_service_ramp_stanchions() -> void:
	var ramp_steps := 50
	for i in range(ramp_steps):
		var t: float = float(i) / float(ramp_steps - 1)
		var z: float = lerpf(3.2, 44.8, t)
		var y: float = _slope_y(z)
		# 在下站台(z=4.8)、中段会车桥(z=24.0)、上站台(z=43.2)的内侧护栏留 1.6m 登车/跨越口
		var at_gap: bool = (absf(z - 4.8) < 0.85) or (absf(z - 24.0) < 0.85) or (absf(z - 43.2) < 0.85)
		for side_sign: float in [-1.0, 1.0]:
			var outer_x: float = 8.0 + side_sign * 6.95
			var inner_x: float = 8.0 + side_sign * 4.85
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(outer_x, y + 0.56, z)))
			if not at_gap:
				_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(inner_x, y + 0.56, z)))

# ── 4. 煤气柱灯架与灯罩（40 + 40 实例；变体 C 中段卡死区 4 盏暗灭仍保留 36 亮灯） ────────────

func _collect_station_gas_lamps() -> void:
	var lamp_steps := 20
	for i in range(lamp_steps):
		var t: float = float(i) / float(lamp_steps - 1)
		var z: float = lerpf(2.8, 45.2, t)
		var y: float = _slope_y(z)
		for side_sign: float in [-1.0, 1.0]:
			var x: float = 8.0 + side_sign * 7.15
			_lamp_post_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 1.42, z)))
			if variant_mode == 2 and absf(z - 24.0) < 2.6:
				continue
			_lamp_globe_transforms.append(Transform3D(Basis.IDENTITY, Vector3(x, y + 2.86, z)))

# ── 5. 上下站房同停双调度挂钟（公理 08：同停于 11:45） ────────────────────────────────────

func _build_stopped_dispatch_clocks(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "Axiom08_StoppedDispatchClocks"
	parent.add_child(group)

	var clock_specs: Array[Dictionary] = [
		{"name": "LowerStationClock", "pos": Vector3(8.0, 5.4, 4.2), "yaw": 0.0},
		{"name": "UpperStationClock", "pos": Vector3(8.0, 22.4, 43.8), "yaw": PI},
	]
	for spec in clock_specs:
		var clk := Node3D.new()
		clk.name = String(spec["name"])
		clk.position = spec["pos"] as Vector3
		clk.rotation.y = float(spec["yaw"])
		group.add_child(clk)

		# 铸铁挂钟外框与顶部悬吊吊耳
		_add_cyl(clk, "Bezel", 1.18, 0.24, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), F18Materials.cast_iron_tank(), false)
		_add_cyl(clk, "BrassRim", 1.04, 0.27, Vector3(0.0, 0.0, 0.02), Vector3(PI * 0.5, 0.0, 0.0), F18Materials.brass_water_valve(), false)
		# 磨白钟盘
		_add_cyl(clk, "DialFace", 0.94, 0.08, Vector3(0.0, 0.0, 0.13), Vector3(PI * 0.5, 0.0, 0.0), F18Materials.honed_brass_coping(), false)
		# 顶部悬链吊杆
		_add_box(clk, "HangerBar", Vector3(0.14, 1.10, 0.14), Vector3(0.0, 1.55, 0.0), Vector3.ZERO, F18Materials.cast_iron_tank(), false)

		# 11:45 同停指针（公理 08）：时针指向 11:45（偏左 15°），分针指向 9 点钟（水平向左）
		var hour_pivot := Node3D.new()
		hour_pivot.name = "HourHandPivot"
		hour_pivot.position = Vector3(0.0, 0.0, 0.19)
		hour_pivot.rotation.z = deg_to_rad(15.0)
		clk.add_child(hour_pivot)
		_add_box(hour_pivot, "HourHand", Vector3(0.075, 0.52, 0.03), Vector3(0.0, 0.22, 0.0), Vector3.ZERO, F18Materials.black_sleeper_rail(), false)

		var min_pivot := Node3D.new()
		min_pivot.name = "MinuteHandPivot"
		min_pivot.position = Vector3(0.0, 0.0, 0.21)
		min_pivot.rotation.z = deg_to_rad(90.0)
		clk.add_child(min_pivot)
		_add_box(min_pivot, "MinuteHand", Vector3(0.055, 0.78, 0.03), Vector3(0.0, 0.34, 0.0), Vector3.ZERO, F18Materials.black_sleeper_rail(), false)

		# 中心黄铜表轴帽
		_add_cyl(clk, "CenterBoss", 0.09, 0.08, Vector3(0.0, 0.0, 0.21), Vector3(PI * 0.5, 0.0, 0.0), F18Materials.brass_water_valve(), false)

# ── 6. 车顶偏心垂灯（公理 H1：非铅垂异常偏角）与变体 B 中段水平连桥 ────────────────────────

func _build_eccentric_car_roof_lanterns(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "AxiomH1_EccentricCarLanterns"
	parent.add_child(group)

	var west_z := 16.0
	var east_z := 32.0
	var tilt_rad := deg_to_rad(7.5)
	if variant_mode == 1:
		west_z = 24.0
		east_z = 24.0
		tilt_rad = deg_to_rad(8.5)
	elif variant_mode == 2:
		west_z = 21.8
		east_z = 26.2
		tilt_rad = deg_to_rad(14.0)

	var car_specs: Array[Dictionary] = [
		{"name": "WestCarRoofLantern", "z": west_z, "side": -1.0},
		{"name": "EastCarRoofLantern", "z": east_z, "side": 1.0},
	]
	for spec in car_specs:
		var cz: float = float(spec["z"])
		var side_sign: float = float(spec["side"])
		var cx: float = _track_x(cz, side_sign)
		var cy: float = _slope_y(cz) + 3.65

		var pivot := Node3D.new()
		pivot.name = String(spec["name"])
		pivot.position = Vector3(cx, cy, cz)
		# 公理 H1：垂灯并不垂直于重力，而是带明显横向与顺坡偏心角
		pivot.rotation = Vector3(tilt_rad * 0.65, 0.0, side_sign * tilt_rad)
		group.add_child(pivot)

		_add_cyl(pivot, "BrassMount", 0.16, 0.10, Vector3.ZERO, Vector3.ZERO, F18Materials.brass_water_valve(), false)
		_add_cyl(pivot, "PendulumRod", 0.03, 0.92, Vector3(0.0, -0.46, 0.0), Vector3.ZERO, F18Materials.brass_water_valve(), false)
		_add_cyl(pivot, "LanternCap", 0.24, 0.10, Vector3(0.0, -0.92, 0.0), Vector3.ZERO, F18Materials.brass_water_valve(), false)
		_add_cyl(pivot, "OilLampGlobe", 0.18, 0.30, Vector3(0.0, -1.10, 0.0), Vector3.ZERO, F18Materials.station_gaslamp_glow(), false)
		_add_cyl(pivot, "LanternBase", 0.20, 0.08, Vector3(0.0, -1.28, 0.0), Vector3.ZERO, F18Materials.brass_water_valve(), false)

	# 变体 B：中段会车水平跨越连桥装饰踏缘与黄铜扶手
	if variant_mode == 1:
		var by: float = _slope_y(24.0) + 1.05
		_add_box(group, "MidLoopBridgeDeck", Vector3(5.6, 0.18, 2.2), Vector3(8.0, by, 24.0), Vector3.ZERO, F18Materials.teak_funicular_car(), false)
		for dz: float in [-1.06, 1.06]:
			_add_box(group, "MidLoopBridgeCoping", Vector3(5.64, 0.05, 0.14), Vector3(8.0, by + 0.11, 24.0 + dz), Vector3.ZERO, F18Materials.honed_brass_coping(), false)
			_add_box(group, "MidLoopBridgeHandrail", Vector3(5.6, 0.07, 0.07), Vector3(8.0, by + 1.02, 24.0 + dz), Vector3.ZERO, F18Materials.brass_water_valve(), false)

# ── 7. 黄铜注水阀轮（L=86 交互高光，上站注水、中段水锤泄压、下站尾水排放） ─────────────────

func _build_brass_water_valve_wheels(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "BrassWaterValveWheels"
	parent.add_child(group)

	var valve_specs: Array[Dictionary] = [
		{"name": "UpperTankFillValve", "pos": Vector3(11.8, 18.0, 41.4), "full": true, "yaw": -PI * 0.5},
		{"name": "MidLoopReliefValve", "pos": Vector3(2.8, 9.0, 24.0), "full": variant_mode != 2, "yaw": PI * 0.5},
		{"name": "LowerDischargeValve", "pos": Vector3(12.2, 0.0, 5.2), "full": false, "yaw": -PI * 0.5},
	]
	for spec in valve_specs:
		var vnode := Node3D.new()
		vnode.name = String(spec["name"])
		vnode.position = spec["pos"] as Vector3
		vnode.rotation.y = float(spec["yaw"])
		group.add_child(vnode)

		# 铸铁阀座立柱
		_add_cyl(vnode, "ValvePedestal", 0.22, 1.05, Vector3(0.0, 0.525, 0.0), Vector3.ZERO, F18Materials.cast_iron_tank(), false)
		# 黄铜阀体与垂直阀杆
		_add_cyl(vnode, "BrassStem", 0.06, 0.55, Vector3(0.0, 1.24, 0.0), Vector3.ZERO, F18Materials.brass_water_valve(), false)
		# 黄铜大阀轮外圈与四向辐条（水平置顶，L=86 高光）
		_add_cyl(vnode, "ValveWheelHub", 0.11, 0.10, Vector3(0.0, 1.48, 0.0), Vector3.ZERO, F18Materials.brass_water_valve(), false)
		for sp_i in range(4):
			var ang: float = float(sp_i) * PI * 0.25
			_add_box(vnode, "WheelSpoke_%d" % sp_i, Vector3(0.92, 0.055, 0.055), Vector3(0.0, 1.48, 0.0), Vector3(0.0, ang, 0.0), F18Materials.brass_water_valve(), false)
		for seg_i in range(8):
			var ang: float = float(seg_i) * TAU / 8.0
			var rx: float = cos(ang) * 0.46
			var rz: float = sin(ang) * 0.46
			_add_box(vnode, "WheelRim_%d" % seg_i, Vector3(0.075, 0.075, 0.38), Vector3(rx, 1.48, rz), Vector3(0.0, -ang, 0.0), F18Materials.brass_water_valve(), false)

		# 伴生玻璃水位刻度管（满绿即下 / 空箱即上）
		var is_full: bool = bool(spec["full"])
		_add_cyl(vnode, "BallastSightGlass", 0.09, 0.85, Vector3(0.36, 0.78, 0.0), Vector3.ZERO, F18Materials.ballast_glass(is_full), false)
		_add_cyl(vnode, "SightCapTop", 0.11, 0.06, Vector3(0.36, 1.22, 0.0), Vector3.ZERO, F18Materials.brass_water_valve(), false)
		_add_cyl(vnode, "SightCapBot", 0.11, 0.06, Vector3(0.36, 0.34, 0.0), Vector3.ZERO, F18Materials.brass_water_valve(), false)

# ── 8. 石阶浅灰亮踩带（无黄漆自然视觉引导，24mm 磨白压顶踏缘，零 z-fighting） ───────────────

func _build_granite_step_bright_treads(parent: Node3D) -> void:
	var group := Node3D.new()
	group.name = "GraniteStepBrightTreads"
	parent.add_child(group)

	# 沿东西两条全长检修坡道铺设连续磨白亮踩带（z=6..42，斜坡长度 = sqrt(36^2 + 18^2) = 40.249m）
	var slope_len := sqrt(36.0 * 36.0 + 18.0 * 18.0)
	for side_sign: float in [-1.0, 1.0]:
		var walk_x: float = 8.0 + side_sign * 5.90
		# 主斜坡段中段浅灰磨亮踩带（稍微抬升 0.018m 避免与底石阶 z-fighting）
		_add_box(
			group,
			"SlopeBrightTread_%s" % ("W" if side_sign < 0.0 else "E"),
			Vector3(0.72, 0.024, slope_len),
			Vector3(walk_x, 9.0 + 0.018, 24.0),
			Vector3(-SLOPE_PITCH, 0.0, 0.0),
			F18Materials.honed_brass_coping(),
			false
		)
		# 下站与上站水平引导亮踩带
		_add_box(group, "LowerBrightTread_%s" % ("W" if side_sign < 0.0 else "E"), Vector3(0.72, 0.024, 3.8), Vector3(walk_x, 0.018, 4.1), Vector3.ZERO, F18Materials.honed_brass_coping(), false)
		_add_box(group, "UpperBrightTread_%s" % ("W" if side_sign < 0.0 else "E"), Vector3(0.72, 0.024, 3.8), Vector3(walk_x, 18.018, 43.9), Vector3.ZERO, F18Materials.honed_brass_coping(), false)

	# 下站、中段会车口、上站横向登车踏缘亮条
	_add_box(group, "LowerCrossThreshold", Vector3(11.6, 0.026, 0.28), Vector3(8.0, 0.020, 4.8), Vector3.ZERO, F18Materials.honed_brass_coping(), false)
	_add_box(group, "UpperCrossThreshold", Vector3(11.6, 0.026, 0.28), Vector3(8.0, 18.020, 43.2), Vector3.ZERO, F18Materials.honed_brass_coping(), false)

# ── 9. MultiMeshInstance3D 统一提交（全部 CAST_SHADOW_OFF，总实例 >= 600） ──────────────────

func _finalize_all_multimeshes(parent: Node3D) -> void:
	var sleeper_mesh := BoxMesh.new()
	sleeper_mesh.size = Vector3(2.25, 0.16, 0.24)
	_spawn_mm(parent, "BlackTimberSleepers_MultiMesh", sleeper_mesh, F18Materials.black_sleeper_rail(), _sleeper_transforms)

	var rack_mesh := BoxMesh.new()
	rack_mesh.size = Vector3(0.28, 0.14, 0.22)
	_spawn_mm(parent, "CenterRackTeeth_MultiMesh", rack_mesh, F18Materials.black_sleeper_rail(), _rack_tooth_transforms)

	var pulley_mesh := CylinderMesh.new()
	pulley_mesh.top_radius = 0.22
	pulley_mesh.bottom_radius = 0.22
	pulley_mesh.height = 0.16
	pulley_mesh.radial_segments = 12
	_spawn_mm(parent, "CableSheavePulleys_MultiMesh", pulley_mesh, F18Materials.brass_water_valve(), _pulley_transforms)

	var stanchion_mesh := CylinderMesh.new()
	stanchion_mesh.top_radius = 0.042
	stanchion_mesh.bottom_radius = 0.056
	stanchion_mesh.height = 1.12
	stanchion_mesh.radial_segments = 8
	_spawn_mm(parent, "ServiceRampStanchions_MultiMesh", stanchion_mesh, F18Materials.cast_iron_tank(), _stanchion_transforms)

	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.065
	post_mesh.bottom_radius = 0.115
	post_mesh.height = 2.84
	post_mesh.radial_segments = 10
	_spawn_mm(parent, "StationGasLampPosts_MultiMesh", post_mesh, F18Materials.cast_iron_tank(), _lamp_post_transforms)

	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.20
	globe_mesh.height = 0.42
	globe_mesh.radial_segments = 10
	globe_mesh.rings = 6
	_spawn_mm(parent, "StationGasLampGlobes_MultiMesh", globe_mesh, F18Materials.station_gaslamp_glow(), _lamp_globe_transforms)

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
