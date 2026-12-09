extends SceneTree
## Builds levels/sandbox_rules_w2/test_transit_rule/test_transit_rule.tscn — S-05 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_transit_rule/build_transit_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_transit_rule/test_transit_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_transit_rule/TransitRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const FactSwitch := preload("res://world/topology/FactSwitch3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
const TransitZone := preload("res://world/topology/LiminalTransitZone3D.gd")

const DOOR_W := 1.4
const DOOR_H := 2.3

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "TransitRuleTestbed"
	scene.template_id = "transit_rule_testbed"
	scene.room_label = "S-05 Liminal Transit Testbed"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0e0d12")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("3a3846")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d4c9b8", 0.85)
	var floor_mat := Kit.finish("5c4838", 0.68, true)
	var ceil_mat := Kit.finish("807a70", 0.95)

	# South Entry Hall (0..10, 3..8) + North Exit Chamber (0..10, -4..3)
	kit.floor_room("entry_hall", 0.0, 3.0, 10.0, 8.0, floor_mat, ceil_mat)
	kit.floor_room("north_chamber", 0.0, -4.0, 10.0, 3.0, Kit.finish("4d545e", 0.80), ceil_mat)
	kit.wall("S_Entry", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_All", Vector2(0, -4), Vector2(0, 8), plaster)
	kit.wall("E_All", Vector2(10, -4), Vector2(10, 8), plaster)
	kit.wall("N_All", Vector2(0, -4), Vector2(10, -4), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6c4", 1.7, 12.0), "EntryLight", Vector3(5.0, 2.8, 5.5))
	kit.put(shell, _omni("b8e0ff", 1.6, 12.0), "NorthLight", Vector3(5.0, 2.8, -1.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("Hall", rooms)

	# ── 1. North World FactSwitch3D driven by `transit_layer_revolving_door` (Layer 0 / 1 / 2) ──
	var sw := FactSwitch.new()
	sw.expression = "transit_layer_revolving_door"
	sw.variant_names = PackedStringArray(["Layer0_Normal", "Layer1_Mezzanine", "Layer2_Displaced"])
	sw.swap_unseen = false
	sw.index = 0
	kit.put(hall, sw, "NorthWorldSwitch")

	var l0 := kit.put(sw, Node3D.new(), "Layer0_Normal") as Node3D
	kit.enamel_sign(l0, "L0Sign", "LAYER 0 · NORMAL LOBBY", Vector3(3.6, 2.2, -3.86), 0.0, Vector2(2.3, 0.26), "1d4a2c", "d4ffe0")

	var l1 := kit.put(sw, Node3D.new(), "Layer1_Mezzanine") as Node3D
	kit.enamel_sign(l1, "L1Sign", "LAYER 1 · HIDDEN MEZZANINE (PURSUIT SEVERED)", Vector3(3.6, 2.2, -3.86), 0.0, Vector2(3.45, 0.26), "5c3d14", "ffe49a")
	kit.solid_box(l1, "KeyStand", Vector3(0.6, 0.8, 0.6), Vector3(5.0, 0.4, -2.0), Kit.finish("5c422c", 0.7))
	var mkey := kit.mesh_box(l1, "MezzanineKey", Vector3(0.28, 0.06, 0.12), Vector3(5.0, 0.86, -2.0), Kit.flat("ffd24a", 1.8)) as Node3D
	kit.interactable(mkey, "mezzanine_key", "夹层黄铜钥匙", "Mezzanine Brass Key", "拾取钥匙", "Take key", "s05_take_key", Vector3(0.0, 0.12, 0.0))

	var l2 := kit.put(sw, Node3D.new(), "Layer2_Displaced") as Node3D
	kit.enamel_sign(l2, "L2Sign", "LAYER 2 · DISPLACED WING (RETURN DOOR AHEAD)", Vector3(3.6, 2.2, -3.86), 0.0, Vector2(3.55, 0.26), "6e1d1d", "ffd4cc")
	var ret_box := kit.solid_box(l2, "ReturnDoorMesh", Vector3(1.2, 2.1, 0.18), Vector3(5.0, 1.05, -3.6), Kit.finish("3a7052", 0.55)) as Node3D
	kit.interactable(ret_box, "displaced_return", "错层安全回程门", "Displaced Safe Return", "返回原层大厅", "Return to Layer 0", "s05_return_lobby", Vector3(0.0, 0.2, 0.2))

	# Safe return port marker for S-05 audit
	var ret_port := Port.new()
	ret_port.port_id = "safe_return_port"
	ret_port.zone = "north_chamber"
	ret_port.leads_to = "entry_hall"
	ret_port.safe_exit = true
	kit.put(hall, ret_port, "SafeReturnPort", Vector3(5.0, 0.0, -3.8))

	# ── 2. Revolving Door LiminalTransitZone3D (center x=3.2, z=3.0) ──
	var rev := TransitZone.new()
	rev.transit_id = "revolving_door"
	rev.mode = TransitZone.TransitMode.REVOLVING_DOOR
	rev.zone_radius = 1.6
	rev.dwell_thresholds = PackedFloat32Array([2.5, 5.5])
	rev.debt_on_displaced = 1
	kit.put(hall, rev, "RevolvingDoorZone", Vector3(3.2, 0.0, 3.0))
	rev.exit_switch_path = rev.get_path_to(sw)
	rev.return_port_path = rev.get_path_to(ret_port)
	kit.mesh_box(rev, "BrassFloorRing", Vector3(3.0, 0.03, 3.0), Vector3(0.0, 0.015, 0.0), Kit.flat("cc8844", 0.4), false)

	# ── 3. Service Lift LiminalTransitZone3D (ELEVATOR mode, east x=7.6, z=3.0) ──
	var lift := TransitZone.new()
	lift.transit_id = "service_lift"
	lift.mode = TransitZone.TransitMode.ELEVATOR
	lift.zone_size = Vector3(2.4, 2.8, 2.4)
	lift.lookback_angle_deg = 135.0
	lift.lookback_hold_sec = 0.6
	lift.forward_axis = Vector3(0.0, 0.0, -1.0)
	kit.put(hall, lift, "ServiceLiftZone", Vector3(7.6, 0.0, 3.0))
	kit.mesh_box(lift, "LiftFloorPlate", Vector3(2.2, 0.04, 2.2), Vector3(0.0, 0.02, 0.0), Kit.flat("6b788a", 0.3), false)

	# Synced North-East Lift Indicator Switch so glancing back in ServiceLift visibly updates north wall
	var lift_sw := FactSwitch.new()
	lift_sw.expression = "transit_layer_service_lift"
	lift_sw.variant_names = PackedStringArray(["LiftL0", "LiftL1", "LiftL2"])
	lift_sw.swap_unseen = false
	lift_sw.index = 0
	kit.put(hall, lift_sw, "LiftNorthSwitch")
	var ll0 := kit.put(lift_sw, Node3D.new(), "LiftL0") as Node3D
	kit.enamel_sign(ll0, "LiftL0Sign", "LIFT · L0 NORMAL", Vector3(7.8, 2.2, -3.86), 0.0, Vector2(1.85, 0.26), "23384a", "d4ecff")
	var ll1 := kit.put(lift_sw, Node3D.new(), "LiftL1") as Node3D
	kit.enamel_sign(ll1, "LiftL1Sign", "LIFT · L1 MEZZANINE ACTIVE", Vector3(7.8, 2.2, -3.86), 0.0, Vector2(2.35, 0.26), "5c3d14", "ffe49a")
	kit.mesh_box(ll1, "LiftL1Lamp", Vector3(0.42, 0.14, 0.14), Vector3(7.8, 2.55, -3.82), Kit.flat("f0a836", 2.4), false)
	var ll2 := kit.put(lift_sw, Node3D.new(), "LiftL2") as Node3D
	kit.enamel_sign(ll2, "LiftL2Sign", "LIFT · L2 DISPLACED", Vector3(7.8, 2.2, -3.86), 0.0, Vector2(2.1, 0.26), "6e1d1d", "ffd4cc")
	kit.mesh_box(ll2, "LiftL2Lamp", Vector3(0.42, 0.14, 0.14), Vector3(7.8, 2.55, -3.82), Kit.flat("ef2b2b", 2.8), false)

	kit.rule_probe(hall, "hall", Vector3(5.0, 0.0, 5.5))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 6.2))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.25
	o.shadow_enabled = false
	return o
