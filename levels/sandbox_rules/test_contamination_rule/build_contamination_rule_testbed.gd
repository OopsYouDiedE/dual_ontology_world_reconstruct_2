extends SceneTree
## Builds levels/sandbox_rules/test_contamination_rule/test_contamination_rule.tscn — U-02 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules/test_contamination_rule/build_contamination_rule_testbed.gd

const OUT := "res://levels/sandbox_rules/test_contamination_rule/test_contamination_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules/test_contamination_rule/ContaminationRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
const FuncZone := preload("res://world/subconscious/FunctionalZone3D.gd")
const TaggedProp := preload("res://world/subconscious/TaggedProp3D.gd")
const WrapNode := preload("res://world/subconscious/ContainmentWrap3D.gd")
const RejectInd := preload("res://world/subconscious/RejectionIndicator3D.gd")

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
	scene.name = "ContaminationRuleTestbed"
	scene.template_id = "contamination_rule_testbed"
	scene.room_label = "U-02 Contamination Rule Testbed"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c1310")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("364740")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	# Distinct high-contrast color coding per semantic room
	var entry_wall := Kit.finish("8e9aa6", 0.85)
	var dining_wall := Kit.finish("dfd3be", 0.85)
	var kitchen_wall := Kit.finish("d9c0a3", 0.82)
	var study_wall := Kit.finish("8a6d52", 0.85)
	var entry_floor := Kit.finish("485461", 0.85)
	var dining_floor := Kit.finish("785236", 0.65, true)
	var kitchen_floor := Kit.finish("965b44", 0.78)
	var study_floor := Kit.finish("4a3525", 0.65, true)
	var ceil_mat := Kit.finish("8a857b", 0.95)
	var opening := DOOR_W + 0.1

	# Floors & ceilings
	kit.floor_room("entryway", -5.0, 0.0, 0.0, 6.0, entry_floor, ceil_mat)
	kit.floor_room("dining", 0.0, 0.0, 7.0, 6.0, dining_floor, ceil_mat)
	kit.floor_room("kitchen", 0.0, 6.0, 7.0, 11.0, kitchen_floor, ceil_mat)
	kit.floor_room("study", 7.0, 0.0, 13.0, 6.0, study_floor, ceil_mat)

	# Walls
	kit.wall("N_Entry", Vector2(-5, 0), Vector2(0, 0), entry_wall)
	kit.wall("S_Entry", Vector2(-5, 6), Vector2(0, 6), entry_wall)
	kit.wall("W_Entry", Vector2(-5, 0), Vector2(-5, 6), entry_wall)
	kit.wall("E_Entry", Vector2(0, 0), Vector2(0, 6), dining_wall, [[3.0, opening, 0.0, DOOR_H + 0.05]])

	kit.wall("N_Dining", Vector2(0, 0), Vector2(7, 0), dining_wall)
	kit.wall("S_Dining", Vector2(0, 6), Vector2(7, 6), dining_wall, [[3.5, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Dining", Vector2(7, 0), Vector2(7, 6), study_wall, [[3.0, opening, 0.0, DOOR_H + 0.05]])

	kit.wall("W_Kitchen", Vector2(0, 6), Vector2(0, 11), kitchen_wall)
	kit.wall("E_Kitchen", Vector2(7, 6), Vector2(7, 11), kitchen_wall)
	kit.wall("S_Kitchen", Vector2(0, 11), Vector2(7, 11), kitchen_wall)

	kit.wall("N_Study", Vector2(7, 0), Vector2(13, 0), study_wall)
	kit.wall("S_Study", Vector2(7, 6), Vector2(13, 6), study_wall)
	kit.wall("E_Study", Vector2(13, 0), Vector2(13, 6), study_wall)

	# Room lights (wired to RejectionIndicator3D for sickly green tint)
	var shell := kit.group("Shell")
	var entry_light := kit.put(shell, _omni("c2dcff", 1.5, 9.0), "EntryLight", Vector3(-2.5, 2.7, 3.0)) as OmniLight3D
	var dining_light := kit.put(shell, _omni("ffe6bd", 1.7, 10.0), "DiningLight", Vector3(3.5, 2.7, 3.0)) as OmniLight3D
	var kitchen_light := kit.put(shell, _omni("ffd4a3", 1.6, 9.0), "KitchenLight", Vector3(3.5, 2.7, 8.5)) as OmniLight3D
	var study_light := kit.put(shell, _omni("ffdf9e", 1.6, 9.0), "StudyLight", Vector3(10.0, 2.7, 3.0)) as OmniLight3D

	var rooms := kit.group("Rooms")
	var entry_grp := kit.group("Entryway", rooms)
	var dining_grp := kit.group("Dining", rooms)
	var kitchen_grp := kit.group("Kitchen", rooms)
	var study_grp := kit.group("Study", rooms)

	# ── 1. Entryway (ENTRY) ──
	_add_zone(entry_grp, "EntryZone", "entryway", FuncZone.ZoneTag.ENTRY, Vector3(5.0, 3.2, 6.0), Vector3(-2.5, 0.0, 3.0), false)
	_add_indicator(entry_grp, "EntryIndicator", "entryway", Vector3(-2.5, 2.45, 0.14), 0.0, entry_light)
	kit.solid_box(entry_grp, "BootRack", Vector3(1.2, 0.25, 0.55), Vector3(-2.8, 0.125, 3.0), Kit.finish("5c422c", 0.7, true))
	kit.enamel_sign(entry_grp, "EntrySign", "ENTRYWAY · DROP MUDDY BOOT HERE", Vector3(-4.86, 2.2, 3.0), PI * 0.5, Vector2(2.4, 0.26), "1d3345", "d4ecff")

	# ── 2. Dining Hall (DINING, start_tainted=true with muddy_boot on table) ──
	_add_zone(dining_grp, "DiningZone", "dining", FuncZone.ZoneTag.DINING, Vector3(7.0, 3.2, 6.0), Vector3(3.5, 0.0, 3.0), true)
	_add_indicator(dining_grp, "DiningIndicator", "dining", Vector3(3.5, 2.55, 0.14), 0.0, dining_light)
	kit.furniture(dining_grp, "DiningTable", "pedestal_desk", Vector3(3.5, 0.0, 3.0), 0.0, {"width": 1.8, "depth": 0.9, "height": 0.78})
	var boot := TaggedProp.new()
	boot.prop_id = "muddy_boot"
	boot.category_tag = "entry"
	boot.home_zone_tag = "entry"
	boot.title_zh = "泥靴（玄关物）"
	boot.title_en = "Muddy Boot (Entry)"
	kit.put(dining_grp, boot, "MuddyBoot", Vector3(3.5, 0.80, 3.0))
	kit.mesh_box(boot, "ExposedMesh", Vector3(0.28, 0.24, 0.16), Vector3(0.0, 0.12, 0.0), Kit.flat("5c3a21", 0.5), false)
	var boot_wrap := kit.mesh_box(boot, "WrappedMesh", Vector3(0.32, 0.26, 0.20), Vector3(0.0, 0.13, 0.0), Kit.flat("c9ab78", 0.4), false)
	boot_wrap.visible = false
	kit.enamel_sign(dining_grp, "DiningSign", "DINING HALL · NO BOOTS ON TABLE", Vector3(3.5, 2.15, 0.14), 0.0, Vector2(2.45, 0.26), "214a2c", "d4ffe0")

	var reset_bell := kit.mesh_box(dining_grp, "ResetBell", Vector3(0.10, 0.08, 0.10), Vector3(4.15, 0.82, 3.0), Kit.flat("6ec4e8", 0.8)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位测试关", "Reset testbed", "cont_reset", Vector3(0.0, 0.08, 0.0))

	# Doors gated by U-02 facts (swap_unseen = false so locks react immediately)
	_build_fact_door(dining_grp, "KitchenDoor", Vector3(3.5, 0.0, 6.0), PI, "dining", "kitchen", "not zone_tainted_dining", "36593f")
	_build_fact_door(dining_grp, "StudyDoor", Vector3(7.0, 0.0, 3.0), -PI * 0.5, "dining", "study", "not zone_tainted_dining and not zone_tainted_study", "36593f")

	# ── 3. Kitchen (KITCHEN) — Cleaver + Oilcloth Wrap ──
	_add_zone(kitchen_grp, "KitchenZone", "kitchen", FuncZone.ZoneTag.KITCHEN, Vector3(7.0, 3.2, 5.0), Vector3(3.5, 0.0, 8.5), false)
	_add_indicator(kitchen_grp, "KitchenIndicator", "kitchen", Vector3(3.5, 2.55, 10.86), PI, kitchen_light)
	kit.furniture(kitchen_grp, "ButcherBlock", "pedestal_desk", Vector3(3.5, 0.0, 9.2), PI, {"width": 1.8, "depth": 0.75, "height": 0.80})

	var cleaver := TaggedProp.new()
	cleaver.prop_id = "cleaver"
	cleaver.category_tag = "kitchen"
	cleaver.home_zone_tag = "kitchen"
	cleaver.tool_capability = "cut_seal"
	cleaver.title_zh = "厨房利刃"
	cleaver.title_en = "Kitchen Cleaver"
	kit.put(kitchen_grp, cleaver, "KitchenCleaver", Vector3(3.0, 0.82, 9.2))
	kit.mesh_box(cleaver, "ExposedMesh", Vector3(0.32, 0.04, 0.14), Vector3(0.0, 0.02, 0.0), Kit.flat("d9e3eb", 0.9), false)
	var cl_wrap := kit.mesh_box(cleaver, "WrappedMesh", Vector3(0.36, 0.08, 0.18), Vector3(0.0, 0.04, 0.0), Kit.flat("c9ab78", 0.5), false)
	cl_wrap.visible = false

	var oilcloth := WrapNode.new()
	oilcloth.wrap_id = "oilcloth"
	oilcloth.wrap_mode = WrapNode.WrapMode.PORTABLE_OILCLOTH
	kit.put(kitchen_grp, oilcloth, "OilclothWrap", Vector3(4.0, 0.82, 9.2))
	kit.mesh_box(oilcloth, "WrapMesh", Vector3(0.36, 0.10, 0.26), Vector3(0.0, 0.05, 0.0), Kit.flat("c9ab78", 0.7), false)
	kit.enamel_sign(kitchen_grp, "KitchenSign", "KITCHEN · WRAP CLEAVER IN OILCLOTH (R)", Vector3(3.5, 2.15, 10.86), PI, Vector2(2.85, 0.26), "5c2f18", "ffe2bd")

	# ── 4. Study (STUDY, 15s grace window) — Rope-Sealed Chest ──
	_add_zone(study_grp, "StudyZone", "study", FuncZone.ZoneTag.STUDY, Vector3(6.0, 3.2, 6.0), Vector3(10.0, 0.0, 3.0), false)
	_add_indicator(study_grp, "StudyIndicator", "study", Vector3(12.86, 2.55, 3.0), -PI * 0.5, study_light)

	var chest := kit.put(study_grp, Node3D.new(), "StudySealChest", Vector3(11.8, 0.0, 3.0)) as Node3D
	kit.solid_box(chest, "ChestBody", Vector3(0.7, 0.55, 0.9), Vector3(0.0, 0.275, 0.0), Kit.finish("543822", 0.7, true))
	kit.mesh_box(chest, "RopeBand", Vector3(0.74, 0.12, 0.18), Vector3(0.0, 0.35, 0.0), Kit.flat("f0c850", 1.2), false)
	kit.interactable(chest, "study_rope_seal", "麻绳封条密匣", "Rope-Sealed Chest", "割断封条", "Cut rope seal", "cont_cut_seal", Vector3(0.0, 0.55, 0.0))
	kit.enamel_sign(study_grp, "StudySign", "STUDY · UNWRAP CLEAVER & CUT SEAL (<15s)", Vector3(12.86, 2.15, 3.0), -PI * 0.5, Vector2(2.95, 0.26), "3b2814", "ffe7a3")

	# Rule probes
	kit.rule_probe(dining_grp, "dining", Vector3(3.5, 0.0, 3.0))
	kit.rule_probe(study_grp, "study", Vector3(10.0, 0.0, 3.0))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.2, 0.0, 3.0))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _add_zone(parent: Node3D, node_name: String, zid: String, ztag: int, size: Vector3, pos: Vector3, start_tainted: bool) -> FunctionalZone3D:
	var z := FuncZone.new()
	z.zone_id = zid
	z.zone_tag = ztag
	z.bounds_size = size
	z.bounds_offset = Vector3(0.0, size.y * 0.5, 0.0)
	z.grace_duration = 15.0
	z.start_tainted = start_tainted
	return kit.put(parent, z, node_name, pos) as FunctionalZone3D

func _add_indicator(parent: Node3D, node_name: String, zid: String, pos: Vector3, yaw: float, light: Light3D) -> RejectionIndicator3D:
	var ind := RejectInd.new()
	ind.zone_id = zid
	ind.style = RejectInd.Style.COMBINED
	kit.put(parent, ind, node_name, pos, yaw)
	if light != null:
		ind.target_lights = [ind.get_path_to(light)]
	return ind

func _build_fact_door(parent: Node3D, node_name: String, pos: Vector3, yaw: float, from_z: String, to_z: String, expr: String, shut_col: String) -> PortalPort3D:
	var door := Port.new()
	door.port_id = node_name.to_snake_case()
	door.zone = from_z
	door.leads_to = to_z
	door.expression = expr
	door.swap_unseen = false
	door.opening = Vector2(DOOR_W, DOOR_H)
	door.variant_names = PackedStringArray(["Shut", "Open"])
	door.index = 0
	kit.put(parent, door, node_name, pos, yaw)

	var shut := kit.put(door, Node3D.new(), "Shut") as Node3D
	kit.solid_box(shut, "Leaf", Vector3(DOOR_W, DOOR_H, 0.16), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish(shut_col, 0.6))
	kit.mesh_box(shut, "LockGlow", Vector3(DOOR_W * 0.8, 0.10, 0.22), Vector3(0.0, 1.1, 0.0), Kit.flat("ef3b3b", 2.0), false)

	var open_v := kit.put(door, Node3D.new(), "Open") as Node3D
	kit.door_frame(open_v, DOOR_W, DOOR_H, 75.0)
	kit.mesh_box(open_v, "UnlockGlow", Vector3(DOOR_W * 0.7, 0.08, 0.20), Vector3(0.0, DOOR_H + 0.08, 0.0), Kit.flat("38f052", 1.8), false)
	return door

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.25
	o.shadow_enabled = false
	return o
