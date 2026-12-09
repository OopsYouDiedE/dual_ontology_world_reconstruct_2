extends SceneTree
## Builds `levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn`:
##   - Watertight, non-clipping whitebox geometry (hallway, guest room, night window well,
##     sealed overhead vent duct, and exit room) built strictly from disjoint AABB spans.
##   - Automated zero same-normal coplanar face overlap audit runs for both PRE_SLEEP and POST_WAKE
##     states before saving the packed scene.
##   - Non-standard cliff/flat-top light attenuation (`omni_attenuation = 0.08..0.10`,
##     `spot_attenuation = 0.06`, `spot_angle_attenuation = 0.06`) for crisp light-pool boundaries.
##
## Run:
##   Godot --headless --path . -s levels/sandbox/test_wake_light_anchor/build_wake_light_anchor_testbed.gd

const OUT := "res://levels/sandbox/test_wake_light_anchor/test_wake_light_anchor.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/test_wake_light_anchor/WakeLightAnchorTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const WhiteboxRender := preload("res://framework/rendering/WhiteboxRenderSystem.gd")
const LocalEnvVol := preload("res://framework/rendering/LocalEnvironmentVolume3D.gd")

const WALL_H := 3.80
const EPS_PLANE := 0.002
const EPS_AREA := 0.0005

var scene: Node3D
var kit: Kit


func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()


func _box_bounds(parent: Node, node_name: String, bmin: Vector3, bmax: Vector3, mat: Material, with_collision := true) -> Node3D:
	var sz := bmax - bmin
	assert(sz.x > 0.0005 and sz.y > 0.0005 and sz.z > 0.0005, "Invalid box bounds for %s" % node_name)
	var center := (bmin + bmax) * 0.5
	if with_collision:
		return kit.solid_box(parent, node_name, sz, center, mat)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	kit.put(parent, mi, node_name, center)
	return mi


func _make_emissive_mat(albedo: Color, em: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.45
	m.emission_enabled = true
	m.emission = em
	m.emission_energy_multiplier = energy
	return m


func _make_glass_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.18, 0.24, 0.32, 0.34)
	m.roughness = 0.12
	m.metallic = 0.1
	return m


func _collect_active_box_aabbs(node: Node, hidden_roots: Array, out_boxes: Array) -> void:
	if node in hidden_roots:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is BoxMesh:
			var bm := mi.mesh as BoxMesh
			var xf := _world_transform_in_scene(mi)
			var half := bm.size * 0.5
			var corners := [
				Vector3(-half.x, -half.y, -half.z), Vector3(half.x, -half.y, -half.z),
				Vector3(-half.x, half.y, -half.z), Vector3(half.x, half.y, -half.z),
				Vector3(-half.x, -half.y, half.z), Vector3(half.x, -half.y, half.z),
				Vector3(-half.x, half.y, half.z), Vector3(half.x, half.y, half.z),
			]
			var bmin := Vector3(INF, INF, INF)
			var bmax := Vector3(-INF, -INF, -INF)
			for c in corners:
				var w: Vector3 = xf * c
				bmin = Vector3(minf(bmin.x, w.x), minf(bmin.y, w.y), minf(bmin.z, w.z))
				bmax = Vector3(maxf(bmax.x, w.x), maxf(bmax.y, w.y), maxf(bmax.z, w.z))
			out_boxes.append({"name": str(scene.get_path_to(mi)), "min": bmin, "max": bmax})
	for c in node.get_children():
		_collect_active_box_aabbs(c, hidden_roots, out_boxes)


func _world_transform_in_scene(n: Node3D) -> Transform3D:
	var chain: Array[Node3D] = []
	var cur: Node = n
	while cur != null and cur != scene:
		if cur is Node3D:
			chain.append(cur as Node3D)
		cur = cur.get_parent()
	var xf := Transform3D.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		xf = xf * chain[i].transform
	return xf


func _overlap_1d(a0: float, a1: float, b0: float, b1: float) -> float:
	return maxf(0.0, minf(a1, b1) - maxf(a0, b0))


func _audit_coplanar_same_normal(state_name: String, hidden_roots: Array) -> int:
	var boxes: Array = []
	_collect_active_box_aabbs(scene, hidden_roots, boxes)
	var violations := 0
	for i in range(boxes.size()):
		var a: Dictionary = boxes[i]
		var amin: Vector3 = a["min"]
		var amax: Vector3 = a["max"]
		for j in range(i + 1, boxes.size()):
			var b: Dictionary = boxes[j]
			var bmin: Vector3 = b["min"]
			var bmax: Vector3 = b["max"]
			# Check all 6 same-normal face pairs: -X, +X, -Y, +Y, -Z, +Z
			var checks := [
				["-X", amin.x, bmin.x, _overlap_1d(amin.y, amax.y, bmin.y, bmax.y) * _overlap_1d(amin.z, amax.z, bmin.z, bmax.z)],
				["+X", amax.x, bmax.x, _overlap_1d(amin.y, amax.y, bmin.y, bmax.y) * _overlap_1d(amin.z, amax.z, bmin.z, bmax.z)],
				["-Y", amin.y, bmin.y, _overlap_1d(amin.x, amax.x, bmin.x, bmax.x) * _overlap_1d(amin.z, amax.z, bmin.z, bmax.z)],
				["+Y", amax.y, bmax.y, _overlap_1d(amin.x, amax.x, bmin.x, bmax.x) * _overlap_1d(amin.z, amax.z, bmin.z, bmax.z)],
				["-Z", amin.z, bmin.z, _overlap_1d(amin.x, amax.x, bmin.x, bmax.x) * _overlap_1d(amin.y, amax.y, bmin.y, bmax.y)],
				["+Z", amax.z, bmax.z, _overlap_1d(amin.x, amax.x, bmin.x, bmax.x) * _overlap_1d(amin.y, amax.y, bmin.y, bmax.y)],
			]
			for chk in checks:
				if absf(float(chk[1]) - float(chk[2])) < EPS_PLANE and float(chk[3]) > EPS_AREA:
					violations += 1
					push_error("[%s] COPLANAR SAME-NORMAL (%s) OVERLAP: %s <-> %s (area=%.4f)" % [
						state_name, str(chk[0]), str(a["name"]), str(b["name"]), float(chk[3])
					])
	print("COPLANAR_AUDIT [%s]: boxes=%d violations=%d" % [state_name, boxes.size(), violations])
	return violations


func build() -> void:
	scene = Structure.new()
	scene.name = "WakeLightAnchorTestbed"
	scene.template_id = "test_wake_light_anchor"
	scene.room_label = "Opening Light Anchor Whitebox Testbed"
	scene.lot_size = 24
	kit = Kit.new(scene, WALL_H)

	# ── Level Controller & Pitch-Dark Interior Environment (so lights define reality) ──
	var level := LevelScript.new()
	level.set_meta("disable_whitebox_studio_lights", true)
	kit.put(scene, level, "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color(0.015, 0.018, 0.025)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color(0.08, 0.10, 0.14)
	we.ambient_light_energy = 0.03
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(level, env, "WorldEnvironment")

	var floor_mat: Material = WhiteboxRender.get_material("floor")
	var wall_mat: Material = WhiteboxRender.get_material("wall")
	var ceil_mat: Material = WhiteboxRender.get_material("ceiling")
	var door_mat: Material = WhiteboxRender.get_material("door")
	var inter_mat: Material = WhiteboxRender.get_material("interactable")
	var prop_mat: Material = WhiteboxRender.get_material("prop")

	# ── 1. Watertight Static Architecture (Zero Coplanar Overlap) ──
	var arch := kit.group("Architecture")

	# Floors (y in [-0.20, 0.00], disjoint X spans)
	_box_bounds(arch, "Floor_Room", Vector3(-3.00, -0.20, -3.00), Vector3(3.00, 0.00, 3.00), floor_mat)
	_box_bounds(arch, "Floor_DoorThreshold", Vector3(3.00, -0.20, -0.65), Vector3(3.24, 0.00, 0.65), floor_mat)
	_box_bounds(arch, "Floor_Hallway", Vector3(3.24, -0.20, -1.80), Vector3(7.60, 0.00, 1.80), floor_mat)
	_box_bounds(arch, "Floor_ExitRoom", Vector3(-9.60, -0.20, -2.40), Vector3(-5.60, 0.00, 2.40), floor_mat)

	# Ceilings (y in [3.80, 4.00], disjoint X spans)
	_box_bounds(arch, "Ceil_Room", Vector3(-3.24, 3.80, -3.24), Vector3(3.24, 4.00, 3.24), ceil_mat)
	_box_bounds(arch, "Ceil_Hallway", Vector3(3.24, 3.80, -2.04), Vector3(7.84, 4.00, 2.04), ceil_mat)
	_box_bounds(arch, "Ceil_ExitRoom", Vector3(-9.84, 3.80, -2.64), Vector3(-5.36, 4.00, 2.64), ceil_mat)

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

	# Guest Room West Wall (vent opening: z in [-0.60, 0.60], y in [1.80, 3.20])
	_box_bounds(arch, "Wall_Room_West_N", Vector3(-3.24, 0.00, -3.00), Vector3(-3.00, 3.80, -0.60), wall_mat)
	_box_bounds(arch, "Wall_Room_West_S", Vector3(-3.24, 0.00, 0.60), Vector3(-3.00, 3.80, 3.00), wall_mat)
	_box_bounds(arch, "Wall_Room_West_Bot", Vector3(-3.24, 0.00, -0.60), Vector3(-3.00, 1.80, 0.60), wall_mat)
	_box_bounds(arch, "Wall_Room_West_Top", Vector3(-3.24, 3.20, -0.60), Vector3(-3.00, 3.80, 0.60), wall_mat)

	# Entry Hallway Enclosure (x in [3.24, 7.60], z in [-1.80, 1.80])
	_box_bounds(arch, "Wall_Hall_North", Vector3(3.24, 0.00, -2.04), Vector3(7.84, 3.80, -1.80), wall_mat)
	_box_bounds(arch, "Wall_Hall_South", Vector3(3.24, 0.00, 1.80), Vector3(7.84, 3.80, 2.04), wall_mat)
	_box_bounds(arch, "Wall_Hall_East", Vector3(7.60, 0.00, -1.80), Vector3(7.84, 3.80, 1.80), wall_mat)

	# Sealed Exterior Night Well outside North Window (prevents any skybox/void clipping)
	var night_well := kit.group("NightWindowWell")
	_box_bounds(night_well, "NightWell_Floor", Vector3(-3.24, -0.20, -7.24), Vector3(3.24, 0.00, -3.24), floor_mat, false)
	_box_bounds(night_well, "NightWell_Ceil", Vector3(-3.24, 3.80, -7.24), Vector3(3.24, 4.00, -3.24), ceil_mat, false)
	_box_bounds(night_well, "NightWell_North", Vector3(-3.24, 0.00, -7.48), Vector3(3.24, 3.80, -7.24), wall_mat, false)
	_box_bounds(night_well, "NightWell_West", Vector3(-3.48, 0.00, -7.24), Vector3(-3.24, 3.80, -3.24), wall_mat, false)
	_box_bounds(night_well, "NightWell_East", Vector3(3.24, 0.00, -7.24), Vector3(3.48, 3.80, -3.24), wall_mat, false)
	_box_bounds(night_well, "NightSilhouette_Left", Vector3(-2.60, 0.00, -6.50), Vector3(-0.90, 3.40, -5.20), prop_mat, false)
	_box_bounds(night_well, "NightSilhouette_Right", Vector3(0.75, 0.00, -6.80), Vector3(2.50, 3.10, -5.40), prop_mat, false)

	# Sealed Overhead Vent Duct (x in [-5.36, -3.24], inner z in [-0.60, 0.60], inner y in [1.80, 3.20])
	var vent := kit.group("VentDuct")
	_box_bounds(vent, "Vent_Floor", Vector3(-5.36, 1.64, -0.60), Vector3(-3.24, 1.80, 0.60), door_mat)
	_box_bounds(vent, "Vent_Ceil", Vector3(-5.36, 3.20, -0.60), Vector3(-3.24, 3.36, 0.60), ceil_mat)
	_box_bounds(vent, "Vent_North", Vector3(-5.36, 1.64, -0.76), Vector3(-3.24, 3.36, -0.60), wall_mat)
	_box_bounds(vent, "Vent_South", Vector3(-5.36, 1.64, 0.60), Vector3(-3.24, 3.36, 0.76), wall_mat)
	# Interior mantle ledge in front of vent (top y=1.80, headroom 2.00m > 1.76m)
	_box_bounds(vent, "Vent_Ledge_Inside", Vector3(-3.00, 1.64, -0.60), Vector3(-2.25, 1.80, 0.60), door_mat)
	_box_bounds(vent, "Vent_Bracket_N", Vector3(-3.00, 1.24, -0.58), Vector3(-2.32, 1.64, -0.50), door_mat, false)
	_box_bounds(vent, "Vent_Bracket_S", Vector3(-3.00, 1.24, 0.50), Vector3(-2.32, 1.64, 0.58), door_mat, false)
	# Broken/open upper vent grille slat (keeps y in [1.80, 3.06] = 1.26m clear for crouch)
	_box_bounds(vent, "Vent_Grille_TopSlat", Vector3(-3.16, 3.08, -0.58), Vector3(-3.08, 3.15, 0.58), door_mat, false)

	# Adjacent Exit Room Enclosure (x in [-9.60, -5.60], z in [-2.40, 2.40])
	var exit_arch := kit.group("ExitRoom")
	_box_bounds(exit_arch, "Wall_Exit_East_N", Vector3(-5.60, 0.00, -2.40), Vector3(-5.36, 3.80, -0.60), wall_mat)
	_box_bounds(exit_arch, "Wall_Exit_East_S", Vector3(-5.60, 0.00, 0.60), Vector3(-5.36, 3.80, 2.40), wall_mat)
	_box_bounds(exit_arch, "Wall_Exit_East_Bot", Vector3(-5.60, 0.00, -0.60), Vector3(-5.36, 1.80, 0.60), wall_mat)
	_box_bounds(exit_arch, "Wall_Exit_East_Top", Vector3(-5.60, 3.20, -0.60), Vector3(-5.36, 3.80, 0.60), wall_mat)
	_box_bounds(exit_arch, "Wall_Exit_North", Vector3(-9.84, 0.00, -2.64), Vector3(-5.36, 3.80, -2.40), wall_mat)
	_box_bounds(exit_arch, "Wall_Exit_South", Vector3(-9.84, 0.00, 2.40), Vector3(-5.36, 3.80, 2.64), wall_mat)
	_box_bounds(exit_arch, "Wall_Exit_West", Vector3(-9.84, 0.00, -2.40), Vector3(-9.60, 3.80, 2.40), wall_mat)
	# Step-down landing crate below vent exit
	_box_bounds(exit_arch, "ExitLandingCrate", Vector3(-6.60, 0.00, -0.65), Vector3(-5.64, 0.90, 0.65), door_mat)

	# ── 2. Dynamic State Nodes (Swapped cleanly on wake, zero overlap in either state) ──
	var dyn := kit.group("DynamicState")

	# 2a. Openable Door Group (PRE_SLEEP only)
	var door_grp := Node3D.new()
	kit.put(dyn, door_grp, "DoorOpenableGroup")
	_box_bounds(door_grp, "DoorFrame_Top", Vector3(3.04, 2.22, -0.65), Vector3(3.20, 2.30, 0.65), door_mat)
	_box_bounds(door_grp, "DoorFrame_N", Vector3(3.04, 0.00, -0.65), Vector3(3.20, 2.22, -0.57), door_mat)
	_box_bounds(door_grp, "DoorFrame_S", Vector3(3.04, 0.00, 0.57), Vector3(3.20, 2.22, 0.65), door_mat)

	# Light-blocking door stops on hallway side of frame (disjoint from frame & leaf)
	_box_bounds(door_grp, "DoorStop_N", Vector3(3.165, 0.004, -0.57), Vector3(3.195, 2.216, -0.545), door_mat, false)
	_box_bounds(door_grp, "DoorStop_S", Vector3(3.165, 0.004, 0.545), Vector3(3.195, 2.216, 0.57), door_mat, false)
	_box_bounds(door_grp, "DoorStop_Top", Vector3(3.165, 2.195, -0.545), Vector3(3.195, 2.22, 0.545), door_mat, false)

	var door_hinge := Node3D.new()
	kit.put(door_grp, door_hinge, "DoorHinge", Vector3(3.08, 0.00, -0.568))
	var door_leaf := _box_bounds(door_hinge, "DoorLeaf", Vector3(0.00, 0.004, 0.00), Vector3(0.08, 2.216, 1.136), door_mat)
	_box_bounds(door_hinge, "DoorHandle_Hall", Vector3(0.08, 0.98, 0.94), Vector3(0.14, 1.04, 1.06), inter_mat, false)
	_box_bounds(door_hinge, "DoorHandle_Room", Vector3(-0.06, 0.98, 0.94), Vector3(0.00, 1.04, 1.06), inter_mat, false)
	kit.interactable(door_leaf, "room_door", "房门", "Room Door", "推门", "Open / Close", "toggle_door", Vector3(0.0, 0.05, 0.35), "Interactable")

	# 2b. Sealed Door Wall (POST_WAKE only, exact flush fit into opening)
	var door_sealed := _box_bounds(dyn, "DoorSealedWall", Vector3(3.00, 0.00, -0.65), Vector3(3.24, 2.30, 0.65), wall_mat)

	# 2c. Openable Window Group (PRE_SLEEP only)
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

	# 2d. Sealed Window Wall (POST_WAKE only, exact flush fit into opening)
	var win_sealed := _box_bounds(dyn, "WindowSealedWall", Vector3(-1.10, 0.95, -3.24), Vector3(1.10, 2.55, -3.00), wall_mat)

	# 2e. Dark-Corner Control Props (PRE_SLEEP only, vanishes with door/window because outside bedside light pool)
	var dark_props := Node3D.new()
	kit.put(dyn, dark_props, "DarkZoneProps")
	_box_bounds(dark_props, "DarkDesk_Top", Vector3(1.30, 0.72, -2.55), Vector3(2.50, 0.80, -1.75), prop_mat)
	_box_bounds(dark_props, "DarkDesk_LegFL", Vector3(1.34, 0.00, -1.85), Vector3(1.42, 0.72, -1.77), prop_mat)
	_box_bounds(dark_props, "DarkDesk_LegFR", Vector3(2.38, 0.00, -1.85), Vector3(2.46, 0.72, -1.77), prop_mat)
	_box_bounds(dark_props, "DarkDesk_LegBL", Vector3(1.34, 0.00, -2.53), Vector3(1.42, 0.72, -2.45), prop_mat)
	_box_bounds(dark_props, "DarkDesk_LegBR", Vector3(2.38, 0.00, -2.53), Vector3(2.46, 0.72, -2.45), prop_mat)
	_box_bounds(dark_props, "DarkParcel", Vector3(1.58, 0.80, -2.32), Vector3(2.06, 1.12, -1.96), inter_mat)
	_box_bounds(dark_props, "DarkChair_Seat", Vector3(1.66, 0.42, -1.52), Vector3(2.14, 0.48, -1.04), prop_mat)
	_box_bounds(dark_props, "DarkChair_Back", Vector3(1.66, 0.48, -1.10), Vector3(2.14, 0.96, -1.04), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg1", Vector3(1.68, 0.00, -1.50), Vector3(1.74, 0.42, -1.44), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg2", Vector3(2.06, 0.00, -1.50), Vector3(2.12, 0.42, -1.44), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg3", Vector3(1.68, 0.00, -1.12), Vector3(1.74, 0.42, -1.06), prop_mat)
	_box_bounds(dark_props, "DarkChair_Leg4", Vector3(2.06, 0.00, -1.12), Vector3(2.12, 0.42, -1.06), prop_mat)

	# ── 3. Persistent Room Props (Lit-Zone Bed/Luggage + Climb Cabinet + Wall Switch) ──
	var props := kit.group("Props")

	# Lit-zone Bed (SW corner, inside bedside cliff-light pool)
	var bed_grp := Node3D.new()
	kit.put(props, bed_grp, "Bed")
	var bed_frame := _box_bounds(bed_grp, "Bed_Frame", Vector3(-2.78, 0.00, 1.75), Vector3(-0.70, 0.34, 2.85), prop_mat)
	_box_bounds(bed_grp, "Bed_Headboard", Vector3(-2.92, 0.00, 1.75), Vector3(-2.78, 1.08, 2.85), prop_mat)
	_box_bounds(bed_grp, "Bed_Mattress", Vector3(-2.76, 0.34, 1.77), Vector3(-0.72, 0.54, 2.83), floor_mat)
	_box_bounds(bed_grp, "Bed_Pillow", Vector3(-2.72, 0.54, 1.94), Vector3(-2.28, 0.66, 2.66), floor_mat)
	kit.interactable(bed_frame, "sleep_bed", "床", "Bed", "入睡", "Sleep", "sleep_bed", Vector3(0.0, 0.65, 0.0), "Interactable")

	# Lit-zone Nightstand + Bedside Lamp + Safe Luggage (all preserved after wake)
	_box_bounds(props, "Nightstand", Vector3(-0.58, 0.00, 2.25), Vector3(0.02, 0.62, 2.85), prop_mat)
	_box_bounds(props, "BedsideLamp_Base", Vector3(-0.38, 0.62, 2.45), Vector3(-0.18, 0.68, 2.65), door_mat, false)
	_box_bounds(props, "BedsideLamp_Stem", Vector3(-0.31, 0.68, 2.52), Vector3(-0.25, 0.94, 2.58), door_mat, false)
	var shade := _box_bounds(props, "BedsideLamp_Shade", Vector3(-0.42, 0.94, 2.41), Vector3(-0.14, 1.16, 2.69), _make_emissive_mat(Color(1.0, 0.90, 0.70), Color(1.0, 0.82, 0.48), 2.0), false)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.set_meta("whitebox_preserve", true)

	# Lit-zone Suitcase (stays intact after wake as visual proof of light-anchor contrast)
	_box_bounds(props, "SafeSuitcase_Body", Vector3(-0.48, 0.00, 1.48), Vector3(0.12, 0.42, 1.82), inter_mat)
	_box_bounds(props, "SafeSuitcase_Handle", Vector3(-0.28, 0.42, 1.62), Vector3(-0.08, 0.48, 1.68), door_mat, false)

	# Step-1 Climb Cabinet beside the West Vent Ledge (top y=0.85m -> vent ledge y=1.80m, delta=0.95m <= 1.54m)
	_box_bounds(props, "ClimbCabinet", Vector3(-2.96, 0.00, 0.64), Vector3(-2.06, 0.85, 1.58), door_mat)

	# Wall Main-Light Switch (East inner wall south of door, flush against x=3.00 with opposite normals)
	var sw_grp := Node3D.new()
	kit.put(props, sw_grp, "MainSwitch")
	var sw_plate := _box_bounds(sw_grp, "SwitchPlate", Vector3(2.95, 1.14, 1.06), Vector3(3.00, 1.36, 1.24), inter_mat)
	var sw_tog := _box_bounds(sw_grp, "SwitchToggle", Vector3(2.91, 1.21, 1.12), Vector3(2.95, 1.29, 1.18), door_mat, false)
	var sw_ind := _box_bounds(sw_grp, "SwitchIndicator", Vector3(2.925, 1.30, 1.12), Vector3(2.95, 1.35, 1.18), _make_emissive_mat(Color(0.28, 0.92, 0.52), Color(0.28, 0.92, 0.52), 1.4), false)
	sw_ind.set_meta("whitebox_preserve", true)
	kit.interactable(sw_plate, "main_switch", "主灯开关", "Light Switch", "开关灯", "Toggle Light", "toggle_main_light", Vector3(-0.18, 0.05, 0.0), "Interactable")

	# ── 4. Non-Standard Cliff-Attenuation Lighting ──
	var lighting := kit.group("Lighting")

	# Ceiling Main Lamp Fixture + Flat-Top Cliff Attenuation OmniLight
	var ceil_fix := Node3D.new()
	kit.put(lighting, ceil_fix, "CeilingLampFixture")
	_box_bounds(ceil_fix, "CeilingLamp_Mount", Vector3(-0.24, 3.74, -0.24), Vector3(0.24, 3.80, 0.24), door_mat, false)
	var c_bulb := _box_bounds(ceil_fix, "CeilingLamp_Bulb", Vector3(-0.14, 3.62, -0.14), Vector3(0.14, 3.74, 0.14), _make_emissive_mat(Color(0.98, 0.96, 0.88), Color(0.98, 0.95, 0.84), 2.2), false)
	c_bulb.set_meta("whitebox_preserve", true)

	var main_omni := OmniLight3D.new()
	main_omni.light_color = Color(0.96, 0.95, 0.90)
	main_omni.light_energy = 1.20
	main_omni.omni_range = 8.4
	main_omni.omni_attenuation = 0.14 # Non-standard flat-top cliff attenuation
	main_omni.shadow_enabled = true
	main_omni.shadow_blur = 1.8
	main_omni.shadow_normal_bias = 1.5
	main_omni.shadow_bias = 0.03
	kit.put(lighting, main_omni, "MainCeilingLight", Vector3(0.0, 3.46, 0.0))

	# Bedside Safe-Pool Cliff Lights (physically emitted from inside the bedside lampshade at (-0.28, 1.05, 2.55))
	var bed_omni := OmniLight3D.new()
	bed_omni.light_color = Color(1.0, 0.86, 0.62)
	bed_omni.light_energy = 0.72
	bed_omni.omni_range = 2.15
	bed_omni.omni_attenuation = 0.10 # Non-standard flat-top cliff attenuation
	bed_omni.shadow_enabled = true
	bed_omni.shadow_blur = 1.5
	bed_omni.shadow_normal_bias = 1.2
	kit.put(lighting, bed_omni, "BedsideOmniLight", Vector3(-0.28, 1.06, 2.55))

	var bed_spot := SpotLight3D.new()
	bed_spot.light_color = Color(1.0, 0.88, 0.68)
	bed_spot.light_energy = 0.90
	bed_spot.spot_range = 3.15
	bed_spot.spot_angle = 64.0
	bed_spot.spot_attenuation = 0.08       # Non-standard hard-edge cliff distance decay
	bed_spot.spot_angle_attenuation = 0.08 # Non-standard razor-sharp cone cutoff
	bed_spot.shadow_enabled = true
	bed_spot.shadow_blur = 1.5
	bed_spot.shadow_normal_bias = 1.2
	bed_spot.rotation_degrees = Vector3(-74.0, 24.0, 0.0)
	kit.put(lighting, bed_spot, "BedsideCliffSpot", Vector3(-0.28, 1.00, 2.55))

	# Subtle short-range breathing halo on east-wall light switch (only visible in POST_WAKE dark room)
	var sw_guide := OmniLight3D.new()
	sw_guide.light_color = Color(1.0, 0.42, 0.18)
	sw_guide.light_energy = 0.30
	sw_guide.omni_range = 0.65
	sw_guide.omni_attenuation = 0.65
	sw_guide.shadow_enabled = false
	sw_guide.visible = false
	kit.put(lighting, sw_guide, "SwitchGuideLight", Vector3(2.84, 1.32, 1.15))

	# Entry Hallway Cliff Light
	var hall_light := OmniLight3D.new()
	hall_light.light_color = Color(0.82, 0.88, 0.96)
	hall_light.light_energy = 1.15
	hall_light.omni_range = 5.4
	hall_light.omni_attenuation = 0.10
	hall_light.shadow_enabled = true
	hall_light.shadow_blur = 1.5
	kit.put(lighting, hall_light, "HallwayCliffLight", Vector3(5.40, 3.35, 0.0))

	# Faint cold light in Exterior Night Well (shadow-enabled so sealed wall blocks it completely)
	var well_light := OmniLight3D.new()
	well_light.light_color = Color(0.38, 0.50, 0.72)
	well_light.light_energy = 0.85
	well_light.omni_range = 5.2
	well_light.omni_attenuation = 0.15
	well_light.shadow_enabled = true
	kit.put(lighting, well_light, "NightWellMoonLight", Vector3(0.0, 3.20, -4.80))

	# Subtle Vent & Exit Room Cliff Lights (shadow-enabled & tight range so zero bleed into dark room)
	var vent_light := OmniLight3D.new()
	vent_light.light_color = Color(0.86, 0.92, 0.98)
	vent_light.light_energy = 0.80
	vent_light.omni_range = 2.15
	vent_light.omni_attenuation = 0.12
	vent_light.shadow_enabled = true
	kit.put(lighting, vent_light, "VentDuctCliffLight", Vector3(-4.55, 2.95, 0.0))

	var exit_light := OmniLight3D.new()
	exit_light.light_color = Color(0.76, 0.96, 0.86)
	exit_light.light_energy = 1.15
	exit_light.omni_range = 5.4
	exit_light.omni_attenuation = 0.08
	exit_light.shadow_enabled = true
	exit_light.shadow_blur = 1.5
	kit.put(lighting, exit_light, "ExitRoomCliffLight", Vector3(-7.60, 3.35, 0.0))

	# ── 4b. Local Environment Volumes (UE/Unity PostProcessVolume style) ──
	var env_vols := kit.group("EnvironmentVolumes")

	var vol_hall := LocalEnvVol.new()
	vol_hall.priority = 5
	vol_hall.box_size = Vector3(4.6, 4.0, 4.0)
	vol_hall.blend_distance = 0.65
	vol_hall.ambient_light_color = Color(0.14, 0.17, 0.22)
	vol_hall.ambient_light_energy = 0.07
	vol_hall.background_color = Color(0.02, 0.025, 0.035)
	vol_hall.tonemap_exposure = 1.0
	vol_hall.fog_enabled = false
	vol_hall.whitebox_fresnel_strength = 0.055
	kit.put(env_vols, vol_hall, "EnvVol_Hallway", Vector3(5.40, 1.90, 0.0))

	var vol_room_lit := LocalEnvVol.new()
	vol_room_lit.priority = 10
	vol_room_lit.box_size = Vector3(6.2, 4.0, 6.2)
	vol_room_lit.blend_distance = 0.55
	vol_room_lit.blend_speed = 8.0
	vol_room_lit.ambient_light_color = Color(0.24, 0.24, 0.23)
	vol_room_lit.ambient_light_energy = 0.11
	vol_room_lit.background_color = Color(0.012, 0.013, 0.016)
	vol_room_lit.tonemap_exposure = 0.92
	vol_room_lit.fog_enabled = false
	vol_room_lit.whitebox_fresnel_strength = 0.04
	kit.put(env_vols, vol_room_lit, "EnvVol_RoomLit", Vector3(0.0, 1.90, 0.0))

	var vol_room_dark := LocalEnvVol.new()
	vol_room_dark.active = false # Activated strictly when the room main light is OFF
	vol_room_dark.priority = 20
	vol_room_dark.box_size = Vector3(6.2, 4.0, 6.2)
	vol_room_dark.blend_distance = 0.45
	vol_room_dark.blend_speed = 12.0
	vol_room_dark.ambient_light_color = Color(0.0, 0.0, 0.0)
	vol_room_dark.ambient_light_energy = 0.0
	vol_room_dark.background_color = Color(0.0, 0.0, 0.0)
	vol_room_dark.tonemap_exposure = 0.82
	vol_room_dark.fog_enabled = true
	vol_room_dark.fog_light_color = Color(0.0, 0.0, 0.0)
	vol_room_dark.fog_light_energy = 0.0
	vol_room_dark.fog_density = 0.055
	vol_room_dark.whitebox_fresnel_strength = 0.0 # Kills whitebox rim glow in pitch dark
	kit.put(env_vols, vol_room_dark, "EnvVol_RoomDark", Vector3(0.0, 1.90, 0.0))

	var vol_exit := LocalEnvVol.new()
	vol_exit.priority = 12
	vol_exit.box_size = Vector3(4.6, 4.0, 5.2)
	vol_exit.blend_distance = 0.65
	vol_exit.ambient_light_color = Color(0.12, 0.18, 0.16)
	vol_exit.ambient_light_energy = 0.09
	vol_exit.background_color = Color(0.02, 0.03, 0.028)
	vol_exit.tonemap_exposure = 1.05
	vol_exit.fog_enabled = false
	vol_exit.whitebox_fresnel_strength = 0.055
	kit.put(env_vols, vol_exit, "EnvVol_ExitRoom", Vector3(-7.60, 1.90, 0.0))

	# ── 5. Whitebox 3D Controller Player (spawns in hallway facing the room door) ──
	var player := Player.new()
	player.hero_id = "whitebox"
	player.allow_lamp_toggle = false
	player.allow_crouch = true
	player.allow_controller_actions = true
	kit.put(scene, player, "Player", Vector3(5.80, 0.02, 0.0))

	# ── 6. Automated Zero Coplanar Same-Normal Overlap Audit (Both States!) ──
	var v_pre := _audit_coplanar_same_normal("PRE_SLEEP", [door_sealed, win_sealed])
	var v_post := _audit_coplanar_same_normal("POST_WAKE", [door_grp, win_grp, dark_props])
	if v_pre > 0 or v_post > 0:
		push_error("ABORTING SAVE: detected coplanar same-normal overlaps (pre=%d post=%d)" % [v_pre, v_post])
		return

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])
