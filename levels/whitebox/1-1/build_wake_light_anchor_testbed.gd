extends SceneTree
## Builds `levels/whitebox/1-1/1-1.tscn`:
## A watertight, zero-coplanar-overlap whitebox testbed with:
## 1) Bedroom: automated intro -> light-anchor wake -> realistic 0.90x1.15m vent escape
## 2) Suspended Blue-Green Cluttered Corridor: vent seals behind player, floor-to-ceiling
##    anti-cheese clutter + movable crates blocking corridor switch, suspended over a
##    pitch-black abyss that can only be crossed by switching OFF the corridor light to
##    trigger darkness uncertainty (erasing the heavy bulkhead & condensing a bridge).

const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")
const LevelScript := preload("res://levels/whitebox/1-1/WakeLightAnchorTestbedLevel.gd")
const PlayerScript := preload("res://gameplay/player/ShoulderPlayer3D.gd")

const OUT_PATH := "res://levels/whitebox/1-1/1-1.tscn"
const WALL_H := 3.80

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


func _make_void_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.0, 0.0, 0.0)
	return m


func _make_glass_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.72, 0.88, 0.24)
	m.roughness = 0.08
	m.metallic = 0.12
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
			var bx := cur_xf.basis.x.abs() * half.x
			var by := cur_xf.basis.y.abs() * half.y
			var bz := cur_xf.basis.z.abs() * half.z
			var ext := bx + by + bz
			out.append({
				"name": str(scene.get_path_to(mi)),
				"min": c - ext,
				"max": c + ext,
			})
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


func build() -> void:
	scene = Structure.new()
	scene.name = "WakeLightAnchorTestbed"
	scene.template_id = "test_wake_light_anchor"
	scene.room_label = "Opening Light Anchor Whitebox Testbed"
	scene.lot_size = 32
	kit = Kit.new(scene, WALL_H)

	# ── Level Controller & Pitch-Dark Interior Environment ──
	var level := LevelScript.new()
	level.set_meta("disable_whitebox_studio_lights", true)
	kit.put(scene, level, "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	# Deep slate-blue abyss backdrop (#080D14) so aerial black filaments form clear silhouettes
	we.background_color = Color(0.031, 0.051, 0.078)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.72, 0.75, 0.80)
	we.ambient_light_energy = 0.18
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(level, env, "WorldEnvironment")

	var floor_mat: Material = WhiteboxRender.get_material("floor")
	var wall_mat: Material = WhiteboxRender.get_material("wall")
	var ceil_mat: Material = WhiteboxRender.get_material("ceiling")
	var door_mat: Material = WhiteboxRender.get_material("door")
	var inter_mat: Material = WhiteboxRender.get_material("interactable")
	var prop_mat: Material = WhiteboxRender.get_material("prop")
	var void_mat: Material = _make_void_mat()
	var wood_mat: Material = _make_matte_mat(Color(0.42, 0.28, 0.18), 0.78)
	var crate_mat: Material = _make_matte_mat(Color(0.66, 0.46, 0.24), 0.84)
	var heavy_steel_mat: Material = _make_matte_mat(Color(0.18, 0.22, 0.25), 0.68)
	var heavy_rubble_mat: Material = _make_matte_mat(Color(0.28, 0.30, 0.32), 0.88)
	var midnight_mat: Material = _make_matte_mat(Color(0.02, 0.03, 0.06), 0.95)

	# ── 1. Watertight Static Architecture (Zero Coplanar Overlap) ──
	var arch := kit.group("Architecture")

	# Floors (y in [-0.20, 0.00], disjoint X spans)
	_box_bounds(arch, "Floor_Room", Vector3(-3.00, -0.20, -3.00), Vector3(3.00, 0.00, 3.00), floor_mat)
	_box_bounds(arch, "Floor_DoorThreshold", Vector3(3.00, -0.20, -0.65), Vector3(3.24, 0.00, 0.65), floor_mat)
	_box_bounds(arch, "Floor_Hallway", Vector3(3.24, -0.20, -1.80), Vector3(7.60, 0.00, 1.80), floor_mat)

	# Ceilings (disjoint X spans)
	_box_bounds(arch, "Ceil_Room", Vector3(-3.24, 3.80, -3.24), Vector3(3.24, 4.00, 3.24), ceil_mat)
	_box_bounds(arch, "Ceil_Hallway", Vector3(3.24, 3.80, -2.04), Vector3(7.84, 4.00, 2.04), ceil_mat)

	# Guest Room South Wall (solid)
	_box_bounds(arch, "Wall_Room_South", Vector3(-3.24, 0.00, 3.00), Vector3(3.24, 3.80, 3.24), wall_mat)

	# Guest Room North Wall (window opening: x in [-1.10, 1.10], y in [0.95, 2.55])
	_box_bounds(arch, "Wall_Room_North_W", Vector3(-3.24, 0.00, -3.24), Vector3(-1.10, 3.80, -3.00), wall_mat)
	_box_bounds(arch, "Wall_Room_North_E", Vector3(1.10, 0.00, -3.24), Vector3(3.24, 3.80, -3.00), wall_mat)
	_box_bounds(arch, "Wall_Room_North_Bot", Vector3(-1.10, 0.00, -3.24), Vector3(1.10, 0.95, -3.00), wall_mat)
	_box_bounds(arch, "Wall_Room_North_Top", Vector3(-1.10, 2.55, -3.24), Vector3(1.10, 3.80, -3.00), wall_mat)

	# Guest Room East Wall (door opening: z in [-0.65, 0.65], y in [0.00, 2.30])
	_box_bounds(arch, "Wall_Room_East_N", Vector3(3.00, 0.00, -3.00), Vector3(3.24, 3.80, -0.65), wall_mat)
	_box_bounds(arch, "Wall_Room_East_S", Vector3(3.00, 0.00, 0.65), Vector3(3.24, 3.80, 3.00), wall_mat)
	_box_bounds(arch, "Wall_Room_East_Top", Vector3(3.00, 2.30, -0.65), Vector3(3.24, 3.80, 0.65), wall_mat)

	# Guest Room West Wall (realistic maintenance vent opening: z in [-0.45, 0.45], y in [1.80, 2.95])
	_box_bounds(arch, "Wall_Room_West_N", Vector3(-3.24, 0.00, -3.00), Vector3(-3.00, 3.80, -0.45), wall_mat)
	_box_bounds(arch, "Wall_Room_West_S", Vector3(-3.24, 0.00, 0.45), Vector3(-3.00, 3.80, 3.00), wall_mat)
	_box_bounds(arch, "Wall_Room_West_Bot", Vector3(-3.24, 0.00, -0.45), Vector3(-3.00, 1.80, 0.45), wall_mat)
	_box_bounds(arch, "Wall_Room_West_Top", Vector3(-3.24, 3.12, -0.45), Vector3(-3.00, 3.80, 0.45), wall_mat)

	# Entry Hallway Enclosure (x in [3.24, 7.60], z in [-1.80, 1.80])
	_box_bounds(arch, "Wall_Hall_North", Vector3(3.24, 0.00, -2.04), Vector3(7.84, 3.80, -1.80), wall_mat)
	_box_bounds(arch, "Wall_Hall_South", Vector3(3.24, 0.00, 1.80), Vector3(7.84, 3.80, 2.04), wall_mat)
	_box_bounds(arch, "Wall_Hall_East", Vector3(7.60, 0.00, -1.80), Vector3(7.84, 3.80, 1.80), wall_mat)

	# Sealed Exterior Night Well outside North Window
	var night_well := kit.group("NightWindowWell")
	for nwn in [
		_box_bounds(night_well, "NightWell_Floor", Vector3(-3.24, -0.20, -7.24), Vector3(3.24, 0.00, -3.24), midnight_mat, false),
		_box_bounds(night_well, "NightWell_Ceil", Vector3(-3.24, 3.80, -7.24), Vector3(3.24, 4.00, -3.24), midnight_mat, false),
		_box_bounds(night_well, "NightWell_North", Vector3(-3.24, 0.00, -7.48), Vector3(3.24, 3.80, -7.24), midnight_mat, false),
		_box_bounds(night_well, "NightWell_West", Vector3(-3.48, 0.00, -7.24), Vector3(-3.24, 3.80, -3.24), midnight_mat, false),
		_box_bounds(night_well, "NightWell_East", Vector3(3.24, 0.00, -7.24), Vector3(3.48, 3.80, -3.24), midnight_mat, false),
		_box_bounds(night_well, "NightSilhouette_Left", Vector3(-2.60, 0.00, -6.50), Vector3(-0.90, 3.40, -5.20), void_mat, false),
		_box_bounds(night_well, "NightSilhouette_Right", Vector3(0.75, 0.00, -6.80), Vector3(2.50, 3.10, -5.40), void_mat, false),
	]:
		nwn.set_meta("whitebox_preserve", true)

	# Realistic Maintenance Vent Duct (x in [-5.36, -3.24], inner z in [-0.45, 0.45], inner y in [1.80, 2.95])
	var vent := kit.group("VentDuct")
	_box_bounds(vent, "Vent_Floor", Vector3(-5.36, 1.66, -0.45), Vector3(-3.24, 1.80, 0.45), door_mat)
	_box_bounds(vent, "Vent_Ceil", Vector3(-5.36, 3.12, -0.45), Vector3(-3.24, 3.24, 0.45), ceil_mat)
	_box_bounds(vent, "Vent_North", Vector3(-5.36, 1.66, -0.59), Vector3(-3.24, 3.24, -0.45), door_mat)
	_box_bounds(vent, "Vent_South", Vector3(-5.36, 1.66, 0.45), Vector3(-3.24, 3.24, 0.59), door_mat)
	# Proper recessed metallic vent frame protruding 5cm on bedroom west wall (no floating shelf!)
	_box_bounds(vent, "VentFrame_Top", Vector3(-3.00, 3.12, -0.51), Vector3(-2.95, 3.18, 0.51), door_mat, false)
	_box_bounds(vent, "VentFrame_Bot", Vector3(-3.00, 1.74, -0.51), Vector3(-2.95, 1.80, 0.51), door_mat, false)
	_box_bounds(vent, "VentFrame_N", Vector3(-3.00, 1.80, -0.51), Vector3(-2.95, 3.12, -0.45), door_mat, false)
	_box_bounds(vent, "VentFrame_S", Vector3(-3.00, 1.80, 0.45), Vector3(-2.95, 3.12, 0.51), door_mat, false)
	# Broken upper louver slat (leaves y in [1.80, 3.06] = 1.26m clear > 1.18m crouch height)
	_box_bounds(vent, "Vent_Grille_TopSlat", Vector3(-3.16, 3.06, -0.43), Vector3(-3.08, 3.11, 0.43), door_mat, false)

	# ── 1b. Suspended Blue-Green Short Corridor over Pitch-Black Abyss ──
	# Corridor span: x in [-14.80, -5.60], inner z in [-1.30, +1.30], inner y in [0.00, 3.20]
	var corr := kit.group("SuspendedCorridor")

	# Near Landing Platform (x in [-8.30, -5.60], widened north to z=-1.88 for clear 3P camera framing) & Far Exit Platform (x in [-14.80, -11.30])
	# Abyss gap: x in [-11.30, -8.30] (3.0m wide bottomless black chasm!)
	_box_bounds(corr, "Floor_Corr_Near", Vector3(-8.30, -0.20, -1.88), Vector3(-5.60, 0.00, 1.60), floor_mat)
	_box_bounds(corr, "Floor_Corr_Far", Vector3(-14.80, -0.20, -1.60), Vector3(-11.30, 0.00, 1.60), floor_mat)

	# Corridor Ceiling (continuous concrete canopy above the suspended walkway)
	_box_bounds(corr, "Ceil_Corr_Near", Vector3(-8.30, 3.20, -2.12), Vector3(-5.36, 3.40, 1.84), ceil_mat)
	# Ceil_Corr_Abyss removed: open abyss vista is built by AbyssVistaBuilder
	_box_bounds(corr, "Ceil_Corr_Far", Vector3(-15.04, 3.20, -1.84), Vector3(-11.30, 3.40, 1.84), ceil_mat)

	# Corridor East Wall (vent mouth at z in [-0.45, 0.45], y in [1.80, 2.95])
	_box_bounds(corr, "Wall_Corr_East_N", Vector3(-5.60, 0.00, -1.88), Vector3(-5.36, 3.20, -0.45), wall_mat)
	_box_bounds(corr, "Wall_Corr_East_S", Vector3(-5.60, 0.00, 0.45), Vector3(-5.36, 3.20, 1.60), wall_mat)
	_box_bounds(corr, "Wall_Corr_East_Bot", Vector3(-5.60, 0.00, -0.45), Vector3(-5.36, 1.80, 0.45), wall_mat)
	_box_bounds(corr, "Wall_Corr_East_Top", Vector3(-5.60, 3.12, -0.45), Vector3(-5.36, 3.20, 0.45), wall_mat)

	# Corridor Side Walls on Near & Far platforms (with clean maintenance archways to South Pit & North Gantry!)
	_box_bounds(corr, "Wall_Corr_Near_N", Vector3(-8.30, -7.80, -2.12), Vector3(-5.36, 3.20, -1.88), wall_mat)
	# Wall_Corr_Near_S split around South Return Archway (x in [-7.60, -6.00], y in [0.00, 2.40])
	_box_bounds(corr, "Wall_Corr_Near_S_W", Vector3(-8.30, -7.80, 1.60), Vector3(-7.60, 3.20, 1.84), wall_mat)
	_box_bounds(corr, "Wall_Corr_Near_S_E", Vector3(-6.00, -7.80, 1.60), Vector3(-5.36, 3.20, 1.84), wall_mat)
	_box_bounds(corr, "Wall_Corr_Near_S_Bot", Vector3(-7.60, -7.80, 1.60), Vector3(-6.00, 0.00, 1.84), wall_mat)
	_box_bounds(corr, "Wall_Corr_Near_S_Top", Vector3(-7.60, 2.40, 1.60), Vector3(-6.00, 3.20, 1.84), wall_mat)
	# Wall_Corr_Far_N split around North Gantry Archway (x in [-13.80, -12.20], y in [0.00, 2.40])
	_box_bounds(corr, "Wall_Corr_Far_N_W", Vector3(-15.04, -7.80, -1.84), Vector3(-13.80, 3.20, -1.60), wall_mat)
	_box_bounds(corr, "Wall_Corr_Far_N_E", Vector3(-12.20, -7.80, -1.84), Vector3(-11.30, 3.20, -1.60), wall_mat)
	_box_bounds(corr, "Wall_Corr_Far_N_Bot", Vector3(-13.80, -7.80, -1.84), Vector3(-12.20, 0.00, -1.60), wall_mat)
	_box_bounds(corr, "Wall_Corr_Far_N_Top", Vector3(-13.80, 2.40, -1.84), Vector3(-12.20, 3.20, -1.60), wall_mat)
	# Wall_Corr_Far_S split around South Pit Archway (x in [-13.80, -12.20], y in [0.00, 2.40])
	_box_bounds(corr, "Wall_Corr_Far_S_W", Vector3(-15.04, -7.80, 1.60), Vector3(-13.80, 3.20, 1.84), wall_mat)
	_box_bounds(corr, "Wall_Corr_Far_S_E", Vector3(-12.20, -7.80, 1.60), Vector3(-11.30, 3.20, 1.84), wall_mat)
	_box_bounds(corr, "Wall_Corr_Far_S_Bot", Vector3(-13.80, -7.80, 1.60), Vector3(-12.20, 0.00, 1.84), wall_mat)
	_box_bounds(corr, "Wall_Corr_Far_S_Top", Vector3(-13.80, 2.40, 1.60), Vector3(-12.20, 3.20, 1.84), wall_mat)
	# Wall_Corr_West split around ExitDoor opening (z in [-0.56, 0.56], y in [0.00, 2.22]) so opening reveals ExitRevealAlcove!
	_box_bounds(corr, "Wall_Corr_West_N", Vector3(-15.04, 0.00, -1.60), Vector3(-14.80, 3.20, -0.56), wall_mat)
	_box_bounds(corr, "Wall_Corr_West_S", Vector3(-15.04, 0.00, 0.56), Vector3(-14.80, 3.20, 1.60), wall_mat)
	_box_bounds(corr, "Wall_Corr_West_Top", Vector3(-15.04, 2.22, -0.56), Vector3(-14.80, 3.20, 0.56), wall_mat)

	# Abyss safety edge curbs + exposed broken support girders sticking over the drop-off
	_box_bounds(corr, "AbyssCurb_Near", Vector3(-8.30, 0.00, -1.84), Vector3(-8.20, 0.08, 1.56), door_mat)
	_box_bounds(corr, "AbyssCurb_Far", Vector3(-11.40, 0.00, -1.56), Vector3(-11.30, 0.08, 1.56), door_mat)
	_box_bounds(corr, "AbyssGirder_NearN", Vector3(-8.62, -0.18, -1.22), Vector3(-8.30, -0.04, -1.04), door_mat, false)
	_box_bounds(corr, "AbyssGirder_NearS", Vector3(-8.55, -0.18, 1.04), Vector3(-8.30, -0.04, 1.22), door_mat, false)
	_box_bounds(corr, "AbyssGirder_FarN", Vector3(-11.30, -0.18, -1.22), Vector3(-10.98, -0.04, -1.04), door_mat, false)
	_box_bounds(corr, "AbyssGirder_FarS", Vector3(-11.30, -0.18, 1.04), Vector3(-11.05, -0.04, 1.22), door_mat, false)
	# Exposed underside skirt slabs so the corridor clearly hangs suspended in the black void
	_box_bounds(corr, "CorridorUnderside_Near", Vector3(-8.30, -0.58, -1.84), Vector3(-8.12, -0.20, 1.56), wall_mat, false)
	_box_bounds(corr, "CorridorUnderside_Far", Vector3(-11.48, -0.58, -1.56), Vector3(-11.30, -0.20, 1.56), wall_mat, false)
	# Deep descending concrete support piers vanishing into the pitch-black abyss below

	# PitchBlackAbyss & distant abyss columns replaced by AbyssVistaBuilder

	# Corridor Teal Light Switch on North Wall (z=-1.88, initially blocked by MovableClutter!)
	var csw_grp := Node3D.new()
	kit.put(corr, csw_grp, "CorridorSwitch")
	var csw_plate := _box_bounds(csw_grp, "CorrSwitchPlate", Vector3(-7.42, 1.14, -1.88), Vector3(-7.22, 1.36, -1.83), inter_mat)
	var csw_tog := _box_bounds(csw_grp, "CorrSwitchToggle", Vector3(-7.35, 1.21, -1.83), Vector3(-7.29, 1.29, -1.79), door_mat, false)
	var csw_ind := _box_bounds(csw_grp, "CorrSwitchIndicator", Vector3(-7.36, 1.30, -1.83), Vector3(-7.28, 1.35, -1.805), _make_emissive_mat(Color(0.24, 0.88, 0.86), Color(0.24, 0.88, 0.86), 1.6), false)
	csw_ind.set_meta("whitebox_preserve", true)
	kit.interactable(csw_plate, "corridor_switch", "走廊灯开关", "Corridor Light Switch", "开关走廊灯", "Toggle Corridor Light", "toggle_corridor_light", Vector3(0.0, 0.05, 0.18), "Interactable")

	# Far-side Exit Door (recessed frame, door leaf positioned at west wall edge so -90 deg swing clears frame cleanly)
	_box_bounds(corr, "ExitDoor_FrameTop", Vector3(-14.80, 2.22, -0.66), Vector3(-14.66, 2.32, 0.66), door_mat)
	_box_bounds(corr, "ExitDoor_FrameN", Vector3(-14.80, 0.00, -0.66), Vector3(-14.66, 2.22, -0.56), door_mat)
	_box_bounds(corr, "ExitDoor_FrameS", Vector3(-14.80, 0.00, 0.56), Vector3(-14.66, 2.22, 0.66), door_mat)
	var exit_leaf := _box_bounds(corr, "ExitDoor_Leaf", Vector3(-15.02, 0.02, -0.55), Vector3(-14.94, 2.20, 0.55), door_mat)
	# Sleek brushed-steel lever handle parented onto ExitDoor_Leaf (replaces oversized light-yellow placeholder block)
	var exit_hdl := _box_bounds(exit_leaf, "ExitDoor_Handle", Vector3(0.04, -0.04, 0.34), Vector3(0.075, -0.01, 0.45), heavy_steel_mat, false)
	exit_hdl.set_meta("whitebox_preserve", true)
	kit.interactable(exit_leaf, "exit_door", "出口门", "Exit Door", "离开", "Open Exit", "open_exit", Vector3(0.32, 0.05, 0.0), "Interactable")
	var exit_sign := _box_bounds(corr, "ExitDoor_Beacon", Vector3(-14.74, 2.36, -0.26), Vector3(-14.64, 2.50, 0.26), _make_emissive_mat(Color(0.28, 0.94, 0.82), Color(0.22, 0.90, 0.78), 2.2), false)
	exit_sign.set_meta("whitebox_preserve", true)

	# ── 2. Dynamic State Nodes (Zero Overlap in Every State) ──
	var dyn := kit.group("DynamicState")

	# 2a. Bedroom Openable Door Group (PRE_SLEEP only)
	var door_grp := Node3D.new()
	kit.put(dyn, door_grp, "DoorOpenableGroup")
	_box_bounds(door_grp, "DoorFrame_Top", Vector3(3.04, 2.22, -0.65), Vector3(3.20, 2.30, 0.65), door_mat)
	_box_bounds(door_grp, "DoorFrame_N", Vector3(3.04, 0.00, -0.65), Vector3(3.20, 2.22, -0.57), door_mat)
	_box_bounds(door_grp, "DoorFrame_S", Vector3(3.04, 0.00, 0.57), Vector3(3.20, 2.22, 0.65), door_mat)
	_box_bounds(door_grp, "DoorStop_N", Vector3(3.165, 0.004, -0.57), Vector3(3.195, 2.216, -0.545), door_mat, false)
	_box_bounds(door_grp, "DoorStop_S", Vector3(3.165, 0.004, 0.545), Vector3(3.195, 2.216, 0.57), door_mat, false)
	_box_bounds(door_grp, "DoorStop_Top", Vector3(3.165, 2.195, -0.545), Vector3(3.195, 2.22, 0.545), door_mat, false)

	var door_hinge := Node3D.new()
	kit.put(door_grp, door_hinge, "DoorHinge", Vector3(3.08, 0.00, -0.568))
	var door_leaf := _box_bounds(door_hinge, "DoorLeaf", Vector3(0.00, 0.004, 0.00), Vector3(0.08, 2.216, 1.136), wood_mat)
	door_leaf.set_meta("whitebox_preserve", true)
	_box_bounds(door_hinge, "DoorHandle_Hall", Vector3(0.08, 0.98, 0.94), Vector3(0.14, 1.04, 1.06), inter_mat, false)
	_box_bounds(door_hinge, "DoorHandle_Room", Vector3(-0.06, 0.98, 0.94), Vector3(0.00, 1.04, 1.06), inter_mat, false)
	kit.interactable(door_leaf, "room_door", "房门", "Room Door", "推门", "Open / Close", "toggle_door", Vector3(0.0, 0.05, 0.35), "Interactable")

	# 2b. Bedroom Sealed Door Wall (POST_WAKE only)
	_box_bounds(dyn, "DoorSealedWall", Vector3(3.00, 0.00, -0.65), Vector3(3.24, 2.30, 0.65), wall_mat)

	# 2c. Bedroom Openable Window Group (PRE_SLEEP only)
	var win_grp := Node3D.new()
	kit.put(dyn, win_grp, "WindowOpenableGroup")
	_box_bounds(win_grp, "WinFrame_Bot", Vector3(-1.10, 0.95, -3.18), Vector3(1.10, 1.03, -3.06), door_mat)
	_box_bounds(win_grp, "WinFrame_Top", Vector3(-1.10, 2.47, -3.18), Vector3(1.10, 2.55, -3.06), door_mat)
	_box_bounds(win_grp, "WinFrame_L", Vector3(-1.10, 1.03, -3.18), Vector3(-1.02, 2.47, -3.06), door_mat)
	_box_bounds(win_grp, "WinFrame_R", Vector3(1.02, 1.03, -3.18), Vector3(1.10, 2.47, -3.06), door_mat)
	_box_bounds(win_grp, "WinMullion_V", Vector3(-0.03, 1.03, -3.16), Vector3(0.03, 2.47, -3.08), door_mat)
	var glass_mat := _make_glass_mat()
	var gl := _box_bounds(win_grp, "WinGlass_L", Vector3(-1.02, 1.03, -3.13), Vector3(-0.03, 2.47, -3.11), glass_mat)
	var gr := _box_bounds(win_grp, "WinGlass_R", Vector3(0.03, 1.03, -3.13), Vector3(1.02, 2.47, -3.11), glass_mat)
	gl.set_meta("whitebox_preserve", true)
	gr.set_meta("whitebox_preserve", true)

	# 2d. Bedroom Sealed Window Wall (POST_WAKE only)
	_box_bounds(dyn, "WindowSealedWall", Vector3(-1.10, 0.95, -3.24), Vector3(1.10, 2.55, -3.00), wall_mat)

	# 2e. Bedroom Dark-Corner Control Props (PRE_SLEEP only)
	var dark_props := Node3D.new()
	kit.put(dyn, dark_props, "DarkZoneProps")
	var dd_top := _box_bounds(dark_props, "DarkDesk_Top", Vector3(1.30, 0.72, -2.55), Vector3(2.50, 0.80, -1.75), wood_mat)
	dd_top.set_meta("whitebox_preserve", true)
	_box_bounds(dark_props, "DarkDesk_LegFL", Vector3(1.34, 0.00, -1.85), Vector3(1.42, 0.72, -1.77), prop_mat)
	_box_bounds(dark_props, "DarkDesk_LegFR", Vector3(2.38, 0.00, -1.85), Vector3(2.46, 0.72, -1.77), prop_mat)
	_box_bounds(dark_props, "DarkDesk_LegBL", Vector3(1.34, 0.00, -2.53), Vector3(1.42, 0.72, -2.45), prop_mat)
	_box_bounds(dark_props, "DarkDesk_LegBR", Vector3(2.38, 0.00, -2.53), Vector3(2.46, 0.72, -2.45), prop_mat)
	var dd_par := _box_bounds(dark_props, "DarkParcel", Vector3(1.58, 0.80, -2.32), Vector3(2.06, 1.12, -1.96), crate_mat)
	dd_par.set_meta("whitebox_preserve", true)
	_box_bounds(dark_props, "DarkChair_Seat", Vector3(1.66, 0.42, -1.52), Vector3(2.14, 0.48, -1.04), prop_mat)
	_box_bounds(dark_props, "DarkChair_Back", Vector3(1.66, 0.48, -1.10), Vector3(2.14, 0.96, -1.04), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg1", Vector3(1.68, 0.00, -1.50), Vector3(1.74, 0.42, -1.44), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg2", Vector3(2.06, 0.00, -1.50), Vector3(2.12, 0.42, -1.44), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg3", Vector3(1.68, 0.00, -1.12), Vector3(1.74, 0.42, -1.06), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg4", Vector3(2.06, 0.00, -1.12), Vector3(2.12, 0.42, -1.06), prop_mat)

	# 2e2. Sealed Vent Grille Cover (bolted with 4 screws; stays sealed after wake-up until unscrewed with Screwdriver!)
	var pre_grille := Node3D.new()
	kit.put(dyn, pre_grille, "VentPreSleepGrille")
	var pg_plate := _box_bounds(pre_grille, "VentCover_Plate", Vector3(-3.04, 1.82, -0.43), Vector3(-3.01, 3.04, 0.43), heavy_steel_mat)
	pg_plate.set_meta("whitebox_preserve", true)
	for sy in [2.04, 2.34, 2.64, 2.90]:
		var sl := _box_bounds(pre_grille, "VentCover_Slat_%d" % int(sy * 100), Vector3(-3.01, sy, -0.41), Vector3(-2.98, sy + 0.05, 0.41), door_mat, false)
		sl.set_meta("whitebox_preserve", true)
	var screw_mat := _make_emissive_mat(Color(0.76, 0.68, 0.48), Color(0.95, 0.76, 0.36), 0.75)
	var screw_idx := 0
	for sc_pos in [
		Vector3(-2.99, 1.90, -0.36),
		Vector3(-2.99, 1.90, 0.36),
		Vector3(-2.99, 2.96, -0.36),
		Vector3(-2.99, 2.96, 0.36),
	]:
		screw_idx += 1
		var sc := _box_bounds(pre_grille, "VentScrew_%d" % screw_idx, sc_pos - Vector3(0.015, 0.025, 0.025), sc_pos + Vector3(0.015, 0.025, 0.025), screw_mat, false)
		sc.set_meta("whitebox_preserve", true)
	kit.interactable(pg_plate, "unscrew_vent_grille", "封闭通风口挡板（4处螺孔）", "Sealed Vent Grille", "用螺丝刀卸下螺孔", "Unscrew Vent Bolts", "unscrew_vent_grille", Vector3(0.35, -0.15, 0.0), "Interactable", Vector3(1.5, 2.0, 2.8))

	# Bedroom Pickupable Screwdriver (一字螺丝刀) tucked on east sideboard so player must explore bedroom post-wake
	var sd_root := Node3D.new()
	kit.put(dyn, sd_root, "PickupScrewdriver", Vector3(2.38, 0.76, -1.30))
	var sd_handle_mat := _make_emissive_mat(Color(0.82, 0.36, 0.16), Color(0.95, 0.52, 0.18), 0.95)
	var sd_shaft_mat := _make_matte_mat(Color(0.76, 0.80, 0.84), 0.25)
	var sd_handle := _box_bounds(sd_root, "Screwdriver_Handle", Vector3(-0.08, 0.01, -0.022), Vector3(0.04, 0.052, 0.022), sd_handle_mat, false)
	var sd_shaft := _box_bounds(sd_root, "Screwdriver_Shaft", Vector3(0.04, 0.022, -0.008), Vector3(0.20, 0.038, 0.008), sd_shaft_mat, false)
	sd_handle.set_meta("whitebox_preserve", true)
	sd_shaft.set_meta("whitebox_preserve", true)
	kit.interactable(sd_root, "pickup_screwdriver", "一字螺丝刀", "Flathead Screwdriver", "拾取螺丝刀", "Pick Up Screwdriver", "pickup_screwdriver", Vector3(0.0, 0.12, 0.0), "Interactable", Vector3(1.4, 1.8, 2.6))

	# 2f. Corridor Vent Back-Seal Wall (silently seals vent behind player after dropping in!)
	_box_bounds(dyn, "CorridorVentSealedWall", Vector3(-5.60, 1.80, -0.45), Vector3(-5.36, 3.12, 0.45), wall_mat)

	# 2f2. South Pit Return Security Gate (blocks Near South Return Archway until debris is dissolved / relay charged)
	var sp_gate := _box_bounds(dyn, "SouthPitReturnGate", Vector3(-7.58, 0.02, 1.64), Vector3(-6.02, 2.38, 1.80), heavy_steel_mat)
	sp_gate.set_meta("whitebox_preserve", true)

	# 2g. Corridor Movable Front Clutter (physically blocks both North corridor passage & WorkLightAnchor ray!)
	var mov_clutter := Node3D.new()
	kit.put(dyn, mov_clutter, "MovableClutter")
	var mc_base := _box_bounds(mov_clutter, "MovCrate_Bottom", Vector3(-7.58, 0.00, -1.68), Vector3(-6.92, 0.96, -0.54), crate_mat)
	var mc_top := _box_bounds(mov_clutter, "MovCrate_Top", Vector3(-7.52, 0.96, -1.58), Vector3(-6.98, 1.88, -0.64), wood_mat)
	var mc_side := _box_bounds(mov_clutter, "MovCrate_Side", Vector3(-6.92, 0.00, -1.42), Vector3(-6.62, 0.64, -0.72), crate_mat)
	# Keep upper crate on Layer 1 so player & interaction collision cannot bypass it (WorkLight raycast mask=all also hits Layer 1)
	if mc_top is StaticBody3D:
		(mc_top as StaticBody3D).collision_layer = 1
	for mc_n in [mc_base, mc_top, mc_side]:
		mc_n.set_meta("whitebox_preserve", true)
	kit.interactable(mc_base, "clear_clutter", "挡路木箱", "Blocking Crates", "推开木箱", "Push Crates Aside", "clear_clutter", Vector3(0.45, 0.55, 0.0), "Interactable")

	# 2h. Corridor Immovable Floor-to-Ceiling Debris Bulkhead (un-climbable; erased by Darkness Shift!)
	# Spans y in [0.00, 3.18] and z in [-1.84, +1.56] with a narrow peek slit (z in [-1.08, 0.32], y in [0.96, 1.76])
	# aligned with the real physical ray from WorkLightHead (-6.28, 2.18, -1.52) to BRIDGE_MIDPOINT (-9.80, 0.35, 0.0).
	var heavy_debris := Node3D.new()
	kit.put(dyn, heavy_debris, "HeavyDebrisWall")
	var hd_nodes := [
		_box_bounds(heavy_debris, "Debris_LeftBot", Vector3(-8.16, 0.00, -1.84), Vector3(-7.68, 1.48, -1.10), heavy_rubble_mat),
		_box_bounds(heavy_debris, "Debris_LeftTop", Vector3(-8.14, 1.48, -1.82), Vector3(-7.74, 3.18, -1.08), heavy_steel_mat),
		_box_bounds(heavy_debris, "Debris_RightBot", Vector3(-8.16, 0.00, 0.34), Vector3(-7.66, 1.56, 1.56), heavy_rubble_mat),
		_box_bounds(heavy_debris, "Debris_RightTop", Vector3(-8.14, 1.56, 0.32), Vector3(-7.74, 3.18, 1.54), heavy_steel_mat),
		_box_bounds(heavy_debris, "Debris_MidBot", Vector3(-8.12, 0.00, -1.10), Vector3(-7.72, 0.96, 0.34), heavy_steel_mat),
		_box_bounds(heavy_debris, "Debris_MidTop", Vector3(-8.14, 1.76, -1.08), Vector3(-7.72, 3.18, 0.32), heavy_rubble_mat),
		_box_bounds(heavy_debris, "Debris_SouthCrate", Vector3(-7.64, 0.00, 0.86), Vector3(-7.04, 0.76, 1.54), heavy_rubble_mat),
		_box_bounds(heavy_debris, "Debris_SouthBoxTop", Vector3(-7.58, 0.76, 0.94), Vector3(-7.12, 1.28, 1.46), heavy_steel_mat),
	]
	hd_nodes.append(_box_bounds(heavy_debris, "Debris_BeamTop", Vector3(-7.72, 1.76, -1.78), Vector3(-7.66, 1.90, 1.50), crate_mat, false))
	hd_nodes.append(_box_bounds(heavy_debris, "Debris_BeamMid", Vector3(-7.70, 0.86, -1.78), Vector3(-7.64, 0.96, 1.50), crate_mat, false))
	for hdn in hd_nodes:
		hdn.set_meta("whitebox_preserve", true)

	# 2i. UncertainAbyssBridge is built by CorridorQuantumBuilder

	# ── 3. Persistent Bedroom Props ──
	var props := kit.group("Props")

	# Lit-zone Bed (SW corner, inside bedside cliff-light pool)
	var bed_grp := Node3D.new()
	kit.put(props, bed_grp, "Bed")
	var bed_frame := _box_bounds(bed_grp, "Bed_Frame", Vector3(-2.78, 0.00, 1.75), Vector3(-0.70, 0.34, 2.85), prop_mat)
	_box_bounds(bed_grp, "Bed_Headboard", Vector3(-2.92, 0.00, 1.75), Vector3(-2.78, 1.08, 2.85), prop_mat)
	_box_bounds(bed_grp, "Bed_Mattress", Vector3(-2.76, 0.34, 1.77), Vector3(-0.72, 0.54, 2.83), floor_mat)
	_box_bounds(bed_grp, "Bed_Pillow", Vector3(-2.72, 0.54, 1.94), Vector3(-2.28, 0.66, 2.66), floor_mat)
	kit.interactable(bed_frame, "sleep_bed", "床", "Bed", "入睡", "Sleep", "sleep_bed", Vector3(0.0, 0.65, 0.0), "Interactable")

	# Lit-zone Nightstand + Bedside Lamp (zero suitcase/bag props in 1-1)
	_box_bounds(props, "Nightstand", Vector3(-0.58, 0.00, 2.25), Vector3(0.02, 0.62, 2.85), prop_mat)
	_box_bounds(props, "BedsideLamp_Base", Vector3(-0.38, 0.62, 2.45), Vector3(-0.18, 0.68, 2.65), door_mat, false)
	_box_bounds(props, "BedsideLamp_Stem", Vector3(-0.31, 0.68, 2.52), Vector3(-0.25, 0.94, 2.58), door_mat, false)
	var shade := _box_bounds(props, "BedsideLamp_Shade", Vector3(-0.42, 0.94, 2.41), Vector3(-0.14, 1.16, 2.69), _make_emissive_mat(Color(1.0, 0.90, 0.70), Color(1.0, 0.82, 0.48), 2.0), false)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.set_meta("whitebox_preserve", true)

	# Grounded bedroom climbing staircase to west vent (every step delta <= 0.48m):
	# Floor (0.00) -> pulled-out lower drawer (0.44) -> Dresser top (0.85) -> Trunk (1.33) -> Vent floor (1.80)
	var dresser := Node3D.new()
	kit.put(props, dresser, "WestDresser")
	var dr_b := _box_bounds(dresser, "Dresser_Body", Vector3(-2.98, 0.00, -0.52), Vector3(-2.02, 0.85, 0.52), wood_mat)
	dr_b.set_meta("whitebox_preserve", true)
	_box_bounds(dresser, "Dresser_Drawer1", Vector3(-2.02, 0.52, -0.44), Vector3(-1.96, 0.78, 0.44), prop_mat, false)
	var dr_step := _box_bounds(dresser, "Dresser_Drawer2", Vector3(-2.02, 0.04, -0.44), Vector3(-1.52, 0.44, 0.44), prop_mat, true)
	dr_step.set_meta("whitebox_preserve", true)
	_box_bounds(dresser, "Dresser_Drawer2_Handle", Vector3(-1.52, 0.22, -0.14), Vector3(-1.49, 0.28, 0.14), inter_mat, false)
	var dr_t := _box_bounds(dresser, "Dresser_Trunk", Vector3(-2.96, 0.85, -0.42), Vector3(-2.44, 1.33, 0.42), crate_mat)
	dr_t.set_meta("whitebox_preserve", true)

	# Wall Main-Light Switch (South inner wall east of bed foot, panoramic view of door/window/vent)
	var sw_grp := Node3D.new()
	kit.put(props, sw_grp, "MainSwitch")
	var sw_plate := _box_bounds(sw_grp, "SwitchPlate", Vector3(0.76, 1.14, 2.95), Vector3(0.94, 1.36, 3.00), inter_mat)
	_box_bounds(sw_grp, "SwitchToggle", Vector3(0.82, 1.21, 2.91), Vector3(0.88, 1.29, 2.95), door_mat, false)
	var sw_ind := _box_bounds(sw_grp, "SwitchIndicator", Vector3(0.82, 1.30, 2.925), Vector3(0.88, 1.35, 2.95), _make_emissive_mat(Color(0.28, 0.92, 0.52), Color(0.28, 0.92, 0.52), 1.4), false)
	sw_ind.set_meta("whitebox_preserve", true)
	kit.interactable(sw_plate, "main_switch", "主灯开关", "Light Switch", "开关灯", "Toggle Light", "toggle_main_light", Vector3(0.0, 0.05, -0.18), "Interactable")

	# ── 4. Fixture-Bound Non-Standard Cliff-Attenuation Lighting (见光必见灯) ──
	var lighting := kit.group("Lighting")

	# 4a. Bedroom Main Ceiling Lamp
	var ceil_fix := Node3D.new()
	kit.put(lighting, ceil_fix, "CeilingLampFixture")
	_box_bounds(ceil_fix, "CeilingLamp_Mount", Vector3(-0.24, 3.74, -0.24), Vector3(0.24, 3.80, 0.24), door_mat, false)
	var c_bulb := _box_bounds(ceil_fix, "CeilingLamp_Bulb", Vector3(-0.14, 3.62, -0.14), Vector3(0.14, 3.74, 0.14), _make_emissive_mat(Color(0.98, 0.96, 0.88), Color(0.98, 0.95, 0.84), 2.2), false)
	c_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c_bulb.set_meta("whitebox_preserve", true)

	var main_omni := OmniLight3D.new()
	main_omni.light_color = Color(0.96, 0.95, 0.90)
	main_omni.light_energy = 1.20
	main_omni.omni_range = 8.4
	main_omni.omni_attenuation = 0.14
	main_omni.shadow_enabled = true
	main_omni.shadow_blur = 1.8
	main_omni.shadow_normal_bias = 1.5
	main_omni.shadow_bias = 0.03
	kit.put(lighting, main_omni, "MainCeilingLight", Vector3(0.0, 3.52, 0.0))

	# 4b. Bedside Lamp Lights (physically inside BedsideLamp_Shade at (-0.28, 1.05, 2.55))
	var bed_omni := OmniLight3D.new()
	bed_omni.light_color = Color(1.0, 0.86, 0.62)
	bed_omni.light_energy = 0.72
	bed_omni.omni_range = 2.15
	bed_omni.omni_attenuation = 0.58
	bed_omni.shadow_enabled = true
	bed_omni.shadow_blur = 1.5
	bed_omni.shadow_normal_bias = 1.2
	kit.put(lighting, bed_omni, "BedsideOmniLight", Vector3(-0.28, 1.06, 2.55))

	var bed_spot := SpotLight3D.new()
	bed_spot.light_color = Color(1.0, 0.88, 0.68)
	bed_spot.light_energy = 0.90
	bed_spot.spot_range = 3.15
	bed_spot.spot_angle = 64.0
	bed_spot.spot_attenuation = 0.45
	bed_spot.spot_angle_attenuation = 0.45
	bed_spot.shadow_enabled = true
	bed_spot.shadow_blur = 1.5
	bed_spot.shadow_normal_bias = 1.2
	bed_spot.rotation_degrees = Vector3(-74.0, 24.0, 0.0)
	kit.put(lighting, bed_spot, "BedsideCliffSpot", Vector3(-0.28, 1.00, 2.55))

	# 4c. Bedroom South-Wall Switch Guide Halo
	var sw_guide := OmniLight3D.new()
	sw_guide.light_color = Color(1.0, 0.42, 0.18)
	sw_guide.light_energy = 0.04
	sw_guide.omni_range = 0.24
	sw_guide.omni_attenuation = 2.0
	sw_guide.shadow_enabled = false
	sw_guide.visible = false
	kit.put(lighting, sw_guide, "SwitchGuideLight", Vector3(0.85, 1.32, 2.84))

	# 4d. Entry Hallway Ceiling Fixture + Light
	var hall_fix := Node3D.new()
	kit.put(lighting, hall_fix, "HallwayLampFixture")
	_box_bounds(hall_fix, "HallLamp_Mount", Vector3(5.20, 3.74, -0.20), Vector3(5.60, 3.80, 0.20), door_mat, false)
	var h_bulb := _box_bounds(hall_fix, "HallLamp_Bulb", Vector3(5.28, 3.64, -0.12), Vector3(5.52, 3.74, 0.12), _make_emissive_mat(Color(0.88, 0.92, 0.98), Color(0.84, 0.90, 0.98), 2.0), false)
	h_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h_bulb.set_meta("whitebox_preserve", true)

	var hall_light := OmniLight3D.new()
	hall_light.light_color = Color(0.82, 0.88, 0.96)
	hall_light.light_energy = 1.15
	hall_light.omni_range = 5.4
	hall_light.omni_attenuation = 0.10
	hall_light.shadow_enabled = true
	hall_light.shadow_blur = 1.5
	kit.put(lighting, hall_light, "HallwayCliffLight", Vector3(5.40, 3.54, 0.0))

	# 4e. Exterior Night Well Moon Light (shadow-enabled, turned off in POST_WAKE)
	var well_light := OmniLight3D.new()
	well_light.light_color = Color(0.14, 0.22, 0.38)
	well_light.light_energy = 0.18
	well_light.omni_range = 5.2
	well_light.omni_attenuation = 0.15
	well_light.shadow_enabled = true
	kit.put(lighting, well_light, "NightWellMoonLight", Vector3(0.0, 3.20, -4.80))

	# 4f. Corridor Dim Blue-Green Ceiling Fixture + Light (NO light inside vent duct — light spills from corridor!)
	var corr_fix := Node3D.new()
	kit.put(lighting, corr_fix, "CorridorTealFixture")
	_box_bounds(corr_fix, "CorrLamp_Mount", Vector3(-6.95, 3.14, -0.32), Vector3(-6.55, 3.20, 0.32), door_mat, false)
	var ct_bulb := _box_bounds(corr_fix, "CorrLamp_Bulb", Vector3(-6.88, 3.04, -0.26), Vector3(-6.62, 3.14, 0.26), _make_emissive_mat(Color(0.28, 0.84, 0.86), Color(0.18, 0.78, 0.82), 2.2), false)
	ct_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ct_bulb.set_meta("whitebox_preserve", true)

	var corr_light := OmniLight3D.new()
	corr_light.light_color = Color(0.22, 0.78, 0.82)
	corr_light.light_energy = 0.85
	corr_light.omni_range = 7.4
	corr_light.omni_attenuation = 0.18 # Cliff falloff: dim eerie teal glow spilling into vent mouth
	corr_light.shadow_enabled = true
	corr_light.shadow_blur = 1.6
	corr_light.shadow_normal_bias = 1.2
	kit.put(lighting, corr_light, "CorridorTealLight", Vector3(-6.75, 2.94, 0.0))

	# Corridor-origin cyan-teal spill spotlight aimed East (+X) through vent duct onto bedroom west wall & dresser steps
	var vent_spill := SpotLight3D.new()
	vent_spill.light_color = Color(0.18, 0.82, 0.84)
	vent_spill.light_energy = 1.65
	vent_spill.spot_range = 10.5
	vent_spill.spot_angle = 38.0
	vent_spill.spot_attenuation = 0.58
	vent_spill.shadow_enabled = true
	vent_spill.rotation_degrees = Vector3(-14.5, -90.0, 0.0)
	kit.put(lighting, vent_spill, "CorridorVentSpillSpot", Vector3(-6.20, 2.65, 0.0))

	# 4g. Corridor Switch Guide Halo (visible when corridor light is OFF)
	var csw_guide := OmniLight3D.new()
	csw_guide.light_color = Color(0.24, 0.88, 0.86)
	csw_guide.light_energy = 0.28
	csw_guide.omni_range = 0.65
	csw_guide.omni_attenuation = 0.6
	csw_guide.shadow_enabled = false
	csw_guide.visible = false
	kit.put(lighting, csw_guide, "CorridorSwitchGuideLight", Vector3(-7.32, 1.32, -1.70))

	# 4h. Far-Side Corridor Exit Fixture + Subtle Teal Beacon Light
	var exit_fix := Node3D.new()
	kit.put(lighting, exit_fix, "CorridorExitFixture")
	_box_bounds(exit_fix, "ExitLamp_Mount", Vector3(-13.80, 3.14, -0.24), Vector3(-13.40, 3.20, 0.24), door_mat, false)
	var ex_bulb := _box_bounds(exit_fix, "ExitLamp_Bulb", Vector3(-13.72, 3.04, -0.18), Vector3(-13.48, 3.14, 0.18), _make_emissive_mat(Color(0.26, 0.88, 0.84), Color(0.18, 0.82, 0.78), 2.0), false)
	ex_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ex_bulb.set_meta("whitebox_preserve", true)

	var exit_light := OmniLight3D.new()
	exit_light.light_color = Color(0.20, 0.80, 0.78)
	exit_light.light_energy = 0.72
	exit_light.omni_range = 4.6
	exit_light.omni_attenuation = 0.16
	exit_light.shadow_enabled = true
	exit_light.shadow_blur = 1.5
	exit_light.shadow_bias = 0.14
	exit_light.shadow_normal_bias = 2.8
	kit.put(lighting, exit_light, "CorridorExitLight", Vector3(-13.60, 2.94, 0.0))

	# Subtle downward teal rim-light under the chasm to reveal the broken concrete drop-off into pure black void
	var abyss_rim := OmniLight3D.new()
	abyss_rim.light_color = Color(0.14, 0.54, 0.60)
	abyss_rim.light_energy = 0.92
	abyss_rim.omni_range = 8.2
	abyss_rim.omni_attenuation = 1.15
	abyss_rim.shadow_enabled = false
	kit.put(lighting, abyss_rim, "CorridorAbyssRimLight", Vector3(-9.80, -1.10, 0.0))

	# ── 4b. Local Environment Volumes (UE/Unity PostProcessVolume style) ──
	var env_vols := kit.group("EnvironmentVolumes")

	var vol_hall := LocalEnvVol.new()
	vol_hall.priority = 5
	vol_hall.box_size = Vector3(4.6, 4.0, 4.0)
	vol_hall.blend_distance = 0.65
	vol_hall.ambient_light_color = Color(0.18, 0.21, 0.26)
	vol_hall.ambient_light_energy = 0.10
	vol_hall.background_color = Color(0.02, 0.025, 0.035)
	vol_hall.tonemap_exposure = 0.96
	vol_hall.fog_enabled = false
	vol_hall.whitebox_fresnel_strength = 0.05
	kit.put(env_vols, vol_hall, "EnvVol_Hallway", Vector3(5.40, 1.90, 0.0))

	var vol_room_lit := LocalEnvVol.new()
	vol_room_lit.priority = 10
	vol_room_lit.box_size = Vector3(6.2, 4.0, 6.2)
	vol_room_lit.blend_distance = 0.55
	vol_room_lit.blend_speed = 8.0
	vol_room_lit.ambient_light_color = Color(0.68, 0.70, 0.72)
	vol_room_lit.ambient_light_energy = 0.26
	vol_room_lit.background_color = Color(0.012, 0.013, 0.016)
	vol_room_lit.tonemap_exposure = 0.92
	vol_room_lit.fog_enabled = false
	vol_room_lit.whitebox_fresnel_strength = 0.04
	kit.put(env_vols, vol_room_lit, "EnvVol_RoomLit", Vector3(0.0, 1.90, 0.0))

	var vol_room_dark := LocalEnvVol.new()
	vol_room_dark.active = false
	vol_room_dark.priority = 20
	vol_room_dark.box_size = Vector3(6.2, 4.0, 6.2)
	vol_room_dark.blend_distance = 0.45
	vol_room_dark.blend_speed = 12.0
	vol_room_dark.ambient_light_color = Color(0.14, 0.16, 0.22)
	vol_room_dark.ambient_light_energy = 0.22
	vol_room_dark.background_color = Color(0.01, 0.012, 0.018)
	vol_room_dark.tonemap_exposure = 0.82
	vol_room_dark.fog_enabled = true
	vol_room_dark.fog_light_color = Color(0.0, 0.0, 0.0)
	vol_room_dark.fog_light_energy = 0.0
	vol_room_dark.fog_density = 0.055
	vol_room_dark.whitebox_fresnel_strength = 0.0
	kit.put(env_vols, vol_room_dark, "EnvVol_RoomDark", Vector3(0.0, 1.90, 0.0))

	var vol_corr_teal := LocalEnvVol.new()
	vol_corr_teal.priority = 14
	vol_corr_teal.box_size = Vector3(10.4, 4.8, 4.4)
	vol_corr_teal.blend_distance = 1.10
	vol_corr_teal.blend_speed = 4.5
	vol_corr_teal.ambient_light_color = Color(0.20, 0.48, 0.54)
	vol_corr_teal.ambient_light_energy = 0.16
	# Deep slate-blue / dark-blue fog (#080D14) so aerial black filaments form clear silhouettes
	vol_corr_teal.background_color = Color(0.031, 0.051, 0.078)
	vol_corr_teal.tonemap_exposure = 0.92
	vol_corr_teal.fog_enabled = true
	vol_corr_teal.fog_light_color = Color(0.045, 0.082, 0.118)
	vol_corr_teal.fog_light_energy = 0.55
	vol_corr_teal.fog_density = 0.032
	vol_corr_teal.whitebox_fresnel_strength = 0.02
	kit.put(env_vols, vol_corr_teal, "EnvVol_CorridorTeal", Vector3(-10.20, 1.60, 0.0))

	var vol_corr_dark := LocalEnvVol.new()
	vol_corr_dark.active = false
	vol_corr_dark.priority = 24
	vol_corr_dark.box_size = Vector3(10.4, 4.8, 4.4)
	vol_corr_dark.blend_distance = 0.75
	vol_corr_dark.blend_speed = 8.0
	vol_corr_dark.ambient_light_color = Color(0.06, 0.10, 0.14)
	vol_corr_dark.ambient_light_energy = 0.12
	vol_corr_dark.background_color = Color(0.012, 0.020, 0.032)
	vol_corr_dark.tonemap_exposure = 0.80
	vol_corr_dark.fog_enabled = true
	vol_corr_dark.fog_light_color = Color(0.012, 0.020, 0.032)
	vol_corr_dark.fog_light_energy = 0.15
	vol_corr_dark.fog_density = 0.060
	vol_corr_dark.whitebox_fresnel_strength = 0.0
	kit.put(env_vols, vol_corr_dark, "EnvVol_CorridorDark", Vector3(-10.20, 1.60, 0.0))

	# Dedicated ExitRevealAlcove volume so stepping through ExitDoor never snaps back to default WorldEnvironment
	var vol_alcove := LocalEnvVol.new()
	vol_alcove.priority = 15
	vol_alcove.box_size = Vector3(8.4, 4.4, 6.4)
	vol_alcove.blend_distance = 1.15
	vol_alcove.blend_speed = 4.5
	vol_alcove.ambient_light_color = Color(0.24, 0.44, 0.62)
	vol_alcove.ambient_light_energy = 0.18
	vol_alcove.background_color = Color(0.031, 0.051, 0.078)
	vol_alcove.tonemap_exposure = 0.94
	vol_alcove.fog_enabled = true
	vol_alcove.fog_light_color = Color(0.045, 0.086, 0.132)
	vol_alcove.fog_light_energy = 0.50
	vol_alcove.fog_density = 0.028
	vol_alcove.whitebox_fresnel_strength = 0.02
	kit.put(env_vols, vol_alcove, "EnvVol_ExitAlcove", Vector3(-18.80, 1.70, 0.0))

	# ── 5. Native ShoulderPlayer3D (Zero node rotation; yaw set via spawn_at) ──
	var player := PlayerScript.new()
	player.hero_id = "whitebox"
	player.allow_lamp_toggle = false
	player.allow_crouch = true
	player.allow_controller_actions = true
	kit.put(scene, player, "Player", Vector3(5.80, 0.02, 0.0))

	# ── 5b. Modular V2 Sub-Builders (Abyss Vista, Quantum Corridor, Bedroom Vent, Bedroom Props) ──
	var helpers: Dictionary = {
		"add_box": Callable(self, "_box_bounds"),
		"make_mat": Callable(self, "_make_matte_mat"),
		"make_emissive_mat": Callable(self, "_make_emissive_mat"),
		"kit": kit,
		"scene": scene,
		"interactable": Callable(kit, "interactable"),
	}
	for builder_path in [
		"res://levels/whitebox/1-1/builders/AbyssVistaBuilder.gd",
		"res://levels/whitebox/1-1/builders/CorridorQuantumBuilder.gd",
		"res://levels/whitebox/1-1/builders/CorridorVerticalLoopsBuilder.gd",
		"res://levels/whitebox/1-1/builders/BedroomVentBuilder.gd",
		"res://levels/whitebox/1-1/builders/BedroomPropsBuilder.gd",
	]:
		_invoke_builder(builder_path, scene, helpers)

	# Ensure every node added by sub-builders is owned by `scene` for PackedScene serialization
	for child in scene.get_children():
		_set_owner_recursive(child, scene)

	# ── 6. Automated Coplanar Overlap Audit Across ALL 4 States ──
	var v1 := _audit_no_same_normal_coplanar_overlap("PRE_SLEEP", ["DoorSealedWall", "WindowSealedWall", "CorridorVentSealedWall", "UncertainAbyssBridge", "VentDroppedGrille", "Player"])
	var v2 := _audit_no_same_normal_coplanar_overlap("POST_WAKE", ["VentPreSleepGrille", "DoorOpenableGroup", "WindowOpenableGroup", "DarkZoneProps", "DarkExtraProps", "CorridorVentSealedWall", "UncertainAbyssBridge", "Player"])
	var v3 := _audit_no_same_normal_coplanar_overlap("CORRIDOR_SEALED", ["VentPreSleepGrille", "DoorOpenableGroup", "WindowOpenableGroup", "DarkZoneProps", "DarkExtraProps", "UncertainAbyssBridge", "Player"])
	var v4 := _audit_no_same_normal_coplanar_overlap("CORRIDOR_SHIFTED", ["VentPreSleepGrille", "DoorOpenableGroup", "WindowOpenableGroup", "DarkZoneProps", "DarkExtraProps", "HeavyDebrisWall", "Player"])
	assert(v1 == 0 and v2 == 0 and v3 == 0 and v4 == 0, "Coplanar overlap audit failed! v1=%d v2=%d v3=%d v4=%d" % [v1, v2, v3, v4])

	# ── 7. Automated Bag/Suitcase/Pouch Blacklist Audit (Zero-Bag Invariant for 1-1) ──
	var bag_violations := _audit_no_bag_nodes(scene)
	assert(bag_violations.is_empty(), "BAG_BLACKLIST_VIOLATION: forbidden nodes found in 1-1: %s" % ", ".join(bag_violations))
	print("BAG_BLACKLIST_AUDIT: PASS (0 forbidden nodes matching bag|briefcase|satchel|suitcase|pouch)")

	var ps := PackedScene.new()
	var err := ps.pack(scene)
	assert(err == OK, "pack failed: %d" % err)
	err = ResourceSaver.save(ps, OUT_PATH)
	assert(err == OK, "save failed: %d" % err)
	print("saved %s (%d nodes): OK" % [OUT_PATH, _count_nodes(scene)])
	scene.free()


func _audit_no_bag_nodes(root_node: Node) -> Array[String]:
	var regex := RegEx.new()
	regex.compile("(?i)(bag|briefcase|satchel|suitcase|pouch)")
	var hits: Array[String] = []
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if regex.search(String(cur.name)) != null:
			var rel := str(root_node.get_path_to(cur))
			print("BAG_BLACKLIST_HIT: %s" % rel)
			hits.append(rel)
		for child in cur.get_children():
			stack.append(child)
	return hits


func _set_owner_recursive(node: Node, own: Node) -> void:
	node.owner = own
	for c in node.get_children():
		_set_owner_recursive(c, own)


func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n

func _invoke_builder(script_path: String, root_node: Node3D, helpers: Dictionary) -> void:
	if not ResourceLoader.exists(script_path):
		push_warning("Builder script not found: %s" % script_path)
		return
	var builder_script := load(script_path) as GDScript
	if builder_script == null:
		push_warning("Failed to load builder script: %s" % script_path)
		return
	var is_static := false
	for m in builder_script.get_script_method_list():
		if str(m.get("name", "")) == "build":
			is_static = (int(m.get("flags", 0)) & METHOD_FLAG_STATIC) != 0
			break
	if is_static:
		builder_script.call("build", root_node, helpers)
	else:
		var inst = builder_script.new()
		if inst != null and inst.has_method("build"):
			inst.call("build", root_node, helpers)
		if inst is Object and not (inst is RefCounted):
			inst.free()

