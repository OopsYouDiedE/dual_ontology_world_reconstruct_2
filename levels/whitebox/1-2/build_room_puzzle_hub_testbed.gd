extends SceneTree
## Builds `levels/whitebox/1-2/1-2.tscn`
## Level 2 Procedural Roguelike Room Foundation Template (CELL = 2.4m, HALF_STEP = 1.6m, 9×9 board):
## - Powered by `RogueRoomGenerator.generate_run(202602, &"level2_fixed")` + `RoomPuzzleBoard3D.use_rogue_solver = true`.
## - All 6 polyomino & composite rooms built via `ProceduralRoomBuilder3D.build_piece_geometry(piece, spec)`:
##     T_SunkenPump (下沉泵房), I_RelayStair (折步电驿厅), L_GravityAqueduct (高台蓄水廊),
##     Z_ArcSubstation (弧光变电廊), Comp_SkylightAtrium (采光中庭), Comp_VirtualBridgeHall (虚空光桥厅).
## - Upgraded 1900 liminal fixed landmarks (all `whitebox_preserve = true`, strict zero-coplanarity,
##   strictly no pocket watches or lanterns):
##     HB (+0.0m), SouthVault (+0.0m), EastArchive (+1.6m), WestWorkshop (+1.6m), EXIT (+3.2m).

const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const LevelScript := preload("res://levels/whitebox/1-2/RoomPuzzleHubLevel.gd")
const PlayerScript := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const BoardScript := preload("res://world/structure/RoomPuzzleBoard3D.gd")
const PieceScript := preload("res://world/structure/RoomPuzzlePiece3D.gd")
const RoomSpecScript := preload("res://world/structure/rogue/RoomSpec.gd")
const RogueGenScript := preload("res://world/structure/rogue/RogueRoomGenerator.gd")
const RoomBuilderScript := preload("res://world/structure/rogue/ProceduralRoomBuilder3D.gd")
const SolverScript := preload("res://world/structure/rogue/BoardNetworkSolver.gd")
const SurveyLoopsScript := preload("res://levels/whitebox/1-2/SurveyVerticalLoopsBuilder.gd")

const OUT_PATH := "res://levels/whitebox/1-2/1-2.tscn"
const LEVEL2_SEED := 202602
const CELL := 2.40
const HALF_STEP := 1.60
const WALL_H := 3.20
const WALL_T := 0.14
const FLOOR_T := 0.18
const INSET := 0.002
const PIPE_CEIL_Y := 2.58

var scene: Node3D
var kit: Kit

var stone_hub_mat: Material
var stone_exit_mat: Material
var stone_landmark_mat: Material
var stone_curb_mat: Material
var wall_plaster_mat: Material
var wall_dado_mat: Material
var cast_iron_mat: Material
var brass_mat: Material
var copper_pipe_mat: Material
var copper_plate_mat: Material
var cyan_wire_mat: Material
var porcelain_mat: Material
var walnut_mat: Material
var obstacle_mat: Material
var warm_gold_glow_mat: Material
var blueprint_glow_mat: Material
var skylight_beam_mat: Material
var power_off_mat: Material
var power_on_mat: Material


func _init() -> void:
	build()
	quit()


func _make_matte_mat(col: Color, rough := 0.78, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	return m


func _make_emissive_mat(albedo: Color, emission: Color, energy: float, rough := 0.42, metallic := 0.12) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	m.roughness = rough
	m.metallic = metallic
	return m


func _make_translucent_mat(albedo: Color, emission: Color, energy := 0.25) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = albedo
	m.roughness = 0.28
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m


func _soften_skylight_beams(node: Node) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.name.contains("SkylightBeam"):
			mi.material_override = skylight_beam_mat
	for ch in node.get_children():
		_soften_skylight_beams(ch)


func _mark_preserve(node: Node) -> void:
	node.set_meta("whitebox_preserve", true)


func _box_bounds(
	parent: Node,
	node_name: String,
	bmin: Vector3,
	bmax: Vector3,
	mat: Material,
	with_collision := true
) -> Node3D:
	var size := bmax - bmin
	assert(size.x > 0.0005 and size.y > 0.0005 and size.z > 0.0005, "Invalid box bounds for %s" % node_name)
	var center := (bmin + bmax) * 0.5
	var bm := BoxMesh.new()
	bm.size = size
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = center
		_mark_preserve(body)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = bm
		if mat != null:
			mi.material_override = mat
		_mark_preserve(mi)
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
	_mark_preserve(mi)
	parent.add_child(mi)
	mi.owner = scene
	return mi


func _cylinder(
	parent: Node,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot_deg := Vector3.ZERO,
	segments := 12,
	with_collision := false
) -> Node3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segments
	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = pos
		body.rotation_degrees = rot_deg
		_mark_preserve(body)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = cm
		if mat != null:
			mi.material_override = mat
		_mark_preserve(mi)
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Col"
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		cs.shape = shape
		body.add_child(cs)
		parent.add_child(body)
		mi.owner = scene
		cs.owner = scene
		body.owner = scene
		return body
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.mesh = cm
	if mat != null:
		mi.material_override = mat
	_mark_preserve(mi)
	parent.add_child(mi)
	mi.owner = scene
	return mi


func _build_cell_floor(parent: Node, prefix: String, cx: float, fy: float, cz: float, fmat: Material) -> void:
	var half := CELL * 0.5 - INSET
	_box_bounds(parent, "%s_Floor" % prefix, Vector3(cx - half, fy - FLOOR_T, cz - half), Vector3(cx + half, fy, cz + half), fmat, true)
	# Subtle inset terrazzo trim (0.002m proud, zero coplanarity)
	var trim_half := half - 0.16
	_box_bounds(parent, "%s_FloorTrim" % prefix, Vector3(cx - trim_half, fy + INSET, cz - trim_half), Vector3(cx + trim_half, fy + INSET + 0.005, cz + trim_half), stone_curb_mat, false)

	# Support foundation piers for elevated fixed rooms so they never float in space
	if fy > 0.05:
		var pier_top := fy - FLOOR_T - INSET
		if pier_top > 0.08:
			var off := CELL * 0.5 - 0.24
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					var px := cx + float(sx) * off
					var pz := cz + float(sz) * off
					_box_bounds(
						parent,
						"%s_Pier_%s%s" % [prefix, "W" if sx < 0 else "E", "N" if sz < 0 else "S"],
						Vector3(px - 0.14, -0.18, pz - 0.14),
						Vector3(px + 0.14, pier_top, pz + 0.14),
						stone_curb_mat,
						true
					)


func _build_edge_wall(parent: Node, wname: String, cx: float, fy: float, cz: float, dir: String, wmat: Material, level: int) -> Node3D:
	var half := CELL * 0.5
	var span := half - WALL_T - INSET
	var wall: Node3D = null
	match dir:
		"N":
			wall = _box_bounds(parent, wname, Vector3(cx - span, fy + INSET, cz - half + INSET), Vector3(cx + span, fy + WALL_H - 0.04, cz - half + INSET + WALL_T), wmat, true)
		"S":
			wall = _box_bounds(parent, wname, Vector3(cx - span, fy + INSET, cz + half - INSET - WALL_T), Vector3(cx + span, fy + WALL_H - 0.04, cz + half - INSET), wmat, true)
		"W":
			wall = _box_bounds(parent, wname, Vector3(cx - half + INSET, fy + INSET, cz - span), Vector3(cx - half + INSET + WALL_T, fy + WALL_H - 0.04, cz + span), wmat, true)
		"E":
			wall = _box_bounds(parent, wname, Vector3(cx + half - INSET - WALL_T, fy + INSET, cz - span), Vector3(cx + half - INSET, fy + WALL_H - 0.04, cz + span), wmat, true)
	if wall != null:
		wall.set_meta("voxel_level", level)
	return wall


func _build_corner_posts(parent: Node, prefix: String, c: Vector2i, cx: float, fy: float, cz: float, cset: Dictionary, wmat: Material) -> void:
	var half := CELL * 0.5
	var span := half - WALL_T - INSET
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var dx := Vector2i(sx, 0)
			var dz := Vector2i(0, sz)
			if cset.has(c + dx) and cset.has(c + dz) and cset.has(c + dx + dz):
				continue
			var x0 := (cx - half + INSET) if sx < 0 else (cx + span + INSET)
			var x1 := (cx - span - INSET) if sx < 0 else (cx + half - INSET)
			var z0 := (cz - half + INSET) if sz < 0 else (cz + span + INSET)
			var z1 := (cz - span - INSET) if sz < 0 else (cz + half - INSET)
			_box_bounds(
				parent,
				"%s_Corner_%d_%d_%s%s" % [prefix, c.x, c.y, "W" if sx < 0 else "E", "N" if sz < 0 else "S"],
				Vector3(x0, fy + INSET, z0),
				Vector3(x1, fy + WALL_H - 0.04, z1),
				wmat,
				true
			)


func _build_blueprint_pickup(
	parent: Node,
	node_name: String,
	world_pos: Vector3,
	action_id: String,
	title_zh: String,
	title_en: String,
	col: Color
) -> void:
	var node := Node3D.new()
	_mark_preserve(node)
	kit.put(parent, node, node_name, world_pos)
	# Cast-iron & brass surveying pedestal
	_box_bounds(node, "PedestalBase", Vector3(-0.40, 0.004, -0.40), Vector3(0.40, 0.14, 0.40), cast_iron_mat, true)
	_box_bounds(node, "PedestalColumn", Vector3(-0.28, 0.144, -0.28), Vector3(0.28, 0.88, 0.28), wall_dado_mat, true)
	_box_bounds(node, "PedestalCap", Vector3(-0.38, 0.884, -0.38), Vector3(0.38, 0.94, 0.38), brass_mat, true)
	# Brass surveying instrument + rolled blueprint scroll on etched copper plate (hidden completely once picked up)
	var plate_grp := Node3D.new()
	plate_grp.name = "BlueprintGlow"
	_mark_preserve(plate_grp)
	node.add_child(plate_grp)
	plate_grp.owner = scene
	var paper_mat := _make_matte_mat(Color(0.88, 0.85, 0.76), 0.78, 0.0)
	_box_bounds(plate_grp, "CopperPlate", Vector3(-0.30, 0.944, -0.24), Vector3(0.30, 0.985, 0.24), copper_plate_mat, false)
	_box_bounds(plate_grp, "GlowingEngraving", Vector3(-0.24, 0.988, -0.18), Vector3(0.24, 1.005, 0.18), _make_emissive_mat(col, col, 1.25), false)
	# Rolled parchment blueprint scroll with brass end caps
	_cylinder(plate_grp, "BlueprintScrollTube", Vector3(-0.04, 1.055, 0.05), 0.045, 0.44, paper_mat, Vector3(0.0, 12.0, 90.0), 14, false)
	_cylinder(plate_grp, "ScrollCapL", Vector3(-0.25, 1.055, 0.095), 0.052, 0.04, brass_mat, Vector3(0.0, 12.0, 90.0), 12, false)
	_cylinder(plate_grp, "ScrollCapR", Vector3(0.17, 1.055, 0.005), 0.052, 0.04, brass_mat, Vector3(0.0, 12.0, 90.0), 12, false)
	# Brass surveying compass / clinometer instrument beside the scroll
	_cylinder(plate_grp, "BrassInstrumentBase", Vector3(0.14, 1.035, -0.11), 0.085, 0.06, brass_mat, Vector3.ZERO, 14, false)
	_cylinder(plate_grp, "BrassInstrumentDial", Vector3(0.14, 1.070, -0.11), 0.068, 0.015, porcelain_mat, Vector3.ZERO, 14, false)
	_cylinder(plate_grp, "BrassSightTube", Vector3(0.14, 1.135, -0.11), 0.024, 0.22, brass_mat, Vector3(0.0, -25.0, 90.0), 12, false)
	kit.interactable(node, action_id, title_zh, title_zh, "拾取蓝图铜版", "拾取蓝图铜版", action_id, Vector3(0.0, 1.05, 0.0), "Interactable", Vector3(1.8, 2.2, 2.8))


func _build_item_pickup(
	parent: Node,
	node_name: String,
	world_pos: Vector3,
	action_id: String,
	title_zh: String,
	title_en: String,
	prompt_zh: String,
	kind: String
) -> void:
	var node := Node3D.new()
	_mark_preserve(node)
	kit.put(parent, node, node_name, world_pos)
	_box_bounds(node, "StandBase", Vector3(-0.26, 0.004, -0.26), Vector3(0.26, 0.78, 0.26), cast_iron_mat, true)
	_box_bounds(node, "StandTop", Vector3(-0.30, 0.784, -0.30), Vector3(0.30, 0.83, 0.30), brass_mat, true)
	var item_grp := Node3D.new()
	item_grp.name = "ItemVisual"
	_mark_preserve(item_grp)
	node.add_child(item_grp)
	item_grp.owner = scene
	if kind == "copper_fuse":
		_cylinder(item_grp, "FuseCore", Vector3(0.0, 0.93, 0.0), 0.065, 0.34, copper_pipe_mat, Vector3(0.0, 0.0, 90.0), 12, false)
		_cylinder(item_grp, "FuseCapL", Vector3(-0.18, 0.93, 0.0), 0.08, 0.06, brass_mat, Vector3(0.0, 0.0, 90.0), 12, false)
		_cylinder(item_grp, "FuseCapR", Vector3(0.18, 0.93, 0.0), 0.08, 0.06, brass_mat, Vector3(0.0, 0.0, 90.0), 12, false)
		_box_bounds(item_grp, "FuseGlowBand", Vector3(-0.08, 0.86, -0.08), Vector3(0.08, 1.00, 0.08), cyan_wire_mat, false)
	else:
		# Brass handwheel
		_cylinder(item_grp, "WheelHub", Vector3(0.0, 0.96, 0.0), 0.07, 0.08, brass_mat, Vector3.ZERO, 12, false)
		_box_bounds(item_grp, "WheelSpokeX", Vector3(-0.22, 0.94, -0.025), Vector3(0.22, 0.98, 0.025), brass_mat, false)
		_box_bounds(item_grp, "WheelSpokeZ", Vector3(-0.025, 0.94, -0.22), Vector3(0.025, 0.98, 0.22), brass_mat, false)
		_box_bounds(item_grp, "WheelRimN", Vector3(-0.24, 0.935, -0.24), Vector3(0.24, 0.995, -0.19), copper_plate_mat, false)
		_box_bounds(item_grp, "WheelRimS", Vector3(-0.24, 0.935, 0.19), Vector3(0.24, 0.995, 0.24), copper_plate_mat, false)
		_box_bounds(item_grp, "WheelRimW", Vector3(-0.24, 0.935, -0.186), Vector3(-0.19, 0.995, 0.186), copper_plate_mat, false)
		_box_bounds(item_grp, "WheelRimE", Vector3(0.19, 0.935, -0.186), Vector3(0.24, 0.995, 0.186), copper_plate_mat, false)
	kit.interactable(node, action_id, title_zh, title_zh, prompt_zh, "拾取物品", action_id, Vector3(0.0, 0.96, 0.0), "Interactable", Vector3(1.6, 2.0, 2.2))


func _build_hb_architecture(parent: Node, board: BoardScript) -> void:
	var hb_center := board.grid_to_world(Vector2i(4, 4))
	var arch_grp := kit.group("HB_Architecture", parent)
	_mark_preserve(arch_grp)

	# 1. 1900 Cast-iron overhead arch frames around the 3×3 HB hall (strictly inset from perimeter walls)
	var span := CELL * 1.5 - WALL_T - 0.14
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var px := hb_center.x + float(sx) * (span - 0.12)
			var pz := hb_center.z + float(sz) * (span - 0.12)
			_box_bounds(arch_grp, "HB_Pilaster_%s%s" % ["W" if sx < 0 else "E", "N" if sz < 0 else "S"],
				Vector3(px - 0.11, 0.008, pz - 0.11), Vector3(px + 0.11, 2.86, pz + 0.11), cast_iron_mat, true)
			_box_bounds(arch_grp, "HB_Cap_%s%s" % ["W" if sx < 0 else "E", "N" if sz < 0 else "S"],
				Vector3(px - 0.16, 2.864, pz - 0.16), Vector3(px + 0.16, 2.96, pz + 0.16), brass_mat, false)

	# Overhead cast-iron arch beams (N/S/W/E) + vaulted upper oculus crown ribs (raised to y=5.88m, >= 2.48m above Oculus Ring & zero stair clipping!)
	_box_bounds(arch_grp, "HB_ArchBeam_N", Vector3(hb_center.x - span + 0.24, 2.74, hb_center.z - span + 0.04), Vector3(hb_center.x + span - 0.24, 2.94, hb_center.z - span + 0.22), cast_iron_mat, false)
	_box_bounds(arch_grp, "HB_ArchBeam_S", Vector3(hb_center.x - span + 0.24, 2.74, hb_center.z + span - 0.22), Vector3(hb_center.x + span - 0.24, 2.94, hb_center.z + span - 0.04), cast_iron_mat, false)
	_box_bounds(arch_grp, "HB_ArchBeam_W", Vector3(hb_center.x - span + 0.04, 2.74, hb_center.z - span + 0.24), Vector3(hb_center.x - span + 0.22, 2.94, hb_center.z + span - 0.24), cast_iron_mat, false)
	_box_bounds(arch_grp, "HB_ArchBeam_E", Vector3(hb_center.x + span - 0.22, 2.74, hb_center.z - span + 0.24), Vector3(hb_center.x + span - 0.04, 2.94, hb_center.z + span - 0.24), cast_iron_mat, false)
	_box_bounds(arch_grp, "HB_CrownRib_X", Vector3(hb_center.x - span + 0.24, 5.88, hb_center.z - 0.09), Vector3(hb_center.x + span - 0.24, 6.02, hb_center.z + 0.09), cast_iron_mat, false)
	_box_bounds(arch_grp, "HB_CrownRib_Z", Vector3(hb_center.x - 0.09, 5.88, hb_center.z - span + 0.24), Vector3(hb_center.x + 0.09, 6.02, hb_center.z + span - 0.24), cast_iron_mat, false)
	# Overhead surveyor oculus frame (raised to y=5.94m above upper Oculus Ring) & perimeter floor brass datum curbs
	_box_bounds(arch_grp, "HB_Oculus_N", Vector3(hb_center.x - 1.10, 5.94, hb_center.z - 1.18), Vector3(hb_center.x + 1.10, 6.06, hb_center.z - 1.06), brass_mat, false)
	_box_bounds(arch_grp, "HB_Oculus_S", Vector3(hb_center.x - 1.10, 5.94, hb_center.z + 1.06), Vector3(hb_center.x + 1.10, 6.06, hb_center.z + 1.18), brass_mat, false)
	_box_bounds(arch_grp, "HB_Oculus_W", Vector3(hb_center.x - 1.18, 5.94, hb_center.z - 1.04), Vector3(hb_center.x - 1.06, 6.06, hb_center.z + 1.04), brass_mat, false)
	_box_bounds(arch_grp, "HB_Oculus_E", Vector3(hb_center.x + 1.06, 5.94, hb_center.z - 1.04), Vector3(hb_center.x + 1.18, 6.06, hb_center.z + 1.04), brass_mat, false)
	_box_bounds(arch_grp, "HB_FloorCurb_NW", Vector3(hb_center.x - 2.95, 0.006, hb_center.z - 2.95), Vector3(hb_center.x - 1.65, 0.075, hb_center.z - 2.75), cast_iron_mat, false)
	_box_bounds(arch_grp, "HB_FloorCurb_NE", Vector3(hb_center.x + 1.65, 0.006, hb_center.z - 2.95), Vector3(hb_center.x + 2.95, 0.075, hb_center.z - 2.75), cast_iron_mat, false)
	_box_bounds(arch_grp, "HB_SurveyorBench_NE", Vector3(hb_center.x + 2.15, 0.006, hb_center.z - 2.55), Vector3(hb_center.x + 2.85, 0.86, hb_center.z - 1.95), walnut_mat, true)
	_box_bounds(arch_grp, "HB_SurveyorBenchRim_NE", Vector3(hb_center.x + 2.18, 0.864, hb_center.z - 2.52), Vector3(hb_center.x + 2.82, 0.91, hb_center.z - 1.98), brass_mat, false)

	# 2. Continuous overhead ceiling water main (Y = 2.58m, 100% clear of HB_AscRampCol x in [0.95, 2.15], z in [-2.05, 2.25]):
	#    Center tee (0, 2.58, 0) -> South main to South doorway (4,5)S flange;
	#    East branch tees off at z=+2.68 (south of stair!) -> runs East to x=+3.18 (under Oculus_DeckE) ->
	#    turns 90° North along x=+3.18 -> turns 90° East into East doorway (5,4)E flange!
	var east_wp := board.grid_to_world(Vector2i(5, 4))
	var south_wp := board.grid_to_world(Vector2i(4, 5))
	var py := PIPE_CEIL_Y
	var s_flange_z := south_wp.z + CELL * 0.5 - WALL_T - 0.03
	var e_flange_x := east_wp.x + CELL * 0.5 - WALL_T - 0.03
	var branch_z := hb_center.z + 2.68
	var wall_run_x := hb_center.x + 3.18
	var s_len := absf(s_flange_z - hb_center.z)

	var hb_pipe_s := _cylinder(arch_grp, "HB_WaterMain_S", Vector3(hb_center.x, py, (hb_center.z + s_flange_z) * 0.5), 0.058, s_len, copper_pipe_mat, Vector3(90.0, 0.0, 0.0), 12, false)
	hb_pipe_s.set_meta("fixed_water_pipe", "HB")
	_cylinder(arch_grp, "HB_WaterFlange_S", Vector3(hb_center.x, py, s_flange_z), 0.115, 0.06, brass_mat, Vector3(90.0, 0.0, 0.0), 12, false)

	# East perimeter-routed branch (zero stair crossing, 2.58m full clearance everywhere)
	_cylinder(arch_grp, "HB_WaterBranchTee_S", Vector3(hb_center.x, py, branch_z), 0.095, 0.14, brass_mat, Vector3.ZERO, 12, false)
	var hb_pipe_e1 := _cylinder(arch_grp, "HB_WaterMain_E_SouthLeg", Vector3((hb_center.x + wall_run_x) * 0.5, py, branch_z), 0.058, absf(wall_run_x - hb_center.x), copper_pipe_mat, Vector3(0.0, 0.0, 90.0), 12, false)
	hb_pipe_e1.set_meta("fixed_water_pipe", "HB")
	_cylinder(arch_grp, "HB_WaterElbow_SE", Vector3(wall_run_x, py, branch_z), 0.095, 0.14, brass_mat, Vector3.ZERO, 12, false)
	var hb_pipe_e2 := _cylinder(arch_grp, "HB_WaterMain_E_WallLeg", Vector3(wall_run_x, py, (branch_z + hb_center.z) * 0.5), 0.058, absf(branch_z - hb_center.z), copper_pipe_mat, Vector3(90.0, 0.0, 0.0), 12, false)
	hb_pipe_e2.set_meta("fixed_water_pipe", "HB")
	_cylinder(arch_grp, "HB_WaterElbow_E", Vector3(wall_run_x, py, hb_center.z), 0.095, 0.14, brass_mat, Vector3.ZERO, 12, false)
	var hb_pipe_e3 := _cylinder(arch_grp, "HB_WaterMain_E_Stub", Vector3((wall_run_x + e_flange_x) * 0.5, py, hb_center.z), 0.058, absf(e_flange_x - wall_run_x), copper_pipe_mat, Vector3(0.0, 0.0, 90.0), 12, false)
	hb_pipe_e3.set_meta("fixed_water_pipe", "HB")
	_cylinder(arch_grp, "HB_WaterFlange_E", Vector3(e_flange_x, py, hb_center.z), 0.115, 0.06, brass_mat, Vector3(0.0, 0.0, 90.0), 12, false)

	# Central overhead tee joint + brass collar at (hb_center.x, 2.58, hb_center.z)
	_cylinder(arch_grp, "HB_WaterTeeHub_V", Vector3(hb_center.x, py, hb_center.z), 0.095, 0.14, brass_mat, Vector3.ZERO, 12, false)
	_cylinder(arch_grp, "HB_WaterTeeHub_H", Vector3(hb_center.x, py, hb_center.z), 0.088, 0.22, copper_pipe_mat, Vector3(0.0, 0.0, 90.0), 12, false)

	# Ceiling hanger straps supporting HB overhead mains (anchored cleanly to Oculus Deck underside at y=3.24)
	for hz in [hb_center.z + 2.45, hb_center.z + 3.05]:
		_cylinder(arch_grp, "HB_PipeHangerS_Ring_%d" % int(round(hz * 10.0)), Vector3(hb_center.x, py, hz), 0.078, 0.05, cast_iron_mat, Vector3(90.0, 0.0, 0.0), 10, false)
		_cylinder(arch_grp, "HB_PipeHangerS_Rod_%d" % int(round(hz * 10.0)), Vector3(hb_center.x, (py + 3.24) * 0.5, hz), 0.018, 3.24 - py, cast_iron_mat, Vector3.ZERO, 8, false)
	for hx in [hb_center.x + 1.45, hb_center.x + 2.65]:
		_cylinder(arch_grp, "HB_PipeHangerE_Ring_%d" % int(round(hx * 10.0)), Vector3(hx, py, branch_z), 0.078, 0.05, cast_iron_mat, Vector3(0.0, 0.0, 90.0), 10, false)
		_cylinder(arch_grp, "HB_PipeHangerE_Rod_%d" % int(round(hx * 10.0)), Vector3(hx, (py + 3.24) * 0.5, branch_z), 0.018, 3.24 - py, cast_iron_mat, Vector3.ZERO, 8, false)

	# Central pressure gauge (diameter 0.48m >= 0.45m) & large bright-red/brass spoked handwheel valve beside PuzzleConsole
	var gx := hb_center.x - 1.12
	var gz := hb_center.z
	var valve_red_mat := _make_matte_mat(Color(0.84, 0.14, 0.12), 0.32, 0.35)
	var hb_branch := _cylinder(arch_grp, "HB_GaugeBranch_H", Vector3((hb_center.x + gx) * 0.5, py, gz), 0.048, absf(hb_center.x - gx), copper_pipe_mat, Vector3(0.0, 0.0, 90.0), 10, false)
	hb_branch.set_meta("fixed_water_pipe", "HB")
	_cylinder(arch_grp, "HB_GaugeElbow", Vector3(gx, py, gz), 0.082, 0.12, brass_mat, Vector3.ZERO, 10, false)
	var hb_riser := _cylinder(arch_grp, "HB_GaugeDropRiser", Vector3(gx, py * 0.5, gz), 0.052, py, copper_pipe_mat, Vector3.ZERO, 12, true)
	hb_riser.set_meta("fixed_water_pipe", "HB")
	_cylinder(arch_grp, "HB_GaugeFloorFlange", Vector3(gx, 0.032, gz), 0.18, 0.06, cast_iron_mat, Vector3.ZERO, 12, true)
	# High-contrast 0.48m diameter pressure gauge (radius = 0.24m)
	_cylinder(arch_grp, "HB_CentralGaugeCasing", Vector3(gx, 1.56, gz + 0.11), 0.24, 0.09, brass_mat, Vector3(90.0, 0.0, 0.0), 18, false)
	_cylinder(arch_grp, "HB_CentralGaugeDial", Vector3(gx, 1.56, gz + 0.16), 0.205, 0.014, porcelain_mat, Vector3(90.0, 0.0, 0.0), 18, false)
	_box_bounds(arch_grp, "HB_CentralGaugeNeedle", Vector3(gx - 0.016, 1.56, gz + 0.168), Vector3(gx + 0.016, 1.73, gz + 0.182), valve_red_mat, false)
	_cylinder(arch_grp, "HB_CentralGaugePivot", Vector3(gx, 1.56, gz + 0.175), 0.028, 0.02, cast_iron_mat, Vector3(90.0, 0.0, 0.0), 10, false)
	for ti in range(5):
		var ta := deg_to_rad(-120.0 + float(ti) * 60.0)
		var tx := gx + sin(ta) * 0.165
		var ty := 1.56 + cos(ta) * 0.165
		_box_bounds(arch_grp, "HB_GaugeTick_%d" % ti, Vector3(tx - 0.014, ty - 0.014, gz + 0.167), Vector3(tx + 0.014, ty + 0.014, gz + 0.175), cast_iron_mat, false)
	# Prominent large red/brass spoked handwheel valve (diameter 0.56m) mounted on the central riser facing console
	_box_bounds(arch_grp, "HB_ValveBody", Vector3(gx - 0.14, 0.82, gz - 0.12), Vector3(gx + 0.14, 1.08, gz + 0.12), cast_iron_mat, true)
	_cylinder(arch_grp, "HB_ValveStem", Vector3(gx, 0.95, gz + 0.19), 0.028, 0.18, brass_mat, Vector3(90.0, 0.0, 0.0), 10, false)
	_cylinder(arch_grp, "HB_ValveHub", Vector3(gx, 0.95, gz + 0.28), 0.055, 0.05, brass_mat, Vector3(90.0, 0.0, 0.0), 12, false)
	for vi in range(8):
		var va := float(vi) * TAU / 8.0
		var vseg := _box_bounds(arch_grp, "HB_ValveRim_%d" % vi, Vector3(-0.11, -0.026, -0.024), Vector3(0.11, 0.026, 0.024), valve_red_mat, false)
		vseg.position = Vector3(gx + cos(va) * 0.26, 0.95 + sin(va) * 0.26, gz + 0.28)
		vseg.rotation.z = va + PI * 0.5
	for si in range(4):
		var vsp := _box_bounds(arch_grp, "HB_ValveSpoke_%d" % si, Vector3(-0.25, -0.016, -0.014), Vector3(0.25, 0.016, 0.014), brass_mat, false)
		vsp.position = Vector3(gx, 0.95, gz + 0.28)
		vsp.rotation.z = float(si) * PI * 0.25

	# 3. Exposed cyan-blue overhead power busbars with 90° corners & wall flanges (100% source-to-wall, zero floating cut ends!)
	var pbus_y := 2.48
	var pbus_z := hb_center.z + 2.46
	var pbus_x := hb_center.x + 0.56
	var pbus_ex := hb_center.x + 3.28
	# Central power junction box anchored to Oculus_DeckS underside (y=3.24)
	_box_bounds(arch_grp, "HB_PowerHubBox", Vector3(pbus_x - 0.14, pbus_y - 0.12, pbus_z - 0.14), Vector3(pbus_x + 0.14, pbus_y + 0.12, pbus_z + 0.14), cast_iron_mat, false)
	_cylinder(arch_grp, "HB_PowerHubHanger", Vector3(pbus_x, (pbus_y + 0.12 + 3.24) * 0.5, pbus_z), 0.022, 3.24 - (pbus_y + 0.12), cast_iron_mat, Vector3.ZERO, 8, false)
	# South busbar from PowerHubBox -> South wall porcelain flange
	_box_bounds(arch_grp, "HB_PowerBus_S", Vector3(pbus_x - 0.03, pbus_y - 0.03, pbus_z), Vector3(pbus_x + 0.03, pbus_y + 0.03, s_flange_z), cyan_wire_mat, false)
	_box_bounds(arch_grp, "HB_PowerFlange_S", Vector3(pbus_x - 0.10, pbus_y - 0.10, s_flange_z - 0.04), Vector3(pbus_x + 0.10, pbus_y + 0.10, s_flange_z + 0.04), porcelain_mat, false)
	# East busbar from PowerHubBox -> along z=2.46 (clear of stair!) -> 90° corner -> North along x=3.28 -> East wall flange
	_box_bounds(arch_grp, "HB_PowerBus_E1", Vector3(pbus_x, pbus_y - 0.03, pbus_z - 0.03), Vector3(pbus_ex, pbus_y + 0.03, pbus_z + 0.03), cyan_wire_mat, false)
	_box_bounds(arch_grp, "HB_PowerCorner_SE", Vector3(pbus_ex - 0.08, pbus_y - 0.08, pbus_z - 0.08), Vector3(pbus_ex + 0.08, pbus_y + 0.08, pbus_z + 0.08), porcelain_mat, false)
	_box_bounds(arch_grp, "HB_PowerBus_E2", Vector3(pbus_ex - 0.03, pbus_y - 0.03, hb_center.z + 0.56), Vector3(pbus_ex + 0.03, pbus_y + 0.03, pbus_z), cyan_wire_mat, false)
	_box_bounds(arch_grp, "HB_PowerCorner_E", Vector3(pbus_ex - 0.08, pbus_y - 0.08, hb_center.z + 0.48), Vector3(pbus_ex + 0.08, pbus_y + 0.08, hb_center.z + 0.64), porcelain_mat, false)
	_box_bounds(arch_grp, "HB_PowerBus_E3", Vector3(pbus_ex, pbus_y - 0.03, hb_center.z + 0.53), Vector3(e_flange_x, pbus_y + 0.03, hb_center.z + 0.59), cyan_wire_mat, false)
	_box_bounds(arch_grp, "HB_PowerFlange_E", Vector3(e_flange_x - 0.04, pbus_y - 0.10, hb_center.z + 0.46), Vector3(e_flange_x + 0.04, pbus_y + 0.10, hb_center.z + 0.66), porcelain_mat, false)
	for i in range(3):
		var ix := lerpf(pbus_x + 0.45, pbus_ex - 0.35, float(i) / 2.0)
		_cylinder(arch_grp, "HB_Insulator_E_%d" % i, Vector3(ix, pbus_y + 0.08, pbus_z), 0.05, 0.09, porcelain_mat, Vector3.ZERO, 10, false)
		var iz := lerpf(pbus_z + 0.25, s_flange_z - 0.25, float(i) / 2.0)
		_cylinder(arch_grp, "HB_Insulator_S_%d" % i, Vector3(pbus_x, pbus_y + 0.08, iz), 0.05, 0.09, porcelain_mat, Vector3.ZERO, 10, false)

	# 4. HubRecoveryTray (in HB NW corner, safely away from console and player spawn)
	var tray_pos := hb_center + Vector3(-2.25, 0.0, -2.05)
	var tray := Node3D.new()
	_mark_preserve(tray)
	kit.put(parent, tray, "HubRecoveryTray", tray_pos)
	_box_bounds(tray, "TrayStand", Vector3(-0.42, 0.004, -0.32), Vector3(0.42, 0.78, 0.32), cast_iron_mat, true)
	_box_bounds(tray, "TrayBed", Vector3(-0.46, 0.784, -0.36), Vector3(0.46, 0.84, 0.36), walnut_mat, true)
	_box_bounds(tray, "TrayRimN", Vector3(-0.48, 0.844, -0.38), Vector3(0.48, 0.91, -0.34), brass_mat, false)
	_box_bounds(tray, "TrayRimS", Vector3(-0.48, 0.844, 0.34), Vector3(0.48, 0.91, 0.38), brass_mat, false)
	_box_bounds(tray, "TrayRimW", Vector3(-0.48, 0.844, -0.336), Vector3(-0.44, 0.91, 0.336), brass_mat, false)
	_box_bounds(tray, "TrayRimE", Vector3(0.44, 0.844, -0.336), Vector3(0.48, 0.91, 0.336), brass_mat, false)
	# Hidden recovered-item visual marker (shown dynamically when a withdrawn room drops uncollected items)
	var rec_vis := Node3D.new()
	rec_vis.name = "RecoveredVisual"
	rec_vis.visible = false
	_mark_preserve(rec_vis)
	tray.add_child(rec_vis)
	rec_vis.owner = scene
	_box_bounds(rec_vis, "RecoveredParcel", Vector3(-0.22, 0.848, -0.16), Vector3(0.22, 1.04, 0.16), warm_gold_glow_mat, false)
	var tray_it := kit.interactable(tray, "recover_tray_items", "失物回收托盘", "失物回收托盘", "取回回收道具", "取回回收道具", "recover_tray_items", Vector3(0.0, 0.92, 0.0), "Interactable", Vector3(1.8, 2.0, 2.2))
	if is_instance_valid(tray_it):
		tray_it.set("enabled", false)


func _build_east_archive_details(parent: Node, board: BoardScript, level: int) -> void:
	var fy := float(level) * HALF_STEP
	var c0 := board.grid_to_world(Vector2i(8, 4))
	var c1 := board.grid_to_world(Vector2i(8, 5))
	var grp := kit.group("EastArchive_Details", parent)
	_mark_preserve(grp)

	# West entry step curb / threshold trim along (8,4) and (8,5)
	for wp in [c0, c1]:
		_box_bounds(grp, "EastThreshold_%d" % int(round(wp.z * 10.0)),
			Vector3(wp.x - CELL * 0.5 + 0.04, fy + 0.008, wp.z - 0.72),
			Vector3(wp.x - CELL * 0.5 + 0.24, fy + 0.06, wp.z + 0.72), brass_mat, false)

	# Cast-iron grille window on East wall of (8,4)
	var gx := c0.x + CELL * 0.5 - WALL_T - 0.06
	_box_bounds(grp, "EastGrilleFrameTop", Vector3(gx - 0.05, fy + 2.30, c0.z - 0.78), Vector3(gx, fy + 2.40, c0.z + 0.78), cast_iron_mat, false)
	_box_bounds(grp, "EastGrilleFrameBot", Vector3(gx - 0.05, fy + 0.92, c0.z - 0.78), Vector3(gx, fy + 1.02, c0.z + 0.78), cast_iron_mat, false)
	for i in range(5):
		var gz := lerpf(c0.z - 0.66, c0.z + 0.66, float(i) / 4.0)
		_box_bounds(grp, "EastGrilleBar_%d" % i, Vector3(gx - 0.04, fy + 1.024, gz - 0.025), Vector3(gx - 0.008, fy + 2.296, gz + 0.025), cast_iron_mat, false)

	# Blueprint copper plate at (8,5) + Pickupable Copper Fuse at (8,4)
	# Overhead archive gantry beam & stepped catalog cabinet along north wall of (8,4)
	_box_bounds(grp, "EastGantryBeam", Vector3(c0.x - 0.88, fy + 2.66, c0.z - 0.92), Vector3(c0.x + 0.88, fy + 2.82, c0.z - 0.76), cast_iron_mat, false)
	_box_bounds(grp, "EastCatalogShelfN", Vector3(c0.x - 0.56, fy + 0.006, c0.z - 1.02), Vector3(c0.x + 0.68, fy + 1.92, c0.z - 0.72), walnut_mat, true)
	_box_bounds(grp, "EastCatalogTrimN", Vector3(c0.x - 0.52, fy + 1.924, c0.z - 0.98), Vector3(c0.x + 0.64, fy + 1.98, c0.z - 0.76), brass_mat, false)
	_build_blueprint_pickup(parent, "BlueprintPickup_East", Vector3(c1.x + 0.15, fy, c1.z), "discover_east", "东档案室蓝图铜版（弧光变电廊）", "东档案室蓝图铜版（弧光变电廊）", Color("f59e0b"))
	_build_item_pickup(parent, "ItemPickup_CopperFuse", Vector3(c0.x + 0.22, fy, c0.z), "pickup_copper_fuse", "铜质保险丝", "铜质保险丝", "拾取铜质保险丝", "copper_fuse")


func _build_south_vault_details(parent: Node, board: BoardScript, level: int) -> void:
	var fy := float(level) * HALF_STEP
	var c0 := board.grid_to_world(Vector2i(4, 8))
	var c1 := board.grid_to_world(Vector2i(5, 8))
	var grp := kit.group("SouthVault_Details", parent)
	_mark_preserve(grp)

	# Continuous overhead ceiling water main (Y = fy + 2.58m, doorway centered offset = 0.0):
	# Rises vertically from top of SouthHydraulicCabinet (fy + 1.48m) -> 90-deg elbow at fy + 2.58m ->
	# runs straight North along ceiling to North doorway flange at (4,8)N!
	var nz := c0.z - CELL * 0.5 + WALL_T + 0.03
	var cab_z := c0.z + CELL * 0.5 - WALL_T - 0.34
	var py := fy + PIPE_CEIL_Y
	var riser_h := py - (fy + 1.46)
	var sv_riser := _cylinder(grp, "SouthWaterCabinetRiser", Vector3(c0.x, fy + 1.46 + riser_h * 0.5, cab_z), 0.062, riser_h, copper_pipe_mat, Vector3.ZERO, 12, false)
	sv_riser.set_meta("fixed_water_pipe", "SouthVault")
	_cylinder(grp, "SouthWaterCabinetCollar", Vector3(c0.x, fy + 1.50, cab_z), 0.105, 0.07, brass_mat, Vector3.ZERO, 12, false)
	_cylinder(grp, "SouthWaterCeilElbow", Vector3(c0.x, py, cab_z), 0.095, 0.14, brass_mat, Vector3.ZERO, 12, false)
	var sv_run_len := absf(cab_z - nz)
	var sv_main := _cylinder(grp, "SouthWaterCeilMain", Vector3(c0.x, py, (cab_z + nz) * 0.5), 0.060, sv_run_len, copper_pipe_mat, Vector3(90.0, 0.0, 0.0), 12, false)
	sv_main.set_meta("fixed_water_pipe", "SouthVault")
	_cylinder(grp, "SouthWaterFlangeRing", Vector3(c0.x, py, nz), 0.118, 0.065, brass_mat, Vector3(90.0, 0.0, 0.0), 12, false)
	# Ceiling hanger strap supporting SouthVault overhead main
	var sv_hang_z := (cab_z + nz) * 0.5
	_cylinder(grp, "SouthWaterHangerRing", Vector3(c0.x, py, sv_hang_z), 0.078, 0.05, cast_iron_mat, Vector3(90.0, 0.0, 0.0), 10, false)
	_cylinder(grp, "SouthWaterHangerRod", Vector3(c0.x, (py + fy + WALL_H) * 0.5, sv_hang_z), 0.018, (fy + WALL_H) - py, cast_iron_mat, Vector3.ZERO, 8, false)
	# Cyan power flange on (5,8)N -> 90° porcelain elbow -> vertical drop into wall-mounted iron junction box (zero floating cut ends!)
	_box_bounds(grp, "SouthPowerWallFlange", Vector3(c1.x + 0.64, fy + 2.34, nz - 0.04), Vector3(c1.x + 0.82, fy + 2.52, nz + 0.04), porcelain_mat, false)
	_box_bounds(grp, "SouthPowerFlangeBar", Vector3(c1.x + 0.68, fy + 2.38, nz), Vector3(c1.x + 0.78, fy + 2.48, nz + 0.42), cyan_wire_mat, false)
	_box_bounds(grp, "SouthPowerElbow", Vector3(c1.x + 0.66, fy + 2.36, nz + 0.36), Vector3(c1.x + 0.80, fy + 2.50, nz + 0.50), porcelain_mat, false)
	_box_bounds(grp, "SouthPowerDropConduit", Vector3(c1.x + 0.69, fy + 1.24, nz + 0.39), Vector3(c1.x + 0.77, fy + 2.38, nz + 0.47), cyan_wire_mat, false)
	_box_bounds(grp, "SouthPowerJunctionBox", Vector3(c1.x + 0.56, fy + 0.92, nz + 0.32), Vector3(c1.x + 0.90, fy + 1.30, nz + 0.56), cast_iron_mat, true)
	_cylinder(grp, "SouthPowerInsulator", Vector3(c1.x + 0.73, fy + 2.53, nz + 0.14), 0.055, 0.10, porcelain_mat, Vector3.ZERO, 10, false)

	# Hydraulic valve cabinet along South wall of (4,8) with 0.48m high-contrast pressure dial
	_box_bounds(grp, "SouthHydraulicCabinet", Vector3(c0.x - 0.66, fy + 0.004, cab_z - 0.24), Vector3(c0.x + 0.66, fy + 1.48, cab_z + 0.24), cast_iron_mat, true)
	_box_bounds(grp, "SouthCabinetBrassPanel", Vector3(c0.x - 0.48, fy + 0.86, cab_z - 0.265), Vector3(c0.x + 0.48, fy + 1.32, cab_z - 0.244), brass_mat, false)
	_cylinder(grp, "SouthPressureCasing", Vector3(c0.x, fy + 1.12, cab_z - 0.28), 0.24, 0.07, brass_mat, Vector3(90.0, 0.0, 0.0), 16, false)
	_cylinder(grp, "SouthPressureDial", Vector3(c0.x, fy + 1.12, cab_z - 0.32), 0.205, 0.014, porcelain_mat, Vector3(90.0, 0.0, 0.0), 16, false)
	_box_bounds(grp, "SouthPressureNeedle", Vector3(c0.x - 0.015, fy + 1.12, cab_z - 0.34), Vector3(c0.x + 0.015, fy + 1.28, cab_z - 0.326), power_off_mat, false)
	# Twin hydraulic accumulator cylinders & overhead pipe-trench beam in South Vault
	_cylinder(grp, "SouthAccumTank_W", Vector3(c0.x - 0.92, fy + 0.78, cab_z), 0.16, 1.54, copper_pipe_mat, Vector3.ZERO, 12, true)
	_cylinder(grp, "SouthAccumTank_E", Vector3(c0.x + 0.92, fy + 0.78, cab_z), 0.16, 1.54, copper_pipe_mat, Vector3.ZERO, 12, true)
	_box_bounds(grp, "SouthVaultGantry", Vector3(c0.x - 0.96, fy + 2.62, c0.z + 0.42), Vector3(c1.x + 0.96, fy + 2.78, c0.z + 0.58), cast_iron_mat, false)

	# Outer black tar seepage puddles along SouthVault baseboard (never in Center Hub HB)
	_add_outer_tar_puddle(grp, "SouthVault_TarSeep_W", Vector3(c0.x - 0.72, fy, c0.z + 0.56), 0.78, 0.25)
	_add_outer_tar_puddle(grp, "SouthVault_TarSeep_E", Vector3(c1.x + 0.68, fy, c1.z - 0.52), 0.72, 1.4)

	# Blueprint copper plate at (5,8) + Pickupable Brass Handwheel at (4,8)
	_build_blueprint_pickup(parent, "BlueprintPickup_South", Vector3(c1.x, fy, c1.z + 0.10), "discover_south", "南库房蓝图铜版（高台蓄水廊 + 采光中庭）", "南库房蓝图铜版（高台蓄水廊 + 采光中庭）", Color("a78bfa"))
	_build_item_pickup(parent, "ItemPickup_BrassHandwheel", Vector3(c0.x - 0.18, fy, c0.z - 0.12), "pickup_brass_handwheel", "黄铜手轮", "黄铜手轮", "拾取黄铜手轮", "brass_handwheel")


func _add_outer_tar_puddle(parent: Node, name_prefix: String, center_on_floor: Vector3, scale_xy: float = 1.0, yaw: float = 0.0) -> void:
	# High-viscosity wet-glossy deep charcoal-black tar seepage hugging floor-wall baseboard (Y = floor_y + 0.015, zero Z-fighting)
	var holder := Node3D.new()
	holder.name = name_prefix
	holder.position = Vector3(center_on_floor.x, center_on_floor.y + 0.015, center_on_floor.z)
	holder.rotation.y = yaw
	holder.set_meta("whitebox_preserve", true)
	parent.add_child(holder)

	var tar_mat: Material = RoomBuilderScript._get_tar_seep_mat()
	var rim_mat: Material = RoomBuilderScript._get_tar_wet_rim_mat()
	var lobes: Array = [
		[Vector2(0.0, 0.0), 0.66 * scale_xy, 0.44 * scale_xy, 0.0],
		[Vector2(0.38 * scale_xy, 0.16 * scale_xy), 0.44 * scale_xy, 0.32 * scale_xy, 0.4],
		[Vector2(-0.36 * scale_xy, -0.14 * scale_xy), 0.46 * scale_xy, 0.30 * scale_xy, -0.5],
		[Vector2(0.14 * scale_xy, -0.30 * scale_xy), 0.34 * scale_xy, 0.24 * scale_xy, 0.8],
		[Vector2(-0.18 * scale_xy, 0.28 * scale_xy), 0.30 * scale_xy, 0.22 * scale_xy, -0.3],
	]
	for li in range(lobes.size()):
		var l: Array = lobes[li]
		var off: Vector2 = l[0]
		var rx: float = float(l[1])
		var rz: float = float(l[2])
		var lyaw: float = float(l[3])

		var rim := MeshInstance3D.new()
		rim.name = "Rim_%d" % li
		var rm := CylinderMesh.new()
		rm.top_radius = 1.0
		rm.bottom_radius = 1.04
		rm.height = 0.003
		rm.radial_segments = 16
		rim.mesh = rm
		rim.material_override = rim_mat
		rim.position = Vector3(off.x, -0.002, off.y)
		rim.rotation.y = lyaw
		rim.scale = Vector3(rx * 1.18, 1.0, rz * 1.18)
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rim.set_meta("whitebox_preserve", true)
		holder.add_child(rim)

		var body := MeshInstance3D.new()
		body.name = "Tar_%d" % li
		var bm := CylinderMesh.new()
		bm.top_radius = 0.96
		bm.bottom_radius = 1.0
		bm.height = 0.005
		bm.radial_segments = 16
		body.mesh = bm
		body.material_override = tar_mat
		body.position = Vector3(off.x, 0.0005 + float(li) * 0.0003, off.y)
		body.rotation.y = lyaw
		body.scale = Vector3(rx, 1.0, rz)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.set_meta("whitebox_preserve", true)
		holder.add_child(body)

	# Restrained slow-drifting dark motes 0.15..0.90m above the puddle (zero thick black sticks)
	var motes := CPUParticles3D.new()
	motes.name = "TarMotes"
	motes.position = Vector3(0.0, 0.16, 0.0)
	motes.amount = 10
	motes.lifetime = 4.5
	motes.preprocess = 2.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(0.54 * scale_xy, 0.08, 0.38 * scale_xy)
	motes.direction = Vector3(0.0, 1.0, 0.0)
	motes.spread = 22.0
	motes.gravity = Vector3(0.0, 0.014, 0.0)
	motes.initial_velocity_min = 0.08
	motes.initial_velocity_max = 0.17
	motes.scale_amount_min = 0.85
	motes.scale_amount_max = 1.40
	var mmesh := SphereMesh.new()
	mmesh.radius = 0.022
	mmesh.height = 0.044
	mmesh.radial_segments = 6
	mmesh.rings = 4
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.025, 0.028, 0.042, 0.92)
	mmat.roughness = 0.14
	mmat.metallic = 0.25
	mmat.emission_enabled = true
	mmat.emission = Color(0.06, 0.07, 0.10)
	mmat.emission_energy_multiplier = 0.36
	mmesh.material = mmat
	motes.mesh = mmesh
	motes.set_meta("whitebox_preserve", true)
	holder.add_child(motes)
	kit.own(holder)


func _build_west_workshop_details(parent: Node, board: BoardScript, level: int) -> void:
	var fy := float(level) * HALF_STEP
	var c0 := board.grid_to_world(Vector2i(0, 4))
	var c1 := board.grid_to_world(Vector2i(0, 5))
	var c2 := board.grid_to_world(Vector2i(0, 6))
	var grp := kit.group("WestWorkshop_Details", parent)
	_mark_preserve(grp)

	# Overhead warm-gold skylight light guide trough spanning (0,4)..(0,6)
	var trough_y := fy + WALL_H - 0.36
	var z_min := c0.z - CELL * 0.38
	var z_max := c2.z + CELL * 0.38
	_box_bounds(grp, "WestSkylightFrameW", Vector3(c1.x - 0.44, trough_y, z_min), Vector3(c1.x - 0.34, trough_y + 0.22, z_max), cast_iron_mat, false)
	_box_bounds(grp, "WestSkylightFrameE", Vector3(c1.x + 0.34, trough_y, z_min), Vector3(c1.x + 0.44, trough_y + 0.22, z_max), cast_iron_mat, false)
	_box_bounds(grp, "WestSkylightStrip", Vector3(c1.x - 0.32, trough_y + 0.06, z_min + 0.08), Vector3(c1.x + 0.32, trough_y + 0.16, z_max - 0.08), warm_gold_glow_mat, false)
	_box_bounds(grp, "WestSkylightBeam", Vector3(c1.x - 0.26, fy + 0.18, c1.z - 0.65), Vector3(c1.x + 0.26, trough_y + 0.04, c1.z + 0.65), skylight_beam_mat, false)

	# 1900 Walnut & brass surveying drafting table at (0,5)
	var desk_x := c1.x - 0.46
	_box_bounds(grp, "WestSurveyDeskTop", Vector3(desk_x - 0.36, fy + 0.84, c1.z - 0.62), Vector3(desk_x + 0.36, fy + 0.92, c1.z + 0.62), walnut_mat, true)
	_box_bounds(grp, "WestSurveyDeskTrim", Vector3(desk_x - 0.32, fy + 0.924, c1.z - 0.56), Vector3(desk_x + 0.32, fy + 0.945, c1.z + 0.56), blueprint_glow_mat, false)
	for sz in [-0.52, 0.52]:
		_box_bounds(grp, "WestSurveyDeskLeg_%d" % int(sign(sz)), Vector3(desk_x - 0.30, fy + 0.004, c1.z + sz - 0.05), Vector3(desk_x + 0.30, fy + 0.836, c1.z + sz + 0.05), cast_iron_mat, true)
	# Overhead drafting gantry rail & west archive plinth curb
	_box_bounds(grp, "WestCraneRail", Vector3(c1.x - 0.88, fy + 2.54, c0.z - 0.80), Vector3(c1.x - 0.72, fy + 2.68, c2.z + 0.80), cast_iron_mat, false)
	_box_bounds(grp, "WestDraftingCurb", Vector3(desk_x - 0.44, fy + 0.004, c1.z - 0.76), Vector3(desk_x + 0.44, fy + 0.06, c1.z + 0.76), brass_mat, false)

	# Outer black tar seepage puddles along WestWorkshop corridor baseboard & light-bridge doorway edge (clearly extending onto light floor tiles)
	_add_outer_tar_puddle(grp, "WestWorkshop_TarSeep_N", Vector3(c0.x + 0.56, fy, c0.z - 0.18), 1.18, 0.35)
	_add_outer_tar_puddle(grp, "WestWorkshop_TarSeep_Mid", Vector3(c1.x + 0.54, fy, c1.z + 0.30), 1.12, 1.20)
	_add_outer_tar_puddle(grp, "WestWorkshop_TarSeep_S", Vector3(c2.x - 0.48, fy, c2.z + 0.46), 1.15, -0.45)

	# Blueprint copper plate at (0,6) — brass surveying instrument + parchment blueprint scroll (no pink cube!)
	_build_blueprint_pickup(parent, "BlueprintPickup_West", Vector3(c2.x - 0.15, fy, c2.z), "discover_west", "西工坊蓝图铜版（虚空光桥厅）", "西工坊蓝图铜版（虚空光桥厅）", Color("38bdf8"))


func _build_exit_tower_details(parent: Node, board: BoardScript, level: int) -> void:
	var fy := float(level) * HALF_STEP
	var c00 := board.grid_to_world(Vector2i(0, 0))
	var c10 := board.grid_to_world(Vector2i(1, 0))
	var grp := kit.group("ExitTower_Details", parent)
	_mark_preserve(grp)

	# Warm-gold photosensitive lock core at (0,0) (+3.2m)
	_box_bounds(grp, "ExitLockPedestal", Vector3(c00.x - 0.54, fy + 0.004, c00.z - 0.54), Vector3(c00.x + 0.54, fy + 0.88, c00.z + 0.54), cast_iron_mat, true)
	_box_bounds(grp, "ExitLightLockCore", Vector3(c00.x - 0.36, fy + 0.90, c00.z - 0.36), Vector3(c00.x + 0.36, fy + 2.08, c00.z + 0.36), warm_gold_glow_mat, false)
	_box_bounds(grp, "ExitLockCrown", Vector3(c00.x - 0.46, fy + 2.10, c00.z - 0.46), Vector3(c00.x + 0.46, fy + 2.26, c00.z + 0.46), brass_mat, false)

	# Power status indicator pillar near (1,0) E power port
	_box_bounds(grp, "ExitPowerPillar", Vector3(c10.x + 0.62, fy + 0.004, c10.z - 0.42), Vector3(c10.x + 0.88, fy + 1.72, c10.z - 0.16), cast_iron_mat, true)
	_box_bounds(grp, "ExitPowerIndicator", Vector3(c10.x + 0.65, fy + 1.74, c10.z - 0.39), Vector3(c10.x + 0.85, fy + 2.26, c10.z - 0.19), power_off_mat, false)

	# Exit Beacon & Towering Luminous Survey Tower Spire Landmark (fy + 3.0m -> fy + 9.8m, visible across entire level!)
	_box_bounds(grp, "ExitStepPlinth", Vector3(c00.x - 0.78, fy + 0.004, c00.z - 0.78), Vector3(c00.x + 0.78, fy + 0.14, c00.z + 0.78), walnut_mat, false)
	_box_bounds(grp, "ExitButtressBeam", Vector3(c00.x - 0.92, fy + 2.74, c00.z - 0.12), Vector3(c10.x + 0.92, fy + 2.92, c00.z + 0.12), cast_iron_mat, false)
	_box_bounds(parent, "ExitBeacon", Vector3(c00.x - 0.26, fy + 2.28, c00.z - 0.26), Vector3(c00.x + 0.26, fy + 3.10, c00.z + 0.26), power_on_mat, false)
	# 4 cast-iron spire corner lattice legs rising from rooftop (fy + 3.0m -> fy + 8.6m)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var lx := c00.x + float(sx) * 0.78
			var lz := c00.z + float(sz) * 0.78
			_box_bounds(grp, "ExitSpireLeg_%s%s" % ["W" if sx < 0 else "E", "N" if sz < 0 else "S"],
				Vector3(lx - 0.09, fy + 2.96, lz - 0.09), Vector3(lx + 0.09, fy + 8.60, lz + 0.09), cast_iron_mat, false)
	# 3 luminous brass/gold datum rings encircling the spire
	for ri in range(3):
		var ry := fy + 4.40 + float(ri) * 1.75
		var rr := 0.92 - float(ri) * 0.10
		_box_bounds(grp, "ExitSpireRingN_%d" % ri, Vector3(c00.x - rr, ry, c00.z - rr), Vector3(c00.x + rr, ry + 0.14, c00.z - rr + 0.12), warm_gold_glow_mat, false)
		_box_bounds(grp, "ExitSpireRingS_%d" % ri, Vector3(c00.x - rr, ry, c00.z + rr - 0.12), Vector3(c00.x + rr, ry + 0.14, c00.z + rr), warm_gold_glow_mat, false)
		_box_bounds(grp, "ExitSpireRingW_%d" % ri, Vector3(c00.x - rr, ry, c00.z - rr + 0.12), Vector3(c00.x - rr + 0.12, ry + 0.14, c00.z + rr - 0.12), warm_gold_glow_mat, false)
		_box_bounds(grp, "ExitSpireRingE_%d" % ri, Vector3(c00.x + rr - 0.12, ry, c00.z - rr + 0.12), Vector3(c00.x + rr, ry + 0.14, c00.z + rr - 0.12), warm_gold_glow_mat, false)
	# Central glowing emerald-gold lantern column & summit finial (fy + 3.1m -> fy + 9.8m)
	_cylinder(grp, "ExitSpireCoreBeam", Vector3(c00.x, fy + 6.00, c00.z), 0.27, 5.80, power_on_mat, Vector3.ZERO, 16, false)
	_cylinder(grp, "ExitSpireCrownLantern", Vector3(c00.x, fy + 8.95, c00.z), 0.50, 0.95, warm_gold_glow_mat, Vector3.ZERO, 16, false)
	_cylinder(grp, "ExitSpireFinial", Vector3(c00.x, fy + 9.75, c00.z), 0.12, 0.72, brass_mat, Vector3.ZERO, 12, false)
	_add_light(grp, "ExitSpireSkyLight", Vector3(c00.x, fy + 8.60, c00.z), Color(0.32, 0.96, 0.68), 2.40, 26.0)
	# Luminous floor guide chevron into EXIT (1,0) -> (0,0)
	_box_bounds(grp, "ExitFloorGuideStrip", Vector3(c00.x + 0.60, fy + 0.012, c00.z - 0.14), Vector3(c10.x + 0.85, fy + 0.030, c00.z + 0.14), power_on_mat, false)


func _build_procedural_piece(
	parent: Node,
	spec: RoomSpecScript,
	unlocked_start: bool,
	disc_room: String
) -> PieceScript:
	var p := PieceScript.new()
	var sid_str := str(spec.spec_id)
	p.name = "Piece_%s" % sid_str
	p.piece_id = sid_str
	p.spec_id = spec.spec_id
	p.room_spec = spec
	p.display_name = "虚空光桥厅" if spec.spec_id == &"Comp_VirtualBridgeHall" else spec.display_name
	p.structure_type = str(spec.archetype)
	p.piece_color = spec.theme_color
	p.cells = spec.get_footprint_2d()
	p.unlocked_at_start = unlocked_start
	p.discovery_room = disc_room
	p.placed = false
	parent.add_child(p)
	RoomBuilderScript.build_piece_geometry(p, spec)
	kit.own(p)
	return p


func build() -> void:
	scene = Node3D.new()
	scene.name = "RoomPuzzleHubTestbed"
	kit = Kit.new(scene)

	var level := Node3D.new()
	level.set_script(LevelScript)
	kit.put(scene, level, "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.025, 0.030, 0.042)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.62, 0.66, 0.74)
	we.ambient_light_energy = 0.34
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.tonemap_exposure = 0.96
	env.environment = we
	kit.put(level, env, "WorldEnvironment")

	# 1900 Liminal whitebox material palette (all geometry tagged whitebox_preserve = true)
	stone_hub_mat = _make_matte_mat(Color(0.62, 0.66, 0.72), 0.76)
	stone_exit_mat = _make_matte_mat(Color(0.42, 0.66, 0.56), 0.70)
	stone_landmark_mat = _make_matte_mat(Color(0.72, 0.66, 0.56), 0.76)
	stone_curb_mat = _make_matte_mat(Color(0.46, 0.45, 0.42), 0.84)
	wall_plaster_mat = _make_matte_mat(Color(0.76, 0.73, 0.67), 0.82)
	wall_dado_mat = _make_matte_mat(Color(0.52, 0.49, 0.44), 0.78)
	cast_iron_mat = _make_matte_mat(Color(0.19, 0.21, 0.25), 0.50, 0.62)
	brass_mat = _make_matte_mat(Color(0.78, 0.60, 0.24), 0.34, 0.82)
	copper_pipe_mat = _make_matte_mat(Color(0.68, 0.28, 0.18), 0.42, 0.65)
	copper_plate_mat = _make_matte_mat(Color(0.70, 0.38, 0.22), 0.38, 0.72)
	cyan_wire_mat = _make_emissive_mat(Color(0.28, 0.78, 0.92), Color(0.20, 0.78, 0.96), 1.35, 0.30, 0.15)
	porcelain_mat = _make_matte_mat(Color(0.86, 0.90, 0.92), 0.26, 0.05)
	walnut_mat = _make_matte_mat(Color(0.32, 0.22, 0.14), 0.66)
	obstacle_mat = _make_matte_mat(Color(0.26, 0.18, 0.20), 0.86)
	warm_gold_glow_mat = _make_emissive_mat(Color(0.96, 0.82, 0.42), Color(1.0, 0.82, 0.34), 1.45, 0.30, 0.25)
	blueprint_glow_mat = _make_emissive_mat(Color(0.24, 0.76, 0.92), Color(0.20, 0.80, 0.98), 1.25, 0.32, 0.10)
	skylight_beam_mat = _make_translucent_mat(Color(0.98, 0.86, 0.50, 0.045), Color(1.0, 0.86, 0.48), 0.22)
	power_off_mat = _make_emissive_mat(Color(0.72, 0.22, 0.18), Color(0.85, 0.22, 0.16), 0.95, 0.35, 0.10)
	power_on_mat = _make_emissive_mat(Color(0.22, 0.92, 0.58), Color(0.18, 0.92, 0.56), 1.75, 0.30, 0.15)

	# ── 1. Generate Level 2 Fixed-Seed Roguelike Run Data & Configure Board ──
	var run_data: Dictionary = RogueGenScript.generate_run(LEVEL2_SEED, &"level2_fixed")
	var inv_check: Dictionary = RogueGenScript.validate_invariants(run_data)
	assert(bool(inv_check.get("ok", false)), "Level 2 fixed run invariants failed: %s" % str(inv_check.get("errors", [])))

	var board := BoardScript.new()
	board.grid_width = 9
	board.grid_height = 9
	board.cell_size = CELL
	board.use_rogue_solver = true
	board.configure_from_run_data(run_data)
	kit.put(scene, board, "RoomPuzzleBoard")

	var fixed_grp := kit.group("FixedRooms", board)
	_mark_preserve(fixed_grp)
	var fixed_ew := kit.group("EdgeWalls", fixed_grp)
	_mark_preserve(fixed_ew)
	var pieces_grp := kit.group("Pieces", board)
	_mark_preserve(pieces_grp)

	# Group fixed voxels by region with exact voxel elevation levels
	var fixed_voxels: Dictionary = run_data.get("fixed_voxels", {})
	var region_voxels: Dictionary = {}
	var region_levels: Dictionary = {}
	for raw_key in fixed_voxels.keys():
		var vpos: Vector3i = SolverScript.parse_vkey(str(raw_key))
		var fdata: Dictionary = fixed_voxels[raw_key]
		var reg: String = str(fdata.get("region", "FIXED"))
		if reg == "OBSTACLE":
			continue
		if not region_voxels.has(reg):
			region_voxels[reg] = []
			region_levels[reg] = vpos.y
		(region_voxels[reg] as Array).append(vpos)

	for reg_name in region_voxels.keys():
		var gnode := kit.group(str(reg_name), fixed_grp)
		_mark_preserve(gnode)
		var vlist: Array = region_voxels[reg_name]
		var cset: Dictionary = {}
		for vp in vlist:
			var v3: Vector3i = vp
			cset[Vector2i(v3.x, v3.z)] = true
		var fmat: Material = stone_landmark_mat
		if reg_name == "HB":
			fmat = stone_hub_mat
		elif reg_name == "EXIT":
			fmat = stone_exit_mat
		for vp in vlist:
			var v3: Vector3i = vp
			var c2 := Vector2i(v3.x, v3.z)
			var wp := board.grid_to_world(c2)
			var fy := float(v3.y) * HALF_STEP
			_build_cell_floor(gnode, "%s_%d_%d" % [str(reg_name), c2.x, c2.y], wp.x, fy, wp.z, fmat)
			_build_corner_posts(gnode, str(reg_name), c2, wp.x, fy, wp.z, cset, wall_dado_mat)
			for d in BoardScript.DIRS:
				if not cset.has(c2 + Vector2i(BoardScript.DIR_VEC[d])):
					_build_edge_wall(fixed_ew, "FixedEdge_%d_%d_%s" % [c2.x, c2.y, d], wp.x, fy, wp.z, d, wall_plaster_mat, v3.y)

	# Build 4 Symmetric Inner-Corner Obstacles rising full height (0m -> +6.8m) to block sightlines at all levels
	var obs_grp := kit.group("Obstacles", fixed_grp)
	_mark_preserve(obs_grp)
	for oc in board.obstacle_cells:
		var wp := board.grid_to_world(oc)
		var h := CELL * 0.44
		_box_bounds(obs_grp, "Obs_%d_%d" % [oc.x, oc.y], Vector3(wp.x - h, -0.18, wp.z - h), Vector3(wp.x + h, 2.0 * HALF_STEP + WALL_H + 0.40, wp.z + h), obstacle_mat, true)

	# Center Hub Puzzle Console Table at (4,4)
	var hb_center := board.grid_to_world(Vector2i(4, 4))
	var console := Node3D.new()
	_mark_preserve(console)
	kit.put(fixed_grp, console, "PuzzleConsole", hb_center)
	_box_bounds(console, "TableBase", Vector3(-0.76, 0.008, -0.60), Vector3(0.76, 1.05, 0.60), walnut_mat, true)
	_box_bounds(console, "TableBrassTrim", Vector3(-0.79, 1.01, -0.63), Vector3(0.79, 1.06, 0.63), brass_mat, false)
	_box_bounds(console, "TableScreen", Vector3(-0.62, 1.064, -0.48), Vector3(0.62, 1.15, 0.48), _make_matte_mat(Color(0.11, 0.14, 0.19), 0.85), false)
	kit.interactable(console, "puzzle_console", "中心地形拼图台", "中心地形拼图台", "编辑地形沙盘", "编辑地形沙盘", "toggle_board_mode", Vector3(0.0, 0.9, 0.0), "Interactable", Vector3(1.5, 1.6, 2.8))

	# Upgraded 1900 Liminal Fixed Landmark Architecture & Props
	_build_hb_architecture(fixed_grp, board)
	_build_east_archive_details(fixed_grp, board, int(region_levels.get("EastArchive", 1)))
	_build_south_vault_details(fixed_grp, board, int(region_levels.get("SouthVault", 0)))
	_build_west_workshop_details(fixed_grp, board, int(region_levels.get("WestWorkshop", 1)))
	_build_exit_tower_details(fixed_grp, board, int(region_levels.get("EXIT", 2)))

	# ── 2. Build All 6 Procedural RoomPuzzlePiece3D Nodes from Run Data ──
	var starting_ids: Dictionary = {}
	for s_spec in run_data.get("starting_hand", []):
		if s_spec is RoomSpecScript:
			starting_ids[(s_spec as RoomSpecScript).spec_id] = true

	var disc_by_spec: Dictionary = {}
	var lm_unlocks: Dictionary = run_data.get("landmark_unlocks", {})
	for lname in lm_unlocks.keys():
		for sid in lm_unlocks[lname]:
			disc_by_spec[StringName(sid)] = str(lname)

	var piece_by_spec: Dictionary = {}
	for raw_spec in run_data.get("piece_pool", []):
		if not (raw_spec is RoomSpecScript):
			continue
		var spec := raw_spec as RoomSpecScript
		var unlocked_start := starting_ids.has(spec.spec_id)
		var disc_room := str(disc_by_spec.get(spec.spec_id, ""))
		var p := _build_procedural_piece(pieces_grp, spec, unlocked_start, disc_room)
		piece_by_spec[spec.spec_id] = p

	assert(piece_by_spec.size() == 6, "Level 2 fixed template must contain exactly 6 procedural pieces, got %d" % piece_by_spec.size())

	# ── 2b. 3D Folded Survey Gallery & Multi-Tier Perimeter Catwalk Network (y=0.0 -> +1.6 -> +3.4 -> +4.8m) ──
	SurveyLoopsScript.build(scene, scene, Callable(self, "_box_bounds"), Callable(self, "_make_matte_mat"), Callable(self, "_make_emissive_mat"))

	# ── 3. Lighting, Local Environment Volume & Player ──
	var lighting := kit.group("Lighting")
	var ex_center := board.grid_to_world(Vector2i(0, 0))
	var ea_center := board.grid_to_world(Vector2i(8, 4))
	var sv_center := board.grid_to_world(Vector2i(4, 8))
	var ww_center := board.grid_to_world(Vector2i(0, 5))
	_add_light(lighting, "HubLight", hb_center + Vector3(0.0, 2.85, 0.0), Color(0.95, 0.90, 0.80), 1.65, 15.0)
	_add_light(lighting, "ExitLight", ex_center + Vector3(0.0, 2.0 * HALF_STEP + 2.6, 0.0), Color(0.96, 0.82, 0.44), 1.75, 14.0)
	_add_light(lighting, "EastArchiveLight", ea_center + Vector3(0.0, HALF_STEP + 2.5, 0.0), Color(0.96, 0.84, 0.62), 1.20, 11.0)
	_add_light(lighting, "SouthVaultLight", sv_center + Vector3(0.0, 2.5, 0.0), Color(0.76, 0.88, 0.96), 1.20, 11.0)
	_add_light(lighting, "WestWorkshopLight", ww_center + Vector3(0.0, HALF_STEP + 2.5, 0.0), Color(0.98, 0.88, 0.58), 1.30, 12.0)
	_add_light(lighting, "CenterFill", Vector3(0.0, 8.5, 0.0), Color(0.78, 0.82, 0.90), 1.35, 32.0)

	var env_vols := kit.group("EnvironmentVolumes")
	var vol_lit := LocalEnvVol.new()
	vol_lit.active = true
	vol_lit.priority = 10
	vol_lit.box_size = Vector3(34.0, 14.0, 34.0)
	vol_lit.ambient_light_color = Color(0.62, 0.66, 0.74)
	vol_lit.ambient_light_energy = 0.34
	vol_lit.background_color = Color(0.025, 0.030, 0.042)
	kit.put(env_vols, vol_lit, "EnvVol_Lit", Vector3(0.0, 3.0, 0.0))

	var player := PlayerScript.new()
	player.hero_id = "whitebox"
	player.allow_lamp_toggle = false
	player.allow_crouch = true
	player.allow_controller_actions = true
	kit.put(scene, player, "Player", hb_center + Vector3(0.0, 0.04, 1.4))

	# ── 4. Verify Starting Hand & Full 6-Piece Verified Solution via Rogue Solver ──
	# Preset A: Starting hand placements (T_SunkenPump + I_RelayStair -> reaches SouthVault, NOT EXIT)
	for sp_entry in run_data.get("starting_placements", []):
		var sid: StringName = sp_entry["spec_id"]
		if piece_by_spec.has(sid):
			var p: PieceScript = piece_by_spec[sid]
			p.placed = true
			p.grid_pos = Vector2i(sp_entry["anchor"])
			p.grid_rot = posmod(int(sp_entry["rotation_steps"]) * 90, 360)
	var init_ev := board.apply_board_state()
	print("START_STATE_CHECK exit_reachable=%s placed=%d reached=%s" % [
		str(init_ev.get("exit_reachable", false)),
		int(init_ev.get("placed_count", 0)),
		str(init_ev.get("reached_tags", [])),
	])
	assert((init_ev.get("reached_tags", []) as Array).has("SouthVault"), "Initial layout must reach SouthVault!")
	assert(not bool(init_ev.get("exit_reachable", false)), "Initial layout must NOT reach EXIT yet!")

	# Preset B: Full 6-piece verified solution (Walk + Power + Light Solidification -> EXIT +3.2m unlocked!)
	for sol_entry in run_data.get("verified_solution", []):
		var sid: StringName = sol_entry["spec_id"]
		if piece_by_spec.has(sid):
			var p: PieceScript = piece_by_spec[sid]
			p.placed = true
			p.grid_pos = Vector2i(sol_entry["anchor"])
			p.grid_rot = posmod(int(sol_entry["rotation_steps"]) * 90, 360)
	var full_ev := board.apply_board_state()
	print("FULL_COMPLEX_CHECK exit_reachable=%s placed=%d reached=%s exit_conditions=%s" % [
		str(full_ev.get("exit_reachable", false)),
		int(full_ev.get("placed_count", 0)),
		str(full_ev.get("reached_tags", [])),
		str(full_ev.get("exit_conditions", {})),
	])
	assert(bool(full_ev.get("exit_reachable", false)), "Full 6-piece rogue solution must unlock EXIT!")

	# Restore clean initial state (only starting hand placed) before saving .tscn
	for p in board.get_pieces():
		p.placed = false
		p.grid_pos = Vector2i.ZERO
		p.grid_rot = 0
	for sp_entry in run_data.get("starting_placements", []):
		var sid: StringName = sp_entry["spec_id"]
		if piece_by_spec.has(sid):
			var p: PieceScript = piece_by_spec[sid]
			p.placed = true
			p.grid_pos = Vector2i(sp_entry["anchor"])
			p.grid_rot = posmod(int(sp_entry["rotation_steps"]) * 90, 360)
	board.apply_board_state()
	_soften_skylight_beams(scene)

	var ps := PackedScene.new()
	assert(ps.pack(scene) == OK, "pack failed")
	assert(ResourceSaver.save(ps, OUT_PATH) == OK, "save failed")
	print("saved %s (%d nodes): OK" % [OUT_PATH, _count_nodes(scene)])
	scene.free()


func _add_light(parent: Node, lname: String, pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = true
	kit.put(parent, l, lname, pos)
	return l


func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n
