extends SceneTree
## Builds `levels/whitebox/1-3/1-3.tscn` (Round 2):
## - Widened Z2->Z3 (2.8m) and Z4->Z1 (2.8m) doorways to eliminate wall-corner snagging.
## - Moved Zone3Switch to an open center-west pedestal (zero corner camera clipping).
## - Moved ShelterLatch to Shelter North interior wall so sealed door visibly slams shut in frame.
## - Added EnvVol_Lit and faint cold shadow floor for dark volumes (no flat pure-black occlusion).

const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const LevelScript := preload("res://levels/whitebox/1-3/CommissaryBlackoutLevel.gd")
const PlayerScript := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const MonolithicStairBuilder := preload("res://levels/_shared/MonolithicStairBuilder.gd")

const OUT_PATH := "res://levels/whitebox/1-3/1-3.tscn"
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
	kit.interactable(rn, "ration_%d" % idx, "冷封配给 #%d" % idx, "冷封配给 #%d" % idx, "拾取", "拾取", "pickup_ration_%d" % idx, Vector3(0, 0.25, 0), "Interactable", Vector3(1.1, 1.55, 3.0))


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
	# Continuous full-footprint roof slab covering Z1–Z4 AND both 0.24m divider-wall strips (zero roof gaps, zero coplanar overlap)
	_box_bounds(arch, "Z1_Floor", Vector3(-2.00, -0.20, -4.50), Vector3(6.00, 0.00, 4.50), floor_mat)
	_box_bounds(arch, "Commissary_MainCeil", Vector3(-2.00, 4.20, -10.50), Vector3(14.00, 4.40, 4.50), ceil_mat)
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
	# Z2 ceiling covered seamlessly by Commissary_MainCeil
	_box_bounds(arch, "Z2_Wall_E", Vector3(14.00, 0.00, -4.50), Vector3(14.24, 4.20, 4.50), wall_mat)
	_box_bounds(arch, "Z2_Wall_S", Vector3(6.00, 0.00, 4.50), Vector3(14.24, 4.20, 4.74), wall_mat)
	_box_bounds(arch, "Z2_RaisedPlat", Vector3(11.60, 0.00, 1.80), Vector3(13.80, 1.02, 4.20), prop_mat)
	MonolithicStairBuilder.build_flight(arch, scene, "Z2_MezzStair", Vector3(9.80, 0.00, 3.15), Vector3(11.60, 1.02, 3.15), 0.84, 5, metal_mat)
	_box_bounds(arch, "Z2_AlcoveWall", Vector3(11.50, 0.00, -1.90), Vector3(13.80, 2.20, -1.66), wall_mat)

	# North Divider Wall (widened doorways: Z4->Z1 [-1.00, 1.80], Z2->Z3 [7.80, 10.60])
	_box_bounds(arch, "MidN_W", Vector3(-2.24, 0.00, -4.74), Vector3(-1.00, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_Mid1", Vector3(1.80, 0.00, -4.74), Vector3(7.80, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_E", Vector3(10.60, 0.00, -4.74), Vector3(14.24, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_Top1", Vector3(-1.00, 2.60, -4.74), Vector3(1.80, 4.20, -4.50), wall_mat)
	_box_bounds(arch, "MidN_Top2", Vector3(7.80, 2.60, -4.74), Vector3(10.60, 4.20, -4.50), wall_mat)

	# Zone 3 (North-East Cold Alcove)
	_box_bounds(arch, "Z3_Floor", Vector3(6.24, -0.20, -10.50), Vector3(14.00, 0.00, -4.74), floor_mat)
	# Z3 ceiling covered seamlessly by Commissary_MainCeil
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
	# Z4 ceiling covered seamlessly by Commissary_MainCeil
	_box_bounds(arch, "Z4_Wall_W", Vector3(-2.24, 0.00, -10.50), Vector3(-2.00, 4.20, -4.74), wall_mat)
	_box_bounds(arch, "Z4_Wall_N", Vector3(-2.24, 0.00, -10.74), Vector3(6.00, 4.20, -10.50), wall_mat)

	# ── 1b. Layered Industrial Terrain Complexity (Trusses, Shelving, Columns, Grates, Zero-Coplanar) ──
	var terrain := kit.group("IndustrialTerrain", arch)
	var steel_beam_mat: Material = _make_matte_mat(Color(0.18, 0.22, 0.26), 0.56)
	var shelf_wood_mat: Material = _make_matte_mat(Color(0.46, 0.34, 0.22), 0.80)
	var grate_mat: Material = _make_matte_mat(Color(0.14, 0.17, 0.20), 0.48)

	# Overhead structural steel beams (cast dramatic shadow bands during rolling blackout)
	for bx in [0.20, 3.80]:
		_box_bounds(terrain, "Z1_Beam_%d" % int(bx * 10), Vector3(bx - 0.14, 3.74, -4.42), Vector3(bx + 0.14, 4.14, 4.42), steel_beam_mat, false)
	for bx2 in [8.20, 12.20]:
		_box_bounds(terrain, "Z2_Beam_%d" % int(bx2 * 10), Vector3(bx2 - 0.14, 3.74, -4.42), Vector3(bx2 + 0.14, 4.14, 4.42), steel_beam_mat, false)
	for bz3 in [-9.20, -6.40]:
		_box_bounds(terrain, "Z3_Beam_%d" % int(absf(bz3) * 10), Vector3(6.32, 3.74, bz3 - 0.14), Vector3(13.92, 4.14, bz3 + 0.14), steel_beam_mat, false)
	for bz4 in [-9.20, -6.40]:
		_box_bounds(terrain, "Z4_Beam_%d" % int(absf(bz4) * 10), Vector3(-1.92, 3.74, bz4 - 0.14), Vector3(5.92, 4.14, bz4 + 0.14), steel_beam_mat, false)

	# Z1 Sightline-framing supply rack & structural corner column (preserves spawn->shelter->ration sightline)
	_box_bounds(terrain, "Z1_SouthRack_Base", Vector3(-0.30, 0.01, 2.75), Vector3(1.15, 0.92, 3.65), shelf_wood_mat, true)
	_box_bounds(terrain, "Z1_SouthRack_Top", Vector3(-0.24, 0.94, 2.81), Vector3(1.09, 1.78, 3.59), crate_mat, true)
	_box_bounds(terrain, "Z1_Column_NE", Vector3(4.55, 0.01, -3.95), Vector3(5.05, 4.15, -3.45), steel_beam_mat, true)
	_box_bounds(terrain, "Z1_FloorGrate", Vector3(-0.80, 0.004, -1.80), Vector3(0.40, 0.022, 0.80), grate_mat, false)

	# Z2 Mezzanine guardrail & catwalk support stanchions
	_box_bounds(terrain, "Z2_MezzRail_W", Vector3(11.62, 1.03, 1.82), Vector3(11.74, 1.88, 2.42), steel_beam_mat, true)
	_box_bounds(terrain, "Z2_MezzRail_N", Vector3(11.76, 1.03, 1.82), Vector3(13.78, 1.88, 1.94), steel_beam_mat, true)
	_box_bounds(terrain, "Z2_CatwalkPost_W", Vector3(7.68, 0.01, 2.46), Vector3(7.92, 3.72, 2.70), steel_beam_mat, true)
	_box_bounds(terrain, "Z2_CatwalkPost_E", Vector3(10.52, 0.01, 2.46), Vector3(10.76, 3.72, 2.70), steel_beam_mat, true)
	_box_bounds(terrain, "Z2_SouthBaffle", Vector3(8.10, 0.01, 3.72), Vector3(9.90, 1.45, 4.38), crate_mat, true)

	# Z3 Cold-storage side shelving & drainage grate (clear of Zone3Switch at 8.3,-7.2 and Z3->Z4 doorway)
	_box_bounds(terrain, "Z3_ColdShelf_NW", Vector3(6.48, 0.01, -10.35), Vector3(7.55, 2.15, -9.55), metal_mat, true)
	_box_bounds(terrain, "Z3_ColdShelf_NE", Vector3(11.30, 0.01, -10.35), Vector3(13.70, 2.25, -9.65), metal_mat, true)
	_box_bounds(terrain, "Z3_DrainGrate", Vector3(7.40, 0.004, -8.30), Vector3(10.20, 0.022, -7.85), grate_mat, false)

	# Z4 Deep pantry staggered shelving island & pit rim curbs (frames collapse pit dramatically)
	_box_bounds(terrain, "Z4_PantryShelf_W", Vector3(-1.82, 0.01, -8.10), Vector3(-0.92, 2.10, -5.85), shelf_wood_mat, true)
	_box_bounds(terrain, "Z4_PitCurb_W", Vector3(1.36, 0.004, -8.76), Vector3(1.49, 0.09, -4.82), steel_beam_mat, false)
	_box_bounds(terrain, "Z4_PitCurb_E", Vector3(4.51, 0.004, -8.76), Vector3(4.64, 0.09, -4.82), steel_beam_mat, false)
	_box_bounds(terrain, "Z4_PitCurb_N", Vector3(1.52, 0.004, -8.94), Vector3(4.48, 0.09, -8.81), steel_beam_mat, false)

	# ── 1c. Unified Conduit Language (Upper-Layer Water Pipes + Floor Matte Black Flat Cables) ──
	var conduits := kit.group("Conduits", arch)
	var pipe_mat: Material = _make_matte_mat(Color(0.24, 0.44, 0.50), 0.36)
	var flat_cable_mat: Material = _make_matte_mat(Color(0.07, 0.075, 0.09), 0.72)
	var glass_cage_mat := StandardMaterial3D.new()
	glass_cage_mat.albedo_color = Color(0.56, 0.80, 0.90, 0.28)
	glass_cage_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_cage_mat.roughness = 0.18
	glass_cage_mat.metallic = 0.12
	var cone_mat := StandardMaterial3D.new()
	cone_mat.albedo_color = Color(1.0, 0.86, 0.48, 0.22)
	cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cone_mat.emission_enabled = true
	cone_mat.emission = Color(1.0, 0.84, 0.44)
	cone_mat.emission_energy_multiplier = 1.4
	cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Overhead water/hydraulic pipes (strictly upper layer y in [3.48, 3.60], below steel beams y=3.74)
	_box_bounds(conduits, "OverheadPipe_Z1_Winch", Vector3(2.10, 3.48, -2.66), Vector3(4.92, 3.60, -2.54), pipe_mat, false)
	_box_bounds(conduits, "OverheadPipe_Z2_Release", Vector3(7.10, 3.48, 2.94), Vector3(12.66, 3.60, 3.06), pipe_mat, false)
	_box_bounds(conduits, "OverheadPipe_Z4_Winch", Vector3(0.40, 3.48, -9.26), Vector3(3.10, 3.60, -9.14), pipe_mat, false)
	_box_bounds(conduits, "OverheadPipe_Z4_Drop", Vector3(2.94, 3.48, -9.12), Vector3(3.06, 3.60, -7.14), pipe_mat, false)

	# Floor-hugging matte black flat power cables (y in [0.005, 0.014], clear of floor grates & pedestals)
	_box_bounds(conduits, "FlatCable_Z1_Winch", Vector3(3.06, 0.005, -2.66), Vector3(4.56, 0.014, -2.54), flat_cable_mat, false)
	_box_bounds(conduits, "FlatCable_Aux_Z2", Vector3(7.04, 0.005, -4.24), Vector3(7.16, 0.014, 2.66), flat_cable_mat, false)
	_box_bounds(conduits, "FlatCable_Z3_LightShaper", Vector3(8.56, 0.005, -7.24), Vector3(9.86, 0.014, -7.12), flat_cable_mat, false)
	_box_bounds(conduits, "FlatCable_Z4_Winch", Vector3(0.74, 0.005, -10.10), Vector3(5.65, 0.014, -9.98), flat_cable_mat, false)

	# Visible delivery frames: Z1 Overhead Trolley Rail, Z2 Mezzanine Glass Cage + Chute, Z3 Light-Solidified Rail, Z4 Pit Gantry
	_box_bounds(conduits, "Z1_TrolleyRail", Vector3(2.26, 3.22, -2.74), Vector3(2.54, 3.34, -2.46), metal_mat, false)
	_box_bounds(conduits, "Z2_DeliveryCage_Glass", Vector3(12.22, 1.56, 2.62), Vector3(12.98, 2.38, 3.38), glass_cage_mat, false)
	_box_bounds(conduits, "Z2_DeliveryHopper", Vector3(11.42, 0.01, 0.22), Vector3(12.18, 0.80, 0.98), metal_mat, true)
	_box_bounds(conduits, "Z3_DeliveryPedestal", Vector3(9.96, 0.01, -8.84), Vector3(10.64, 0.82, -8.16), metal_mat, true)
	_box_bounds(conduits, "Z4_GantryBeam", Vector3(1.56, 3.26, -7.30), Vector3(4.44, 3.40, -7.10), metal_mat, false)
	_box_bounds(conduits, "Z4_LandingPad", Vector3(2.04, 0.006, -9.66), Vector3(2.76, 0.08, -9.02), metal_mat, false)

	# ── 2. Dynamic State Nodes ──
	var dyn := kit.group("DynamicState")

	var sdoor := kit.group("ShelterDoorSealed", dyn)
	sdoor.position = Vector3(0.0, 0.02, 0.0)
	_box_bounds(sdoor, "DoorSlab", Vector3(-2.22, 0.00, -1.03), Vector3(-2.02, 2.51, 1.03), door_mat)

	var z3w := kit.group("Zone3_DarkWall", dyn)
	_box_bounds(z3w, "Plug", Vector3(10.82, 0.02, -9.78), Vector3(11.02, 2.58, -7.22), dark_wall_mat)

	var z3_cone := kit.group("Z3_LightShaperCone", dyn)
	var z3_cone_mesh := _box_bounds(z3_cone, "Beam", Vector3(10.35, 0.88, -8.76), Vector3(12.65, 2.18, -8.24), cone_mat, false)
	z3_cone_mesh.set_meta("whitebox_preserve", true)
	z3_cone.visible = false

	var z2f := kit.group("Zone2_CollapseFloor", dyn)
	_box_bounds(z2f, "Deck", Vector3(7.62, -0.18, -2.48), Vector3(10.78, 0.00, 2.38), metal_mat)

	var z4f := kit.group("Zone4_CollapseFloor", dyn)
	_box_bounds(z4f, "Deck", Vector3(1.52, -0.18, -8.78), Vector3(4.48, 0.00, -4.76), metal_mat)

	# Movable crate physically blocking the Z2->Z3 doorway (x in [7.80, 10.60], z = -4.50); slides east (+X) when pushed aside
	var z2c := kit.group("Zone2_MovableClutter", dyn)
	var crate := _box_bounds(z2c, "Crate", Vector3(7.88, 0.02, -4.44), Vector3(10.52, 1.24, -3.74), crate_mat)
	kit.interactable(crate, "clear_z2_clutter", "挡路木箱", "挡路木箱", "推开", "推开", "clear_z2_clutter", Vector3(0.0, 0.35, 0.45), "Interactable", Vector3(1.8, 2.4, 4.0))

	# Deep Pantry Powered Security Gates (locked until Z2 Aux Breaker is engaged)
	var gate_mat: Material = _make_matte_mat(Color(0.20, 0.24, 0.28), 0.50)
	var gate_e := kit.group("DeepPantryGate_E", dyn)
	gate_e.position = Vector3(0.0, 0.02, 0.0)
	_box_bounds(gate_e, "TopRail", Vector3(6.05, 2.32, -8.56), Vector3(6.19, 2.48, -6.04), gate_mat, true)
	_box_bounds(gate_e, "MidRail", Vector3(6.05, 1.12, -8.56), Vector3(6.19, 1.32, -6.04), gate_mat, true)
	_box_bounds(gate_e, "LowRail", Vector3(6.05, 0.02, -8.56), Vector3(6.19, 0.18, -6.04), gate_mat, true)
	for gi in range(5):
		var gz := -8.25 + float(gi) * 0.48
		_box_bounds(gate_e, "Bar_%d" % gi, Vector3(6.08, 0.20, gz - 0.04), Vector3(6.16, 2.30, gz + 0.04), metal_mat, false)
	var gate_e_ind := _box_bounds(gate_e, "StatusBar", Vector3(6.04, 2.50, -7.80), Vector3(6.20, 2.55, -6.80), _make_emissive_mat(Color(0.95, 0.24, 0.18), Color(0.95, 0.24, 0.18), 1.5), false)
	gate_e_ind.set_meta("whitebox_preserve", true)

	var gate_s := kit.group("DeepPantryGate_S", dyn)
	gate_s.position = Vector3(0.0, 0.02, 0.0)
	_box_bounds(gate_s, "TopRail", Vector3(-0.96, 2.32, -4.69), Vector3(1.76, 2.48, -4.55), gate_mat, true)
	_box_bounds(gate_s, "MidRail", Vector3(-0.96, 1.12, -4.69), Vector3(1.76, 1.32, -4.55), gate_mat, true)
	_box_bounds(gate_s, "LowRail", Vector3(-0.96, 0.02, -4.69), Vector3(1.76, 0.18, -4.55), gate_mat, true)
	for gj in range(5):
		var gx := -0.60 + float(gj) * 0.50
		_box_bounds(gate_s, "Bar_%d" % gj, Vector3(gx - 0.04, 0.20, -4.66), Vector3(gx + 0.04, 2.30, -4.58), metal_mat, false)
	var gate_s_ind := _box_bounds(gate_s, "StatusBar", Vector3(-0.20, 2.50, -4.70), Vector3(1.00, 2.55, -4.54), _make_emissive_mat(Color(0.95, 0.24, 0.18), Color(0.95, 0.24, 0.18), 1.5), false)
	gate_s_ind.set_meta("whitebox_preserve", true)

	# Rations start VISIBLE yet UNREACHABLE until delivered by their mechanisms (Sightline-Entity Separation!)
	_add_ration(dyn, 1, Vector3(2.40, 2.75, -2.60), ration_mat)  # Z1 overhead trolley -> lowered to (2.40, 0.82, -2.60)
	_add_ration(dyn, 2, Vector3(12.60, 1.78, 3.00), ration_mat)  # Z2 glass cage -> delivered to hopper (11.80, 0.80, 0.60)
	_add_ration(dyn, 3, Vector3(12.40, 1.35, -8.50), ration_mat) # Z3 cold alcove -> light-solidified rail to (10.30, 0.82, -8.50)
	_add_ration(dyn, 4, Vector3(3.00, 2.55, -7.20), ration_mat)  # Z4 pit gantry -> lowered to north rim (2.40, 0.08, -9.34)
	_add_ration(dyn, 5, Vector3(12.60, 1.78, -3.10), ration_mat) # Bonus reserve delivered with Z2 valve
	_add_ration(dyn, 6, Vector3(3.60, 2.55, -7.20), ration_mat)  # Bonus reserve delivered with Z4 winch

	# ── 3. Props & Switches ──
	var props := kit.group("Props")

	var pips := kit.group("ShelterPips", props)
	for i in range(4):
		var zp := -0.60 + float(i) * 0.40
		var pm := _box_bounds(pips, "Pip_%d" % i, Vector3(-1.99, 2.72, zp - 0.10), Vector3(-1.90, 2.90, zp + 0.10), _make_emissive_mat(Color(0.9, 0.25, 0.2), Color(0.9, 0.25, 0.2), 1.0), false)
		pm.set_meta("whitebox_preserve", true)
	var beacon := _box_bounds(pips, "BeaconBar", Vector3(-1.99, 3.05, -0.85), Vector3(-1.90, 3.22, 0.85), _make_emissive_mat(Color(0.35, 0.45, 0.55), Color(0.35, 0.45, 0.55), 0.6), false)
	beacon.set_meta("whitebox_preserve", true)

	# Shelter Hydraulic Airlock Seal Valve on North interior wall so sealing steel door is right in camera view!
	var sl := Node3D.new()
	kit.put(props, sl, "ShelterLatch", Vector3(-3.35, 1.28, -1.92))
	var sl_plate := _box_bounds(sl, "Plate", Vector3(-0.14, -0.18, -0.04), Vector3(0.14, 0.18, 0.06), door_mat, false)
	kit.interactable(sl_plate, "seal_shelter", "液压气闸降门阀", "液压气闸降门阀", "拉下降门阀", "拉下降门阀", "seal_shelter", Vector3(0.0, 0.0, 0.25), "Interactable", Vector3(1.2, 1.5, 3.2))
	var sl_handle := _box_bounds(sl, "ValveHandle", Vector3(-0.12, -0.03, 0.07), Vector3(0.12, 0.03, 0.11), metal_mat, false)
	sl_handle.set_meta("whitebox_preserve", true)
	var sl_ind := _box_bounds(sl, "LockIndicator", Vector3(-0.10, 0.20, -0.02), Vector3(0.10, 0.26, 0.05), _make_emissive_mat(Color(0.35, 0.45, 0.55), Color(0.35, 0.45, 0.55), 0.7), false)
	sl_ind.set_meta("whitebox_preserve", true)

	# Zone 2 Auxiliary Power Breaker (unlocks Deep Pantry gates & powers deep cold-storage grid)
	var aux := Node3D.new()
	kit.put(props, aux, "AuxBreaker", Vector3(7.10, 1.28, -4.40))
	var aux_box := _box_bounds(aux, "Box", Vector3(-0.28, -0.36, -0.08), Vector3(0.28, 0.36, 0.08), metal_mat, false)
	kit.interactable(aux_box, "activate_aux_breaker", "备用配电分闸", "备用配电分闸", "合闸供电（解锁深区）", "合闸供电（解锁深区）", "activate_aux_breaker", Vector3(0.0, 0.0, 0.25), "Interactable", Vector3(1.5, 2.2, 4.0))
	var aux_handle := _box_bounds(aux, "LeverHandle", Vector3(-0.14, -0.04, 0.09), Vector3(0.14, 0.04, 0.15), door_mat, false)
	aux_handle.set_meta("whitebox_preserve", true)
	var aux_ind := _box_bounds(aux, "Indicator", Vector3(-0.16, 0.22, 0.09), Vector3(0.16, 0.30, 0.13), _make_emissive_mat(Color(1.0, 0.62, 0.16), Color(1.0, 0.62, 0.16), 1.4), false)
	aux_ind.set_meta("whitebox_preserve", true)

	# Mid-way Emergency Delay Switch right beside Z2->Z1 return doorway (+8s & 5s floodlight boost)
	var dsw := Node3D.new()
	kit.put(props, dsw, "DelaySwitch", Vector3(5.92, 1.28, 2.10))
	var dplate := _box_bounds(dsw, "Plate", Vector3(-0.04, -0.14, -0.10), Vector3(0.04, 0.14, 0.10), door_mat, false)
	kit.interactable(dplate, "delay_blackout", "应急延时拉闸（+8秒·强光）", "应急延时拉闸（+8秒·强光）", "拉闸重启应急灯", "拉闸重启应急灯", "delay_blackout", Vector3(-0.15, 0.0, 0), "Interactable", Vector3(1.5, 2.2, 4.0))
	var dind := _box_bounds(dsw, "Indicator", Vector3(-0.07, 0.04, -0.05), Vector3(-0.04, 0.10, 0.05), _make_emissive_mat(Color(0.3, 0.6, 0.8), Color(0.3, 0.6, 0.8), 0.8), false)
	dind.set_meta("whitebox_preserve", true)

	# Zone 3 Local Light Switch on an open freestanding pedestal (no corner clipping, no through-wall prompt!)
	var z3sw := Node3D.new()
	kit.put(props, z3sw, "Zone3Switch", Vector3(8.30, 0.0, -7.20))
	_box_bounds(z3sw, "Pedestal", Vector3(-0.22, 0.00, -0.22), Vector3(0.22, 1.10, 0.22), prop_mat)
	var z3plate := _box_bounds(z3sw, "Plate", Vector3(-0.14, 1.11, -0.14), Vector3(0.14, 1.20, 0.14), door_mat, false)
	kit.interactable(z3plate, "toggle_z3_light", "冷藏隔间灯", "冷藏隔间灯", "开关", "开关", "toggle_z3_light", Vector3(0.0, 0.15, 0.0), "Interactable", Vector3(1.4, 2.0, 3.6))
	var z3ind := _box_bounds(z3sw, "Indicator", Vector3(-0.08, 1.21, -0.08), Vector3(0.08, 1.28, 0.08), _make_emissive_mat(Color(0.24, 0.20, 0.20), Color(0.42, 0.16, 0.16), 0.22), false)
	z3ind.set_meta("whitebox_preserve", true)

	# ── 3b. Mechanism-Driven Ration Delivery Consoles (Sightline-Entity Separation) ──
	# 1) Z1 Overhead Trolley Winch Console (lowers Ration #1 from y=2.75 ceiling rail onto Z1 Counter)
	var z1_winch := Node3D.new()
	kit.put(props, z1_winch, "Z1_WinchConsole", Vector3(4.85, 0.0, -2.60))
	_box_bounds(z1_winch, "Pedestal", Vector3(-0.24, 0.01, -0.24), Vector3(0.24, 1.08, 0.24), metal_mat)
	var z1_wplate := _box_bounds(z1_winch, "Plate", Vector3(-0.16, 1.09, -0.16), Vector3(0.16, 1.19, 0.16), door_mat, false)
	kit.interactable(z1_wplate, "deliver_ration_1", "天车绞盘控制台", "天车绞盘控制台", "降下悬吊配给 #1", "降下悬吊配给 #1", "deliver_ration_1", Vector3(0.0, 0.18, 0.0), "Interactable", Vector3(1.4, 2.2, 3.8))
	var z1_wind := _box_bounds(z1_winch, "Indicator", Vector3(-0.10, 1.20, -0.10), Vector3(0.10, 1.27, 0.10), _make_emissive_mat(Color(0.95, 0.72, 0.24), Color(0.95, 0.72, 0.24), 1.35), false)
	z1_wind.set_meta("whitebox_preserve", true)

	# 2) Z2 Overhead Hydraulic Pipe Release Valve on elevated mezzanine overlook (climb monolithic stair to pull valve!)
	var z2_valve := Node3D.new()
	kit.put(props, z2_valve, "Z2_PipeReleaseValve", Vector3(12.60, 1.02, 3.85))
	_box_bounds(z2_valve, "Pedestal", Vector3(-0.24, 0.01, -0.24), Vector3(0.24, 1.08, 0.24), metal_mat)
	var z2_vplate := _box_bounds(z2_valve, "Plate", Vector3(-0.16, 1.09, -0.16), Vector3(0.16, 1.19, 0.16), door_mat, false)
	kit.interactable(z2_vplate, "deliver_ration_2", "上层水压放料阀", "上层水压放料阀", "泄压滑送配给 #2", "泄压滑送配给 #2", "deliver_ration_2", Vector3(0.0, 0.18, 0.0), "Interactable", Vector3(1.4, 2.2, 3.8))
	var z2_vind := _box_bounds(z2_valve, "Indicator", Vector3(-0.10, 1.20, -0.10), Vector3(0.10, 1.27, 0.10), _make_emissive_mat(Color(0.32, 0.78, 0.92), Color(0.32, 0.78, 0.92), 1.35), false)
	z2_vind.set_meta("whitebox_preserve", true)

	# 3) Z3 Cold-Storage Light-Solidification Emitter (solidifies conveyor rail & delivers Ration #3 after dark wall dissolves)
	var z3_emit := Node3D.new()
	kit.put(props, z3_emit, "Z3_LightShaperEmitter", Vector3(10.15, 0.0, -6.50))
	_box_bounds(z3_emit, "Pedestal", Vector3(-0.24, 0.01, -0.24), Vector3(0.24, 1.12, 0.24), metal_mat)
	var z3_eplate := _box_bounds(z3_emit, "Plate", Vector3(-0.16, 1.13, -0.16), Vector3(0.16, 1.24, 0.16), door_mat, false)
	kit.interactable(z3_eplate, "engage_z3_light_shaper", "冷藏库光照定型仪", "冷藏库光照定型仪", "开启光照定型送出配给 #3", "开启光照定型送出配给 #3", "engage_z3_light_shaper", Vector3(0.0, 0.18, 0.0), "Interactable", Vector3(1.4, 2.2, 3.8))
	var z3_eind := _box_bounds(z3_emit, "Indicator", Vector3(-0.10, 1.25, -0.10), Vector3(0.10, 1.33, 0.10), _make_emissive_mat(Color(1.0, 0.82, 0.32), Color(1.0, 0.82, 0.32), 1.45), false)
	z3_eind.set_meta("whitebox_preserve", true)

	# 4) Z4 Deep Pantry Counterweight Winch (lowers Ration #4 & #6 from overhead collapse-pit gantry to north rim pad)
	var z4_winch := Node3D.new()
	kit.put(props, z4_winch, "Z4_CounterweightWinch", Vector3(0.45, 0.0, -9.55))
	_box_bounds(z4_winch, "Pedestal", Vector3(-0.24, 0.01, -0.24), Vector3(0.24, 1.08, 0.24), metal_mat)
	var z4_wplate := _box_bounds(z4_winch, "Plate", Vector3(-0.16, 1.09, -0.16), Vector3(0.16, 1.19, 0.16), door_mat, false)
	kit.interactable(z4_wplate, "deliver_ration_4", "深库配重绞盘", "深库配重绞盘", "降下悬吊配给托盘 #4", "降下悬吊配给托盘 #4", "deliver_ration_4", Vector3(0.0, 0.18, 0.0), "Interactable", Vector3(1.4, 2.2, 3.8))
	var z4_wind := _box_bounds(z4_winch, "Indicator", Vector3(-0.10, 1.20, -0.10), Vector3(0.10, 1.27, 0.10), _make_emissive_mat(Color(0.95, 0.54, 0.22), Color(0.95, 0.54, 0.22), 1.35), false)
	z4_wind.set_meta("whitebox_preserve", true)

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
