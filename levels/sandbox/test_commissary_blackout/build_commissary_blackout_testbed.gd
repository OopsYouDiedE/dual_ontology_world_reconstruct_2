extends SceneTree
## Builds `levels/sandbox/test_commissary_blackout/test_commissary_blackout.tscn` (Round 2):
## - Widened Z2->Z3 (2.8m) and Z4->Z1 (2.8m) doorways to eliminate wall-corner snagging.
## - Moved Zone3Switch to an open center-west pedestal (zero corner camera clipping).
## - Moved ShelterLatch to Shelter North interior wall so sealed door visibly slams shut in frame.
## - Added EnvVol_Lit and faint cold shadow floor for dark volumes (no flat pure-black occlusion).

const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const LevelScript := preload("res://levels/sandbox/test_commissary_blackout/CommissaryBlackoutLevel.gd")
const PlayerScript := preload("res://gameplay/player/ShoulderPlayer3D.gd")

const OUT_PATH := "res://levels/sandbox/test_commissary_blackout/test_commissary_blackout.tscn"
const WALL_H := 4.20

var scene: Node3D
var kit: Kit


func _init() -> void:
	build()
	quit()


func _box_bounds(parent: Node, node_name: String, bmin: Vector3, bmax: Vector3, mat: Material, with_collision := true) -> Node3D:
	var size := bmax - bmin
	assert(size.x > 0.001 and size.y > 0.001 and size.z > 0.001, "Invalid box bounds for %s" % node_name)
	var center := (bmin + bmax) * 0.5
	var bm := BoxMesh.new()
	bm.size = size
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = center
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = bm
		if mat != null:
			mi.material_override = mat
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		parent.add_child(body)
		mi.owner = scene
		cs.owner = scene
		body.owner = scene
		return body
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = center
	mi.mesh = bm
	if mat != null:
		mi.material_override = mat
	parent.add_child(mi)
	mi.owner = scene
	return mi


func _make_emissive_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.45
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	return m


func _make_matte_mat(albedo: Color, rough := 0.82) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = 0.04
	return m


func _collect_visible_boxes(root_node: Node, parent_xf: Transform3D, out: Array[Dictionary], skip_names: Array[String]) -> void:
	if root_node.name in skip_names:
		return
	var cur_xf := parent_xf
	if root_node is Node3D:
		cur_xf = parent_xf * (root_node as Node3D).transform
	if root_node is MeshInstance3D:
		var mi := root_node as MeshInstance3D
		if mi.mesh is BoxMesh:
			var bm := mi.mesh as BoxMesh
			var half := bm.size * 0.5
			var c := cur_xf.origin
			var ext := cur_xf.basis.x.abs() * half.x + cur_xf.basis.y.abs() * half.y + cur_xf.basis.z.abs() * half.z
			out.append({"name": str(scene.get_path_to(mi)), "min": c - ext, "max": c + ext})
	for child in root_node.get_children():
		_collect_visible_boxes(child, cur_xf, out, skip_names)


func _audit_no_same_normal_coplanar_overlap(state_name: String, skip_names: Array[String]) -> int:
	var boxes: Array[Dictionary] = []
	_collect_visible_boxes(scene, Transform3D.IDENTITY, boxes, skip_names)
	var violations := 0
	var eps := 0.002
	var area_eps := 0.005
	for i in range(boxes.size()):
		var a := boxes[i]
		var amin: Vector3 = a["min"]
		var amax: Vector3 = a["max"]
		for j in range(i + 1, boxes.size()):
			var b := boxes[j]
			var bmin: Vector3 = b["min"]
			var bmax: Vector3 = b["max"]
			for axis in range(3):
				var o1 := (axis + 1) % 3
				var o2 := (axis + 2) % 3
				var ov1 := minf(amax[o1], bmax[o1]) - maxf(amin[o1], bmin[o1])
				var ov2 := minf(amax[o2], bmax[o2]) - maxf(amin[o2], bmin[o2])
				if ov1 <= area_eps or ov2 <= area_eps:
					continue
				if absf(amin[axis] - bmin[axis]) < eps:
					print("COPLANAR_VIOLATION [%s] -axis%d: %s vs %s" % [state_name, axis, a["name"], b["name"]])
					violations += 1
				if absf(amax[axis] - bmax[axis]) < eps:
					print("COPLANAR_VIOLATION [%s] +axis%d: %s vs %s" % [state_name, axis, a["name"], b["name"]])
					violations += 1
	print("COPLANAR_AUDIT [%s]: boxes=%d violations=%d" % [state_name, boxes.size(), violations])
	return violations


func _add_ration(parent: Node, idx: int, pos: Vector3, mat: Material) -> void:
	var rn := Node3D.new()
	kit.put(parent, rn, "Ration_%d" % idx, pos)
	var box := _box_bounds(rn, "Tin", Vector3(-0.20, 0.02, -0.16), Vector3(0.20, 0.34, 0.16), mat, false)
	box.set_meta("whitebox_preserve", true)
	kit.interactable(rn, "ration_%d" % idx, "冷封配给 #%d" % idx, "Ration #%d" % idx, "拾取", "Take", "pickup_ration_%d" % idx, Vector3(0, 0.25, 0), "Interactable", Vector3(1.1, 1.55, 3.0))


func build() -> void:
	scene = Structure.new()
	scene.name = "CommissaryBlackoutTestbed"
	scene.template_id = "test_commissary_blackout"
	scene.room_label = "Level 3 Commissary Blackout Whitebox"
	scene.lot_size = 44
	kit = Kit.new(scene, WALL_H)

	var level := LevelScript.new()
	level.set_meta("disable_whitebox_studio_lights", true)
	kit.put(scene, level, "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.01, 0.012, 0.016)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.54, 0.60, 0.68)
	we.ambient_light_energy = 0.20
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.tonemap_exposure = 0.88
	env.environment = we
	kit.put(level, env, "WorldEnvironment")

	var floor_mat: Material = WhiteboxRender.get_material("floor")
	var wall_mat: Material = WhiteboxRender.get_material("wall")
	var ceil_mat: Material = WhiteboxRender.get_material("ceiling")
	var door_mat: Material = WhiteboxRender.get_material("door")
	var prop_mat: Material = WhiteboxRender.get_material("prop")
	var crate_mat: Material = _make_matte_mat(Color(0.62, 0.45, 0.26), 0.82)
	var metal_mat: Material = _make_matte_mat(Color(0.24, 0.30, 0.34), 0.64)
	var ration_mat: Material = _make_emissive_mat(Color(0.88, 0.74, 0.32), Color(0.85, 0.65, 0.22), 1.45)
	var dark_wall_mat: Material = _make_matte_mat(Color(0.22, 0.24, 0.28), 0.90)

	# ── 1. Static Architecture (Widened Doorways, Zero Coplanar Overlap) ──
	var arch := kit.group("Architecture")

	# Shelter (Zone 0): x in [-6.00, -2.00], z in [-2.00, 2.00]
	_box_bounds(arch, "Shelter_Floor", Vector3(-6.00, -0.20, -2.00), Vector3(-2.00, 0.00, 2.00), floor_mat)
	_box_bounds(arch, "Shelter_Ceil", Vector3(-6.24, 3.60, -2.24), Vector3(-2.00, 3.80, 2.24), ceil_mat)
	_box_bounds(arch, "Shelter_Wall_W", Vector3(-6.24, 0.00, -2.00), Vector3(-6.00, 3.60, 2.00), door_mat)
	_box_bounds(arch, "Shelter_Wall_N", Vector3(-6.24, 0.00, -2.24), Vector3(-2.00, 3.60, -2.00), wall_mat)
	_box_bounds(arch, "Shelter_Wall_S", Vector3(-6.24, 0.00, 2.00), Vector3(-2.00, 3.60, 2.24), wall_mat)

	# Zone 1 (Entry Commissary): x in [-2.00, 6.00], z in [-4.50, 4.50]
	_box_bounds(arch, "Z1_Floor", Vector3(-2.00, -0.20, -4.50), Vector3(6.00, 0.00, 4.50), floor_mat)
	_box_bounds(arch, "Z1_Ceil", Vector3(-2.00, 4.20, -4.50), Vector3(6.00, 4.40, 4.50), ceil_mat)
	_box_bounds(arch, "Z1_Wall_W_N", Vector3(-2.24, 0.00, -4.50), Vector3(-2.00, 4.20, -2.24), wall_mat)
	_box_bounds(arch, "Z1_Wall_W_N2", Vector3(-2.24, 0.00, -2.00), Vector3(-2.00, 3.60, -1.05), wall_mat)
	_box_bounds(arch, "Z1_Wall_W_S2", Vector3(-2.24, 0.00, 1.05), Vector3(-2.00, 3.60, 2.00), wall_mat)
	_box_bounds(arch, "Z1_Wall_W_S", Vector3(-2.24, 0.00, 2.24), Vector3(-2.00, 4.20, 4.50), wall_mat)
	_box_bounds(arch, "Z1_Wall_W_Top", Vector3(-2.24, 2.55, -1.05), Vector3(-2.00, 3.60, 1.05), wall_mat)
	_box_bounds(arch, "Z1_Wall_W_High", Vector3(-2.24, 3.80, -2.24), Vector3(-2.00, 4.20, 2.24), wall_mat)
	_box_bounds(arch, "Z1_Wall_S", Vector3(-2.24, 0.00, 4.50), Vector3(6.00, 4.20, 4.74), wall_mat)
	# Z1-Z2 Divider (wide central doorway z in [-1.60, 1.60] + catwalk z in [2.60, 4.30])
	_box_bounds(arch, "Z1Z2_Wall_N", Vector3(6.00, 0.00, -4.50), Vector3(6.24, 4.20, -1.60), wall_mat)
	_box_bounds(arch, "Z1Z2_Wall_Mid", Vector3(6.00, 0.00, 1.60), Vector3(6.24, 4.20, 2.60), wall_mat)
	_box_bounds(arch, "Z1Z2_Wall_Top", Vector3(6.00, 2.60, -1.60), Vector3(6.24, 4.20, 1.60), wall_mat)
	_box_bounds(arch, "Z1Z2_Wall_CatTop", Vector3(6.00, 3.60, 2.60), Vector3(6.24, 4.20, 4.50), wall_mat)
	_box_bounds(arch, "Z1_Counter", Vector3(1.80, 0.00, -3.20), Vector3(3.00, 0.82, -2.00), prop_mat)

	# Seamless floor thresholds under divider walls
	_box_bounds(arch, "Thresh_Z1Z2_Mid", Vector3(6.00, -0.20, -1.60), Vector3(6.24, 0.00, 1.60), floor_mat)
	_box_bounds(arch, "Thresh_Z1Z2_Cat", Vector3(6.00, -0.20, 2.60), Vector3(6.24, 0.00, 4.50), metal_mat)
	_box_bounds(arch, "Thresh_Z4Z1", Vector3(-1.00, -0.20, -4.74), Vector3(1.80, 0.00, -4.50), floor_mat)
	_box_bounds(arch, "Thresh_Z2Z3", Vector3(7.80, -0.20, -4.74), Vector3(10.60, 0.00, -4.50), floor_mat)
	_box_bounds(arch, "Thresh_Z3Z4", Vector3(6.00, -0.20, -8.60), Vector3(6.24, 0.00, -6.00), floor_mat)

	# Zone 2 (East Storage)
	_box_bounds(arch, "Z2_Floor_W", Vector3(6.24, -0.20, -4.50), Vector3(7.60, 0.00, 4.50), floor_mat)
	_box_bounds(arch, "Z2_Floor_E", Vector3(10.80, -0.20, -4.50), Vector3(14.00, 0.00, 4.50), floor_mat)
	_box_bounds(arch, "Z2_Floor_Catwalk", Vector3(7.60, -0.20, 2.40), Vector3(10.80, 0.00, 4.50), metal_mat)
	_box_bounds(arch, "Z2_Floor_NorthLip", Vector3(7.60, -0.20, -4.50), Vector3(10.80, 0.00, -2.50), floor_mat)
	_box_bounds(arch, "Z2_Ceil", Vector3(6.24, 4.20, -4.50), Vector3(14.00, 4.40, 4.50), ceil_mat)
	_box_bounds(arch, "Z2_Wall_E", Vector3(14.00, 0.00, -4.50), Vector3(14.24, 4.20, 4.50), wall_mat)
	_box_bounds(arch, "Z2_Wall_S", Vector3(6.00, 0.00, 4.50), Vector3(14.24, 4.20, 4.74), wall_mat)
	_box_bounds(arch, "Z2_RaisedPlat", Vector3(11.60, 0.00, 1.80), Vector3(13.80, 1.02, 4.20), prop_mat)
	_box_bounds(arch, "Z2_StepCrate", Vector3(10.50, 0.00, 2.50), Vector3(11.45, 0.50, 3.50), crate_mat)
	_box_bounds(arch, "Z2_AlcoveWall", Vector3(11.50, 0.00, -1.90), Vector3(13.80, 2.20, -1.66), wall_mat)

	# North Divider Wall (widened doorways: Z4->Z1 [-1.00, 1.80], Z2->Z3 [7.80, 10.60])
	_box_bounds(arch, "MidN_W", Vector3(-2.24, 0.00, -4.74), Vector3(-1.00, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_Mid1", Vector3(1.80, 0.00, -4.74), Vector3(7.80, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_E", Vector3(10.60, 0.00, -4.74), Vector3(14.24, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_Top1", Vector3(-1.00, 2.60, -4.74), Vector3(1.80, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_Top2", Vector3(7.80, 2.60, -4.74), Vector3(10.60, 4.20, -4.50), wall_mat)

	# Zone 3 (North-East Cold Alcove)
	_box_bounds(arch, "Z3_Floor", Vector3(6.24, -0.20, -10.50), Vector3(14.00, 0.00, -4.74), floor_mat)
	_box_bounds(arch, "Z3_Ceil", Vector3(6.24, 4.20, -10.50), Vector3(14.00, 4.40, -4.74), ceil_mat)
	_box_bounds(arch, "Z3_Wall_E", Vector3(14.00, 0.00, -10.50), Vector3(14.24, 4.20, -4.74), wall_mat)
	_box_bounds(arch, "Z3_Wall_N", Vector3(6.00, 0.00, -10.74), Vector3(14.24, 4.20, -10.50), wall_mat)
	_box_bounds(arch, "Z3Z4_Wall_N", Vector3(6.00, 0.00, -10.50), Vector3(6.24, 4.20, -8.60), wall_mat)
	_box_bounds(arch, "Z3Z4_Wall_S", Vector3(6.00, 0.00, -6.00), Vector3(6.24, 4.20, -4.74), wall_mat)
	_box_bounds(arch, "Z3Z4_Wall_Top", Vector3(6.00, 2.60, -8.60), Vector3(6.24, 4.20, -6.00), wall_mat)
	_box_bounds(arch, "Z3_Bulk_S", Vector3(10.80, 0.00, -7.20), Vector3(11.04, 4.20, -4.74), wall_mat)
	_box_bounds(arch, "Z3_Bulk_N", Vector3(10.80, 0.00, -10.50), Vector3(11.04, 4.20, -9.80), wall_mat)
	_box_bounds(arch, "Z3_Bulk_Top", Vector3(10.80, 2.60, -9.80), Vector3(11.04, 4.20, -7.20), wall_mat)

	# Zone 4 (Deep Pantry)
	_box_bounds(arch, "Z4_Floor_W", Vector3(-2.00, -0.20, -10.50), Vector3(1.50, 0.00, -4.74), floor_mat)
	_box_bounds(arch, "Z4_Floor_E", Vector3(4.50, -0.20, -10.50), Vector3(6.00, 0.00, -4.74), floor_mat)
	_box_bounds(arch, "Z4_Floor_RimN", Vector3(1.50, -0.20, -10.50), Vector3(4.50, 0.00, -8.80), floor_mat)
	_box_bounds(arch, "Z4_Ceil", Vector3(-2.00, 4.20, -10.50), Vector3(6.00, 4.40, -4.74), ceil_mat)
	_box_bounds(arch, "Z4_Wall_W", Vector3(-2.24, 0.00, -10.50), Vector3(-2.00, 4.20, -4.74), wall_mat)
	_box_bounds(arch, "Z4_Wall_N", Vector3(-2.24, 0.00, -10.74), Vector3(6.00, 4.20, -10.50), wall_mat)

	# ── 2. Dynamic State Nodes ──
	var dyn := kit.group("DynamicState")

	var sdoor := kit.group("ShelterDoorSealed", dyn)
	_box_bounds(sdoor, "DoorSlab", Vector3(-2.22, 0.02, -1.03), Vector3(-2.02, 2.53, 1.03), door_mat)

	var z3w := kit.group("Zone3_DarkWall", dyn)
	_box_bounds(z3w, "Plug", Vector3(10.82, 0.02, -9.78), Vector3(11.02, 2.58, -7.22), dark_wall_mat)

	var z2f := kit.group("Zone2_CollapseFloor", dyn)
	_box_bounds(z2f, "Deck", Vector3(7.62, -0.18, -2.48), Vector3(10.78, 0.00, 2.38), metal_mat)

	var z4f := kit.group("Zone4_CollapseFloor", dyn)
	_box_bounds(z4f, "Deck", Vector3(1.52, -0.18, -8.78), Vector3(4.48, 0.00, -4.76), metal_mat)

	# Lower-profile movable crate (y=0.92) that slides cleanly away without blocking camera
	var z2c := kit.group("Zone2_MovableClutter", dyn)
	var crate := _box_bounds(z2c, "Crate", Vector3(10.85, 0.02, -3.50), Vector3(11.45, 0.92, -2.20), crate_mat)
	kit.interactable(crate, "clear_z2_clutter", "阻路货箱", "Blocking Crate", "推开", "Push Aside", "clear_z2_clutter", Vector3(-0.4, 0.2, 0), "Interactable", Vector3(1.5, 2.2, 3.8))

	_add_ration(dyn, 1, Vector3(2.40, 0.82, -2.60), ration_mat)
	_add_ration(dyn, 2, Vector3(12.60, 1.02, 3.00), ration_mat)
	_add_ration(dyn, 3, Vector3(12.60, 0.00, -3.10), ration_mat)
	_add_ration(dyn, 4, Vector3(12.40, 0.00, -8.50), ration_mat)
	_add_ration(dyn, 5, Vector3(0.40, 0.00, -9.20), ration_mat)
	_add_ration(dyn, 6, Vector3(5.10, 0.00, -6.20), ration_mat)

	# ── 3. Props & Switches ──
	var props := kit.group("Props")

	var pips := kit.group("ShelterPips", props)
	for i in range(4):
		var zp := -0.60 + float(i) * 0.40
		var pm := _box_bounds(pips, "Pip_%d" % i, Vector3(-1.99, 2.72, zp - 0.10), Vector3(-1.90, 2.90, zp + 0.10), _make_emissive_mat(Color(0.9, 0.25, 0.2), Color(0.9, 0.25, 0.2), 1.0), false)
		pm.set_meta("whitebox_preserve", true)
	var beacon := _box_bounds(pips, "BeaconBar", Vector3(-1.99, 3.05, -0.85), Vector3(-1.90, 3.22, 0.85), _make_emissive_mat(Color(0.35, 0.45, 0.55), Color(0.35, 0.45, 0.55), 0.6), false)
	beacon.set_meta("whitebox_preserve", true)

	# Shelter Seal Latch on North interior wall so sealing steel door is right in camera view!
	var sl := Node3D.new()
	kit.put(props, sl, "ShelterLatch", Vector3(-3.35, 1.28, -1.92))
	var sl_plate := _box_bounds(sl, "Plate", Vector3(-0.14, -0.18, -0.04), Vector3(0.14, 0.18, 0.06), door_mat, false)
	kit.interactable(sl_plate, "seal_shelter", "庇护所气闸闭锁", "Shelter Seal Latch", "封门休眠", "Seal Shelter", "seal_shelter", Vector3(0.0, 0.0, 0.25), "Interactable", Vector3(1.8, 2.6, 4.6))

	# Mid-way Emergency Delay Switch right beside Z2->Z1 return doorway
	var dsw := Node3D.new()
	kit.put(props, dsw, "DelaySwitch", Vector3(5.92, 1.28, 2.10))
	var dplate := _box_bounds(dsw, "Plate", Vector3(-0.04, -0.14, -0.10), Vector3(0.04, 0.14, 0.10), door_mat, false)
	kit.interactable(dplate, "delay_blackout", "应急延时开关 (+5s)", "Emergency Delay (+5s)", "启动", "Activate", "delay_blackout", Vector3(-0.15, 0.0, 0), "Interactable", Vector3(1.5, 2.2, 4.0))
	var dind := _box_bounds(dsw, "Indicator", Vector3(-0.07, 0.04, -0.05), Vector3(-0.04, 0.10, 0.05), _make_emissive_mat(Color(0.3, 0.6, 0.8), Color(0.3, 0.6, 0.8), 0.8), false)
	dind.set_meta("whitebox_preserve", true)

	# Zone 3 Local Light Switch on an open freestanding pedestal (no corner clipping, no through-wall prompt!)
	var z3sw := Node3D.new()
	kit.put(props, z3sw, "Zone3Switch", Vector3(8.30, 0.0, -7.20))
	_box_bounds(z3sw, "Pedestal", Vector3(-0.22, 0.00, -0.22), Vector3(0.22, 1.10, 0.22), prop_mat)
	var z3plate := _box_bounds(z3sw, "Plate", Vector3(-0.14, 1.11, -0.14), Vector3(0.14, 1.20, 0.14), door_mat, false)
	kit.interactable(z3plate, "toggle_z3_light", "冷库局部灯开关", "Cold Alcove Light", "切换", "Toggle", "toggle_z3_light", Vector3(0.0, 0.15, 0.0), "Interactable", Vector3(1.4, 2.0, 3.6))
	var z3ind := _box_bounds(z3sw, "Indicator", Vector3(-0.08, 1.21, -0.08), Vector3(0.08, 1.28, 0.08), _make_emissive_mat(Color(0.3, 0.8, 0.9), Color(0.3, 0.8, 0.9), 1.0), false)
	z3ind.set_meta("whitebox_preserve", true)

	# ── 4. Lighting & Balanced Local Environment Volumes ──
	var lighting := kit.group("Lighting")
	_add_light(lighting, "ShelterLight", Vector3(-4.0, 3.20, 0.0), Color(0.76, 0.96, 0.88), 1.25, 7.5)
	_add_light(lighting, "Zone1Light", Vector3(2.0, 3.80, 0.0), Color(0.80, 0.88, 0.96), 1.15, 11.0)
	_add_light(lighting, "Zone2Light", Vector3(10.0, 3.80, 0.0), Color(0.72, 0.84, 0.94), 1.10, 11.5)
	_add_light(lighting, "Zone3Light", Vector3(9.6, 3.80, -7.6), Color(0.64, 0.82, 0.92), 1.05, 10.0)
	_add_light(lighting, "Zone4Light", Vector3(2.0, 3.80, -7.6), Color(0.64, 0.80, 0.90), 1.05, 10.5)
	_add_light(lighting, "Z3DoorFillLight", Vector3(6.10, 2.35, -7.30), Color(0.54, 0.72, 0.86), 0.42, 4.8)

	var env_vols := kit.group("EnvironmentVolumes")
	var vol_lit := LocalEnvVol.new()
	vol_lit.active = true
	vol_lit.priority = 10
	vol_lit.box_size = Vector3(28.0, 8.0, 22.0)
	vol_lit.blend_distance = 0.5
	vol_lit.blend_speed = 10.0
	vol_lit.ambient_light_color = Color(0.54, 0.60, 0.68)
	vol_lit.ambient_light_energy = 0.20
	vol_lit.background_color = Color(0.01, 0.012, 0.016)
	vol_lit.tonemap_exposure = 0.88
	vol_lit.fog_enabled = false
	vol_lit.whitebox_fresnel_strength = 0.04
	kit.put(env_vols, vol_lit, "EnvVol_Lit", Vector3(4.0, 2.0, -3.0))

	_add_dark_vol(env_vols, "EnvVol_Z1Dark", Vector3(2.0, 2.0, 0.0), Vector3(8.0, 4.4, 9.0))
	_add_dark_vol(env_vols, "EnvVol_Z2Dark", Vector3(10.0, 2.0, 0.0), Vector3(8.0, 4.4, 9.0))
	_add_dark_vol(env_vols, "EnvVol_Z3Dark", Vector3(10.0, 2.0, -7.6), Vector3(8.0, 4.4, 6.0))
	_add_dark_vol(env_vols, "EnvVol_Z4Dark", Vector3(2.0, 2.0, -7.6), Vector3(8.0, 4.4, 6.0))

	var player := PlayerScript.new()
	player.hero_id = "whitebox"
	player.allow_lamp_toggle = false
	player.allow_crouch = true
	player.allow_controller_actions = true
	kit.put(scene, player, "Player", Vector3(1.40, 0.02, 1.50))

	var v1 := _audit_no_same_normal_coplanar_overlap("FORAGING", ["ShelterDoorSealed", "Player"])
	var v2 := _audit_no_same_normal_coplanar_overlap("BLACKOUT_SEALED", ["Zone3_DarkWall", "Zone2_CollapseFloor", "Zone4_CollapseFloor", "Player"])
	assert(v1 == 0 and v2 == 0, "Level 3 coplanar audit failed! v1=%d v2=%d" % [v1, v2])

	var ps := PackedScene.new()
	assert(ps.pack(scene) == OK, "pack failed")
	assert(ResourceSaver.save(ps, OUT_PATH) == OK, "save failed")
	print("saved %s (%d nodes): OK" % [OUT_PATH, _count_nodes(scene)])
	scene.free()


func _add_light(parent: Node, lname: String, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = true
	kit.put(parent, l, lname, pos)


func _add_dark_vol(parent: Node, vname: String, pos: Vector3, sz: Vector3) -> void:
	var vol := LocalEnvVol.new()
	vol.active = false
	vol.priority = 25
	vol.box_size = sz
	vol.blend_distance = 0.45
	vol.blend_speed = 14.0
	vol.ambient_light_color = Color(0.05, 0.08, 0.12)
	vol.ambient_light_energy = 0.08
	vol.background_color = Color(0.005, 0.008, 0.012)
	vol.tonemap_exposure = 0.82
	vol.fog_enabled = true
	vol.fog_light_color = Color(0.01, 0.015, 0.022)
	vol.fog_light_energy = 0.15
	vol.fog_density = 0.042
	vol.whitebox_fresnel_strength = 0.02
	kit.put(parent, vol, vname, pos)


func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n
