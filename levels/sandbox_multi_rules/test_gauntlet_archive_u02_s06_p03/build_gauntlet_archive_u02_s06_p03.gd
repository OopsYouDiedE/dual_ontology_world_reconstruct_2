extends SceneTree
## Builds levels/sandbox_multi_rules/test_gauntlet_archive_u02_s06_p03/test_gauntlet_archive_u02_s06_p03.tscn — U-02 × S-06 × P-03 gauntlet.
##   godot --headless --path . -s res://levels/sandbox_multi_rules/test_gauntlet_archive_u02_s06_p03/build_gauntlet_archive_u02_s06_p03.gd

const OUT := "res://levels/sandbox_multi_rules/test_gauntlet_archive_u02_s06_p03/test_gauntlet_archive_u02_s06_p03.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_multi_rules/test_gauntlet_archive_u02_s06_p03/GauntletArchiveU02S06P03Level.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Cut := preload("res://world/topology/BranchCutPlane3D.gd")
const FactSwitch := preload("res://world/topology/FactSwitch3D.gd")
const Gauge := preload("res://world/topology/PhaseIndicator3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
const FuncZone := preload("res://world/subconscious/FunctionalZone3D.gd")
const TaggedProp := preload("res://world/subconscious/TaggedProp3D.gd")
const WrapNode := preload("res://world/subconscious/ContainmentWrap3D.gd")
const RejectInd := preload("res://world/subconscious/RejectionIndicator3D.gd")
const VolSlot := preload("res://world/thermodynamics/VolumeSlot3D.gd")
const VolProp := preload("res://world/thermodynamics/VolumeProp3D.gd")
const VolZone := preload("res://world/thermodynamics/VolumeAnomalyZone3D.gd")

const DOOR_W := 1.2
const DOOR_H := 2.2

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "GauntletArchiveU02S06P03"
	scene.template_id = "gauntlet_archive_u02_s06_p03"
	scene.room_label = "Gauntlet U-02 x S-06 x P-03 Half-Spin Archive"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0f0e16")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("3a394c")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cbc4b8", 0.85)
	var floor_mat := Kit.finish("5c4a3c", 0.72, true)
	var exit_floor := Kit.finish("4f6652", 0.82)
	var ceil_mat := Kit.finish("78746d", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("hall", 0.0, 0.0, 10.0, 10.0, floor_mat, ceil_mat)
	kit.floor_room("north_exit", 3.5, -3.0, 6.5, 0.0, exit_floor, ceil_mat)
	kit.wall("N_Hall", Vector2(0, 0), Vector2(10, 0), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Hall", Vector2(0, 10), Vector2(10, 10), plaster)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 10), plaster)
	kit.wall("E_Hall", Vector2(10, 0), Vector2(10, 10), plaster)
	kit.wall("W_Exit", Vector2(3.5, -3.0), Vector2(3.5, 0.0), plaster)
	kit.wall("E_Exit", Vector2(6.5, -3.0), Vector2(6.5, 0.0), plaster)
	kit.wall("N_Exit", Vector2(3.5, -3.0), Vector2(6.5, -3.0), plaster)

	var shell := kit.group("Shell")
	kit.solid_box(shell, "CentralPillar", Vector3(1.2, 3.2, 1.2), Vector3(5.0, 1.6, 5.2), Kit.finish("7d7870", 0.88))
	var hall_light := kit.put(shell, _omni("ffe6c4", 1.7, 13.0), "HallLight", Vector3(5.0, 2.8, 2.2)) as OmniLight3D
	kit.put(shell, _omni("e6d6ff", 1.2, 11.0), "HallSouthLight", Vector3(5.0, 2.8, 7.8))
	kit.put(shell, _omni("9effb8", 1.4, 6.0), "ExitLight", Vector3(5.0, 2.6, -1.5))

	var rooms := kit.group("Rooms")
	var hall := kit.group("Hall", rooms)

	# ── Rule 1 (S-06): Half-Spin Cut + Pillar Gauge ──
	var cut := Cut.new()
	cut.axis_id = "hall"
	cut.modulus = 2
	cut.start_phase = 0
	cut.size = Vector2(4.4, 3.2)
	cut.hysteresis = 0.2
	kit.put(hall, cut, "HallSpinCut", Vector3(7.8, 0.0, 5.2), 0.0)

	var gauge := Gauge.new()
	gauge.expression = "phase_hall"
	gauge.style = Gauge.Style.ROTATE
	kit.put(hall, gauge, "PillarPhaseGauge", Vector3(5.0, 2.0, 4.55), 0.0)
	var needle := kit.mesh_box(gauge, "Needle", Vector3(0.06, 0.34, 0.04), Vector3(0.0, 0.0, 0.04), Kit.flat("c48df2", 1.4), false)
	gauge.needle = gauge.get_path_to(needle)

	# ── Rule 2 (U-02): West Workbench (Cleaver + Oilcloth) + Leaf Switch (Kitchen <-> Study) ──
	kit.furniture(hall, "WestTable", "pedestal_desk", Vector3(1.6, 0.0, 5.2), PI * 0.5, {"width": 1.6, "depth": 0.7, "height": 0.78})
	var cleaver := TaggedProp.new()
	cleaver.prop_id = "cleaver"
	cleaver.category_tag = "kitchen"
	cleaver.home_zone_tag = "kitchen"
	cleaver.tool_capability = "cut_seal"
	cleaver.title_zh = "厨房利刃"
	cleaver.title_en = "Kitchen Cleaver"
	kit.put(hall, cleaver, "KitchenCleaver", Vector3(1.6, 0.80, 4.8))
	kit.mesh_box(cleaver, "ExposedMesh", Vector3(0.32, 0.04, 0.14), Vector3(0.0, 0.02, 0.0), Kit.flat("d9e3eb", 0.9), false)
	var cl_wrap := kit.mesh_box(cleaver, "WrappedMesh", Vector3(0.36, 0.08, 0.18), Vector3(0.0, 0.04, 0.0), Kit.flat("c9ab78", 0.5), false)
	cl_wrap.visible = false

	var oilcloth := WrapNode.new()
	oilcloth.wrap_id = "oilcloth"
	oilcloth.wrap_mode = WrapNode.WrapMode.PORTABLE_OILCLOTH
	kit.put(hall, oilcloth, "OilclothWrap", Vector3(1.6, 0.80, 5.6))
	kit.mesh_box(oilcloth, "WrapMesh", Vector3(0.36, 0.10, 0.26), Vector3(0.0, 0.05, 0.0), Kit.flat("c9ab78", 0.7), false)

	var sw := FactSwitch.new()
	sw.expression = "phase_hall"
	sw.variant_names = PackedStringArray(["Leaf0_Kitchen", "Leaf1_Study"])
	sw.swap_unseen = false
	sw.index = 0
	kit.put(hall, sw, "HallLeafSwitch")

	var leaf0 := kit.put(sw, Node3D.new(), "Leaf0_Kitchen") as Node3D
	var z0 := FuncZone.new()
	z0.zone_id = "hall_kitchen"
	z0.zone_tag = FuncZone.ZoneTag.KITCHEN
	z0.bounds_size = Vector3(10.0, 3.2, 10.0)
	z0.bounds_offset = Vector3(0.0, 1.6, 0.0)
	z0.grace_duration = 15.0
	kit.put(leaf0, z0, "KitchenZone", Vector3(5.0, 0.0, 5.0))
	var ind0 := RejectInd.new()
	ind0.zone_id = "hall_kitchen"
	kit.put(leaf0, ind0, "KitchenIndicator", Vector3(5.0, 2.55, 0.16), 0.0)
	kit.enamel_sign(leaf0, "Leaf0Sign", "LEAF 0 · KITCHEN (WRAP CLEAVER BEFORE ORBITING)", Vector3(5.0, 2.15, 0.16), 0.0, Vector2(3.35, 0.26), "5c2f18", "ffe2bd")
	kit.solid_box(leaf0, "NorthBlockWall", Vector3(DOOR_W + 0.2, DOOR_H + 0.1, 0.22), Vector3(5.0, (DOOR_H + 0.1) * 0.5, 0.0), plaster)

	var leaf1 := kit.put(sw, Node3D.new(), "Leaf1_Study") as Node3D
	var z1 := FuncZone.new()
	z1.zone_id = "hall_study"
	z1.zone_tag = FuncZone.ZoneTag.STUDY
	z1.bounds_size = Vector3(10.0, 3.2, 10.0)
	z1.bounds_offset = Vector3(0.0, 1.6, 0.0)
	z1.grace_duration = 15.0
	kit.put(leaf1, z1, "StudyZone", Vector3(5.0, 0.0, 5.0))
	var ind1 := RejectInd.new()
	ind1.zone_id = "hall_study"
	kit.put(leaf1, ind1, "StudyIndicator", Vector3(5.0, 2.55, 0.16), 0.0)
	ind1.target_lights = [ind1.get_path_to(hall_light)]
	kit.enamel_sign(leaf1, "Leaf1Sign", "LEAF 1 · STUDY (CUT SEAL + 2+1=3 SWAP <15s)", Vector3(5.0, 2.15, 0.16), 0.0, Vector2(3.35, 0.26), "283d2c", "d4ffe0")

	var north_door := Port.new()
	north_door.port_id = "study_north_exit"
	north_door.zone = "hall"
	north_door.leads_to = "north_exit"
	north_door.expression = "not zone_tainted_hall_study and volume_balanced_archive_slot and not volume_any_collapsed"
	north_door.swap_unseen = false
	north_door.opening = Vector2(DOOR_W, DOOR_H)
	north_door.variant_names = PackedStringArray(["Shut", "Open"])
	north_door.index = 1
	kit.put(leaf1, north_door, "StudyNorthExit", Vector3(5.0, 0.0, 0.0), 0.0)
	var n_shut := kit.put(north_door, Node3D.new(), "Shut") as Node3D
	kit.solid_box(n_shut, "IronLeaf", Vector3(DOOR_W, DOOR_H, 0.16), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("7a2222", 0.55))
	var n_open := kit.put(north_door, Node3D.new(), "Open") as Node3D
	kit.door_frame(n_open, DOOR_W, DOOR_H, 75.0)
	var seal_barrier := kit.put(n_open, Node3D.new(), "SealBarrier") as Node3D
	kit.solid_box(seal_barrier, "SealedLeaf", Vector3(DOOR_W, DOOR_H, 0.14), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("4f3c26", 0.72))
	kit.mesh_box(seal_barrier, "RopeBarUpper", Vector3(DOOR_W * 0.92, 0.11, 0.20), Vector3(0.0, 1.45, 0.0), Kit.flat("f0c850", 1.5), false)
	kit.mesh_box(seal_barrier, "RopeBarLower", Vector3(DOOR_W * 0.92, 0.11, 0.20), Vector3(0.0, 0.85, 0.0), Kit.flat("f0c850", 1.5), false)

	var seal_post := kit.mesh_box(leaf1, "NorthRopeSeal", Vector3(0.28, 0.18, 0.18), Vector3(5.85, 1.15, 0.18), Kit.flat("f0c850", 1.3)) as Node3D
	kit.interactable(seal_post, "north_rope_seal", "北门麻绳封条", "North Door Rope Seal", "割断封条", "Cut rope seal", "g2_cut_seal", Vector3(0.0, 0.14, 0.0))

	# ── Rule 3 (P-03): Archive Equal-Volume Slot (req=3) + 2 + 1 Spare Weights ──
	var vz := VolZone.new()
	vz.zone_id = "archive_anomaly"
	vz.bounds_size = Vector3(10.0, 3.2, 10.0)
	vz.bounds_offset = Vector3(0.0, 1.6, 0.0)
	kit.put(hall, vz, "ArchiveAnomalyZone", Vector3(5.0, 0.0, 5.0))
	vz.target_lights = [vz.get_path_to(hall_light)]

	kit.solid_box(hall, "ArchivePedestal", Vector3(1.0, 0.78, 1.0), Vector3(2.8, 0.39, 2.2), Kit.finish("5c422c", 0.7))
	var slot := VolSlot.new()
	slot.slot_id = "archive_slot"
	slot.required_units = 3
	slot.slot_radius = 0.85
	slot.cavity_grace = 6.0
	slot.debt_on_collapse = 2
	kit.put(hall, slot, "ArchiveVolumeSlot", Vector3(2.8, 0.80, 2.2))
	_make_vol_prop(hall, "ArchiveCore", "archive_core", "large", Vector3(2.8, 0.88, 2.2), "典藏核心匣", "Archive Core (3)", "d95b43", true)

	kit.furniture(hall, "WeightBench", "pedestal_desk", Vector3(8.2, 0.0, 2.2), -PI * 0.5, {"width": 1.6, "depth": 0.65, "height": 0.78})
	_make_vol_prop(hall, "SpareMedium", "spare_medium", "medium", Vector3(8.2, 0.82, 1.8), "黄铜提灯 (2)", "Brass Lantern (2)", "e8b85c", false)
	_make_vol_prop(hall, "SpareSmall", "spare_small", "small", Vector3(8.2, 0.82, 2.6), "铜镇纸 (1)", "Brass Weight (1)", "7fd18b", false)
	kit.enamel_sign(hall, "SlotSign", "ARCHIVE SLOT · REQ 3 (2+1 COMBO)", Vector3(0.14, 2.2, 2.2), PI * 0.5, Vector2(2.45, 0.24), "47231a", "ffd8cc")

	# Reset Bell in SE corner
	kit.solid_box(hall, "ResetStand", Vector3(0.45, 0.78, 0.45), Vector3(8.4, 0.39, 8.6), Kit.finish("5c422c", 0.7))
	var reset_bell := kit.mesh_box(hall, "ResetBell", Vector3(0.12, 0.10, 0.12), Vector3(8.4, 0.83, 8.6), Kit.flat("6ec4e8", 1.1)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位三规则试炼", "Reset gauntlet", "g2_reset", Vector3(0.0, 0.10, 0.0))

	var probe := kit.rule_probe(hall, "hall", Vector3(5.0, 0.0, 2.8))
	probe.max_rules = 3

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.8, 0.0, 7.6))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _make_vol_prop(parent: Node3D, node_name: String, pid: String, vclass: String, pos: Vector3, tzh: String, ten: String, col: String, is_obj: bool) -> VolumeProp3D:
	var p := VolProp.new()
	p.prop_id = pid
	p.volume_class = vclass
	p.title_zh = tzh
	p.title_en = ten
	p.is_key_objective = is_obj
	kit.put(parent, p, node_name, pos)
	var sz := 0.16 if vclass == "small" else (0.24 if vclass == "medium" else 0.34)
	kit.mesh_box(p, "PropMesh", Vector3(sz, sz, sz), Vector3(0.0, sz * 0.5, 0.0), Kit.flat(col, 0.7), false)
	return p

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.25
	o.shadow_enabled = false
	return o
