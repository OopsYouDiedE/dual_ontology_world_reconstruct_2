@tool
class_name F05TrimAndWayfindingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井 (S06-09，20x36x32m)
## 井口护栏与对重井道全高封闭护网立柱 MultiMesh 合批、1.5m 半开锁安全门、30mm 45° 倒角亮钢踏缘、
## 井口黄铜信号铃、白瓷深度铭牌、防风铜闩门（变体 C 无风自开）、6 处电石/煤气壁灯与石粉/钢索黑渍路标。
## 纯建筑细部与无黄漆 1900 路标（零占位、零 z-fighting、全部材质来自 F05Materials）。

const F05Materials := preload("res://levels/liminal_64/batch_01/f05/F05Materials.gd")

@export_enum("A_Canonical", "B_WaterBallastL3", "C_MidShaftTransfer") var variant_mode: int = 0:
	set(v):
		if variant_mode != v:
			variant_mode = v
			mesh_changed()

const COLLAR_LEVELS: Array[float] = [-4.0, 0.0, 4.0, 8.0, 12.0]
const SHAFT_X_MIN: float = 5.5
const SHAFT_X_MAX: float = 14.5
const SHAFT_Z_MIN: float = 12.0
const SHAFT_Z_MAX: float = 20.0
const CAGE_CENTERS_X: Array[float] = [8.0, 12.0]
const SAFETY_GATE_GAP: float = 1.50
const COPING_END_INSET: float = 0.04

var _stanchion_transforms: Array[Transform3D] = []
var _clamp_transforms: Array[Transform3D] = []

func shape_key() -> Array:
	return [variant_mode]

func plan_kind() -> String:
	return "piece"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(20.0, 0.0),
		Vector2(20.0, 32.0),
		Vector2(0.0, 32.0),
	])

func rebuild() -> void:
	_clear_generated()
	_stanchion_transforms.clear()
	_clamp_transforms.clear()

	var root := Node3D.new()
	root.name = "GeneratedF05Trim"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_collar_railings_and_safety_gates(root)
	_build_counterweight_enclosure_mesh(root)
	_build_beveled_30mm_steel_coping(root)
	_build_signal_bells_and_porcelain_depth_signs(root)
	_build_windproof_brass_latch_door(root)
	_build_six_carbide_wall_sconces(root)
	_build_stone_dust_and_cable_grease_cues(root)

	_finalize_stanchion_multimesh(root)
	_finalize_clamp_multimesh(root)

func _clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.name == "GeneratedF05Trim":
			remove_child(child)
			child.queue_free()

# ── 1. 井口护栏（MultiMesh 立柱合批）+ 1.5m 半开锁安全门 ──────────────────────────────────

func _build_collar_railings_and_safety_gates(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CollarRailingsAndSafetyGates"
	parent.add_child(grp)

	var mat_steel := F05Materials.soot_steel_truss()
	var mat_brass := F05Materials.brass_bell()

	for lvl_i in range(COLLAR_LEVELS.size()):
		var y: float = COLLAR_LEVELS[lvl_i]
		var tag := "Em1" if lvl_i == 0 else "E%d" % (lvl_i - 1)
		var lvl := Node3D.new()
		lvl.name = "CollarRail_" + tag
		grp.add_child(lvl)

		# 东西侧整段封闭护栏
		_add_rail_span(lvl, tag + "_W", Vector3(SHAFT_X_MIN, y, SHAFT_Z_MIN), Vector3(SHAFT_X_MIN, y, SHAFT_Z_MAX), mat_steel)
		_add_rail_span(lvl, tag + "_E", Vector3(SHAFT_X_MAX, y, SHAFT_Z_MIN), Vector3(SHAFT_X_MAX, y, SHAFT_Z_MAX), mat_steel)

		# 南北井口：在 A 笼(x=8.0) 与 B 笼(x=12.0) 处留出 1.50m 净口并装半开锁安全门
		var half_g: float = SAFETY_GATE_GAP * 0.5  # 0.75m
		for face_z: float in [SHAFT_Z_MIN, SHAFT_Z_MAX]:
			var ftag := "N" if face_z < 16.0 else "S"
			var outward_z: float = -1.0 if face_z < 16.0 else 1.0
			_add_rail_span(lvl, "%s_%s_L" % [tag, ftag], Vector3(SHAFT_X_MIN, y, face_z), Vector3(8.0 - half_g, y, face_z), mat_steel)
			_add_rail_span(lvl, "%s_%s_M" % [tag, ftag], Vector3(8.0 + half_g, y, face_z), Vector3(12.0 - half_g, y, face_z), mat_steel)
			_add_rail_span(lvl, "%s_%s_R" % [tag, ftag], Vector3(12.0 + half_g, y, face_z), Vector3(SHAFT_X_MAX, y, face_z), mat_steel)

			for cx: float in CAGE_CENTERS_X:
				_add_half_open_safety_gate(lvl, "%s_%s_Gate_%d" % [tag, ftag, int(cx)], Vector3(cx - half_g, y, face_z), outward_z, mat_steel, mat_brass)

func _add_rail_span(parent: Node3D, seg_name: String, a: Vector3, b: Vector3, mat_steel: Material) -> void:
	var delta := b - a
	var full_len := delta.length()
	if full_len < 0.25:
		return
	var dir := delta / full_len
	var p0 := a + dir * 0.03
	var p1 := b - dir * 0.03
	var length := (p1 - p0).length()
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(dir.x, dir.z)

	var count := maxi(2, int(ceil(length / 1.15)) + 1)
	for i in range(count):
		var t := float(i) / float(count - 1)
		var pt := p0.lerp(p1, t)
		_stanchion_transforms.append(Transform3D(Basis.IDENTITY, pt + Vector3(0.0, 0.54, 0.0)))

	var top_bar := _make_box_node(seg_name + "_Top", Vector3(0.056, 0.048, length), mat_steel)
	top_bar.position = mid + Vector3(0.0, 1.06, 0.0)
	top_bar.rotation.y = yaw
	parent.add_child(top_bar)

	var mid_bar := _make_box_node(seg_name + "_Mid", Vector3(0.038, 0.038, length), mat_steel)
	mid_bar.position = mid + Vector3(0.0, 0.56, 0.0)
	mid_bar.rotation.y = yaw
	parent.add_child(mid_bar)

	var kick := _make_box_node(seg_name + "_Kick", Vector3(0.028, 0.14, length), mat_steel)
	kick.position = mid + Vector3(0.0, 0.075, 0.0)
	kick.rotation.y = yaw
	parent.add_child(kick)

func _add_half_open_safety_gate(parent: Node3D, gate_name: String, hinge_pos: Vector3, outward_z: float, mat_steel: Material, mat_brass: Material) -> void:
	var hinge := Node3D.new()
	hinge.name = gate_name
	hinge.position = hinge_pos
	# 半开锁留出 1.5m 净口（向外侧敞开 ~62° 并由黄铜限位销锁止）
	hinge.rotation.y = outward_z * 1.08
	parent.add_child(hinge)

	var post := _make_cyl_node("HingePost", 0.048, 1.14, mat_steel)
	post.position = Vector3(0.0, 0.57, 0.0)
	hinge.add_child(post)

	var lock_pin := _make_cyl_node("BrassLockPin", 0.054, 0.08, mat_brass)
	lock_pin.position = Vector3(0.0, 1.16, 0.0)
	hinge.add_child(lock_pin)

	# 栅格半开安全门扇（宽 0.72m，不遮挡 1.5m 净口通道）
	var top_arm := _make_box_node("GateTop", Vector3(0.72, 0.045, 0.045), mat_steel)
	top_arm.position = Vector3(0.36, 1.02, 0.0)
	hinge.add_child(top_arm)

	var bot_arm := _make_box_node("GateBot", Vector3(0.72, 0.045, 0.045), mat_steel)
	bot_arm.position = Vector3(0.36, 0.24, 0.0)
	hinge.add_child(bot_arm)

	var diag := _make_box_node("GateBrace", Vector3(0.96, 0.032, 0.032), mat_steel)
	diag.position = Vector3(0.36, 0.63, 0.0)
	diag.rotation.z = 0.78
	hinge.add_child(diag)

# ── 2. 对重井道全高封闭护网立柱（MultiMesh 合批，覆盖 E-1 至 E4 全高） ───────────────────

func _build_counterweight_enclosure_mesh(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CounterweightFullHeightEnclosure"
	parent.add_child(grp)

	var mat_steel := F05Materials.soot_steel_truss()
	# 沿对重侧井壁（x=14.35 与中隔罐道梁 x=10.0）从 y=-4m 至 +20m 每 2m 一层布置封闭护网立柱与横拉杆
	for tier_i in range(6):
		var ty: float = -4.0 + float(tier_i) * 4.0
		for z_step in range(7):
			var pz: float = 12.4 + float(z_step) * 1.2
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(14.35, ty + 2.0, pz)))
			_stanchion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(10.0, ty + 2.0, pz)))

		# 水平护网横梁（每层 2 道）
		for h_off: float in [1.3, 2.7]:
			var bar_e := _make_box_node("MeshTie_E_%d_%d" % [tier_i, int(h_off * 10)], Vector3(0.04, 0.04, 7.4), mat_steel)
			bar_e.position = Vector3(14.35, ty + h_off, 16.0)
			grp.add_child(bar_e)

			var bar_m := _make_box_node("MeshTie_M_%d_%d" % [tier_i, int(h_off * 10)], Vector3(0.04, 0.04, 7.4), mat_steel)
			bar_m.position = Vector3(10.0, ty + h_off, 16.0)
			grp.add_child(bar_m)

func _finalize_stanchion_multimesh(parent: Node3D) -> void:
	if _stanchion_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _stanchion_transforms.size()
	var post := BoxMesh.new()
	post.size = Vector3(0.048, 1.08, 0.048)
	mm.mesh = post
	for i in range(_stanchion_transforms.size()):
		mm.set_instance_transform(i, _stanchion_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CollarAndEnclosureStanchions_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F05Materials.soot_steel_truss()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 3. 30mm 顶部 45° 倒角亮钢踏缘（端头内缩 0.04m 彻底零 z-fighting） ─────────────────────

func _build_beveled_30mm_steel_coping(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Beveled30mmSteelCoping"
	parent.add_child(grp)

	var mat_edge := F05Materials.bright_steel_edge()
	for idx in range(COLLAR_LEVELS.size()):
		var y: float = COLLAR_LEVELS[idx] + 0.004
		var corners: Array[Vector3] = [
			Vector3(SHAFT_X_MIN, y, SHAFT_Z_MIN),
			Vector3(SHAFT_X_MAX, y, SHAFT_Z_MIN),
			Vector3(SHAFT_X_MAX, y, SHAFT_Z_MAX),
			Vector3(SHAFT_X_MIN, y, SHAFT_Z_MAX),
		]
		for c_i in range(4):
			var p0 := corners[c_i]
			var p1 := corners[(c_i + 1) % 4]
			var delta := p1 - p0
			var dir := delta.normalized()
			var a := p0 + dir * COPING_END_INSET
			var b := p1 - dir * COPING_END_INSET
			var seg_len := (b - a).length()

			var mi := MeshInstance3D.new()
			mi.name = "SteelCoping_L%d_S%d" % [idx, c_i]
			mi.mesh = _build_beveled_coping_mesh(seg_len, 0.30, 0.095, 0.030)
			mi.material_override = mat_edge
			mi.position = (a + b) * 0.5
			mi.rotation.y = atan2(dir.x, dir.z)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			grp.add_child(mi)

			var clamp_b := Basis.IDENTITY.scaled(Vector3(0.34, 0.105, 0.34))
			_clamp_transforms.append(Transform3D(clamp_b, p0 + Vector3(0.0, 0.052, 0.0)))

func _finalize_clamp_multimesh(parent: Node3D) -> void:
	if _clamp_transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = _clamp_transforms.size()
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE
	mm.mesh = bx
	for i in range(_clamp_transforms.size()):
		mm.set_instance_transform(i, _clamp_transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CopingCornerClamps_MultiMesh"
	mmi.multimesh = mm
	mmi.material_override = F05Materials.soot_steel_truss()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

# ── 4. 井口黄铜信号铃与白瓷楼层/深度铭牌 ──────────────────────────────────────────────

func _build_signal_bells_and_porcelain_depth_signs(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SignalBellsAndDepthSigns"
	parent.add_child(grp)

	var mat_steel := F05Materials.soot_steel_truss()
	var mat_brass := F05Materials.brass_bell()
	var mat_porcelain := F05Materials.porcelain_sign()
	var mat_red := F05Materials.cable_red()
	var mat_white := F05Materials.cable_white()

	# 2 处井口黄铜信号铃（E0 出车厅北井口 + E-1 井底马头门）
	for bell_y: float in [2.15, -1.85]:
		var b_node := Node3D.new()
		b_node.name = "BrassSignalBell_%d" % int(bell_y)
		b_node.position = Vector3(6.2, bell_y, 11.75)
		grp.add_child(b_node)

		var mount := _make_box_node("BellBracket", Vector3(0.14, 0.24, 0.26), mat_steel)
		b_node.add_child(mount)

		var dome := _make_cyl_node("BrassBellDome", 0.16, 0.20, mat_brass)
		dome.position = Vector3(0.0, -0.14, -0.10)
		b_node.add_child(dome)

		var clapper := _make_cyl_node("BellPullRod", 0.018, 0.85, mat_white)
		clapper.position = Vector3(0.0, -0.58, -0.10)
		b_node.add_child(clapper)

	# 5 块白瓷楼层/深度铭牌（E-1 .. E3）
	var level_texts: Array[String] = [
		"E-1  -4.0m\nSHAFT INSET L0",
		"E0   0.0m\nCOLLAR BANK L1",
		"E1  +4.0m\nWEST TRESTLE L2",
		"E2  +8.0m\nEAST TRESTLE L3",
		"E3 +12.0m\nSHEAVE CROWN",
	]
	for i in range(COLLAR_LEVELS.size()):
		var y: float = COLLAR_LEVELS[i]
		var holder := Node3D.new()
		holder.name = "DepthPlaque_%d" % i
		holder.position = Vector3(10.0, y + 2.15, 11.82)
		holder.rotation.y = PI
		grp.add_child(holder)

		var frame := _make_box_node("Frame", Vector3(0.86, 0.40, 0.028), mat_steel)
		holder.add_child(frame)

		var face := _make_box_node("Porcelain", Vector3(0.78, 0.32, 0.018), mat_porcelain)
		face.position = Vector3(0.0, 0.0, 0.016)
		holder.add_child(face)

		var lbl := Label3D.new()
		lbl.name = "Inscription"
		lbl.text = level_texts[i]
		lbl.pixel_size = 0.0028
		lbl.font_size = 24
		lbl.modulate = Color(0.10, 0.14, 0.18)
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.position = Vector3(0.0, 0.0, 0.028)
		holder.add_child(lbl)

	# E0 双轨红/白钢索深度指示牌（红属 A 笼、白属 B 笼，随变体镜像对齐）
	var board := Node3D.new()
	board.name = "DualCageDepthIndicator"
	board.position = Vector3(13.8, 1.85, 11.78)
	board.rotation.y = PI
	grp.add_child(board)

	var board_back := _make_box_node("BoardFrame", Vector3(0.72, 1.40, 0.04), mat_steel)
	board.add_child(board_back)

	var track_a := _make_box_node("CableTrack_RedA", Vector3(0.06, 1.15, 0.025), mat_red)
	track_a.position = Vector3(-0.16, 0.0, 0.026)
	board.add_child(track_a)

	var track_b := _make_box_node("CableTrack_WhiteB", Vector3(0.06, 1.15, 0.025), mat_white)
	track_b.position = Vector3(0.16, 0.0, 0.026)
	board.add_child(track_b)

	var a_y: float = -0.35 if variant_mode == 0 else (0.42 if variant_mode == 1 else 0.08)
	var ptr_a := _make_box_node("PointerA", Vector3(0.22, 0.06, 0.04), mat_brass)
	ptr_a.position = Vector3(-0.16, a_y, 0.036)
	board.add_child(ptr_a)

	var ptr_b := _make_box_node("PointerB", Vector3(0.22, 0.06, 0.04), mat_brass)
	ptr_b.position = Vector3(0.16, -a_y, 0.036)
	board.add_child(ptr_b)

# ── 5. 防风铜闩门（变体 C 出现公理 07 无风自开铜闩门） ────────────────────────────────────

func _build_windproof_brass_latch_door(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WindproofBrassLatchDoor"
	parent.add_child(grp)

	var mat_steel := F05Materials.soot_steel_truss()
	var mat_pine := F05Materials.pine_plank()
	var mat_brass := F05Materials.brass_bell()

	# 安装在西侧过道通往北井口处（x=4.6, y=0.0, z=12.0）
	var frame := Node3D.new()
	frame.name = "DoorFrame"
	frame.position = Vector3(4.2, 0.0, 12.0)
	grp.add_child(frame)

	var jamb_l := _make_box_node("Jamb_L", Vector3(0.16, 2.6, 0.24), mat_steel)
	jamb_l.position = Vector3(-0.72, 1.3, 0.0)
	frame.add_child(jamb_l)

	var jamb_r := _make_box_node("Jamb_R", Vector3(0.16, 2.6, 0.24), mat_steel)
	jamb_r.position = Vector3(0.72, 1.3, 0.0)
	frame.add_child(jamb_r)

	var header := _make_box_node("Header", Vector3(1.62, 0.18, 0.26), mat_steel)
	header.position = Vector3(0.0, 2.68, 0.0)
	frame.add_child(header)

	# 门扇绕左侧合页旋转：A/B 严密闭锁(0.0)，变体 C 无风自开(0.68 rad)且铜闩仍处于锁伸态
	var pivot := Node3D.new()
	pivot.name = "DoorLeafPivot"
	pivot.position = Vector3(-0.62, 0.0, 0.0)
	pivot.rotation.y = 0.68 if variant_mode == 2 else 0.0
	frame.add_child(pivot)

	var leaf := _make_box_node("TimberDoorLeaf", Vector3(1.24, 2.52, 0.10), mat_pine)
	leaf.position = Vector3(0.62, 1.26, 0.0)
	pivot.add_child(leaf)

	var iron_strap := _make_box_node("IronStrapHinge", Vector3(1.20, 0.12, 0.13), mat_steel)
	iron_strap.position = Vector3(0.62, 1.95, 0.0)
	pivot.add_child(iron_strap)

	# 重型黄铜插销闩（即使变体 C 自开仍保持伸出态，直观提示公理 07）
	var brass_bolt := _make_box_node("BrassSlideLatch", Vector3(0.36, 0.08, 0.15), mat_brass)
	brass_bolt.position = Vector3(1.16, 1.15, 0.0)
	pivot.add_child(brass_bolt)

# ── 6. 6 处电石/煤气壁灯灯座与暖玻璃罩（零阴影） ────────────────────────────────────────

func _build_six_carbide_wall_sconces(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CarbideGasSconces_6x"
	parent.add_child(grp)

	var mat_steel := F05Materials.soot_steel_truss()
	var mat_brass := F05Materials.brass_bell()
	var mat_lens := F05Materials.carbide_lamp_lens()

	var specs: Array[Dictionary] = [
		{"name": "Carbide_Em1_W", "pos": Vector3(1.12, -1.6, 14.0), "yaw": PI * 0.5},
		{"name": "Carbide_E0_NW", "pos": Vector3(1.12, 2.8, 6.0), "yaw": PI * 0.5},
		{"name": "Carbide_E0_NE", "pos": Vector3(18.88, 2.8, 6.0), "yaw": -PI * 0.5},
		{"name": "Carbide_E0_SW", "pos": Vector3(1.12, 2.8, 26.0), "yaw": PI * 0.5},
		{"name": "Carbide_E1_W", "pos": Vector3(1.12, 6.6, 16.0), "yaw": PI * 0.5},
		{"name": "Carbide_E2_E", "pos": Vector3(18.88, 10.6, 16.0), "yaw": -PI * 0.5},
	]

	for sp in specs:
		var fx := Node3D.new()
		fx.name = str(sp["name"])
		fx.position = sp["pos"]
		fx.rotation.y = float(sp["yaw"])
		grp.add_child(fx)

		var plate := _make_cyl_node("WallPlate", 0.14, 0.045, mat_steel)
		plate.rotation.x = PI * 0.5
		plate.position = Vector3(0.0, 0.0, -0.34)
		fx.add_child(plate)

		var arm := _make_box_node("BracketArm", Vector3(0.04, 0.044, 0.36), mat_steel)
		arm.position = Vector3(0.0, 0.12, -0.16)
		fx.add_child(arm)

		var reflector := _make_cyl_node("BrassReflector", 0.14, 0.06, mat_brass)
		reflector.position = Vector3(0.0, 0.14, 0.0)
		fx.add_child(reflector)

		var lens := _make_cyl_node("CarbideLens", 0.105, 0.24, mat_lens)
		lens.position = Vector3(0.0, 0.0, 0.0)
		fx.add_child(lens)

		var tank := _make_cyl_node("CarbideGeneratorCup", 0.095, 0.10, mat_brass)
		tank.position = Vector3(0.0, -0.17, 0.0)
		fx.add_child(tank)

# ── 7. 石粉脚印与钢索滑脂黑渍垂线路标（0.5 秒无黄漆引导） ────────────────────────────────

func _build_stone_dust_and_cable_grease_cues(parent: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "StoneDustAndCableGreaseCues"
	parent.add_child(grp)

	var mat_dust := F05Materials.porcelain_sign()
	var mat_grease := F05Materials.soot_steel_truss()

	# 浅色石粉脚印带直指 A/B 双笼 1.5m 半开安全门
	var dust_strips: Array[Dictionary] = [
		{"name": "StoneDust_N_CageA", "pos": Vector3(8.0, 0.010, 9.6), "size": Vector3(1.15, 0.006, 3.6)},
		{"name": "StoneDust_N_CageB", "pos": Vector3(12.0, 0.010, 9.6), "size": Vector3(1.15, 0.006, 3.6)},
		{"name": "StoneDust_S_CageA", "pos": Vector3(8.0, 0.010, 22.4), "size": Vector3(1.15, 0.006, 3.6)},
		{"name": "StoneDust_Em1_Inset", "pos": Vector3(8.0, -3.990, 9.8), "size": Vector3(1.15, 0.006, 3.2)},
	]
	for ds in dust_strips:
		var trail := _make_box_node(str(ds["name"]), ds["size"], mat_dust)
		trail.position = ds["pos"]
		grp.add_child(trail)

	# 钢索滑脂黑渍垂线（沿井口梁与罐道垂直标定双笼交会轴线）
	for gx: float in [7.4, 8.6, 11.4, 12.6]:
		var streak := _make_box_node("CableGreaseStreak_%d" % int(gx * 10), Vector3(0.14, 14.0, 0.025), mat_grease)
		streak.position = Vector3(gx, 5.0, 12.06)
		grp.add_child(streak)

# ── 程序化 30mm 45° 倒角亮钢踏缘与几何辅助 ────────────────────────────────────────────

func _build_beveled_coping_mesh(length: float, width: float, height: float, bevel: float) -> ArrayMesh:
	var hw := width * 0.5
	var hl := length * 0.5
	var b := minf(bevel, minf(hw * 0.45, height * 0.65))
	var profile: Array[Vector2] = [
		Vector2(-hw, 0.0),
		Vector2(hw, 0.0),
		Vector2(hw, height - b),
		Vector2(hw - b, height),
		Vector2(-hw + b, height),
		Vector2(-hw, height - b),
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	for i in range(n):
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n]
		var v0 := Vector3(p0.x, p0.y, -hl)
		var v1 := Vector3(p1.x, p1.y, -hl)
		var v2 := Vector3(p1.x, p1.y, hl)
		var v3 := Vector3(p0.x, p0.y, hl)
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(v2)
		st.add_vertex(v0)
		st.add_vertex(v2)
		st.add_vertex(v3)

	var c_f := Vector3(0.0, height * 0.5, hl)
	var c_b := Vector3(0.0, height * 0.5, -hl)
	for i in range(n):
		var p0 := profile[i]
		var p1 := profile[(i + 1) % n]
		st.add_vertex(c_f)
		st.add_vertex(Vector3(p1.x, p1.y, hl))
		st.add_vertex(Vector3(p0.x, p0.y, hl))
		st.add_vertex(c_b)
		st.add_vertex(Vector3(p0.x, p0.y, -hl))
		st.add_vertex(Vector3(p1.x, p1.y, -hl))

	st.generate_normals()
	return st.commit()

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
