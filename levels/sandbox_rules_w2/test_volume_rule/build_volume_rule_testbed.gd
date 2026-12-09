extends SceneTree
## Builds levels/sandbox_rules_w2/test_volume_rule/test_volume_rule.tscn — P-03 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_volume_rule/build_volume_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_volume_rule/test_volume_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_volume_rule/VolumeRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Port := preload("res://world/topology/PortalPort3D.gd")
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
	scene.name = "VolumeRuleTestbed"
	scene.template_id = "volume_rule_testbed"
	scene.room_label = "P-03 Equal-Volume Testbed"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("120c0a")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("423530")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d4c8b8", 0.85)
	var floor_mat := Kit.finish("5c483a", 0.68, true)
	var exit_floor := Kit.finish("4a6b52", 0.80)
	var ceil_mat := Kit.finish("807970", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("vault", 0.0, 0.0, 10.0, 8.0, floor_mat, ceil_mat)
	kit.floor_room("north_exit", 3.5, -3.0, 6.5, 0.0, exit_floor, ceil_mat)
	kit.wall("N_Vault", Vector2(0, 0), Vector2(10, 0), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Vault", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Vault", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Vault", Vector2(10, 0), Vector2(10, 8), plaster)
	kit.wall("N_Exit", Vector2(3.5, -3.0), Vector2(6.5, -3.0), plaster)
	kit.wall("W_Exit", Vector2(3.5, -3.0), Vector2(3.5, 0.0), plaster)
	kit.wall("E_Exit", Vector2(6.5, -3.0), Vector2(6.5, 0.0), plaster)

	var shell := kit.group("Shell")
	var vault_light := kit.put(shell, _omni("ffe6c4", 1.8, 12.0), "VaultLight", Vector3(5.0, 2.8, 4.0)) as OmniLight3D
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(5.0, 2.6, -1.5))

	var rooms := kit.group("Rooms")
	var vault := kit.group("Vault", rooms)

	# Anomaly Zone
	var vz := VolZone.new()
	vz.zone_id = "vault"
	vz.bounds_size = Vector3(10.0, 3.2, 8.0)
	vz.bounds_offset = Vector3(0.0, 1.6, 0.0)
	kit.put(vault, vz, "VaultAnomalyZone", Vector3(5.0, 0.0, 4.0))
	vz.target_lights = [vz.get_path_to(vault_light)]

	# ── Slot A (West, req=2 medium) + initial Medium Relic ──
	kit.solid_box(vault, "PedestalA", Vector3(0.9, 0.78, 0.9), Vector3(2.4, 0.39, 3.2), Kit.finish("5c422c", 0.7))
	var sl_a := VolSlot.new()
	sl_a.slot_id = "slot_a"
	sl_a.required_units = 2
	sl_a.slot_radius = 0.85
	sl_a.cavity_grace = 6.0
	sl_a.debt_on_collapse = 2
	kit.put(vault, sl_a, "VolumeSlotA", Vector3(2.4, 0.80, 3.2))
	_make_prop(vault, "MediumRelic", "medium_relic", "medium", Vector3(2.4, 0.88, 3.2), "中号秘匣", "Medium Relic", "f0b44c", true)

	# ── Slot B (East, req=3 large) + initial Large Vault Chest ──
	kit.solid_box(vault, "PedestalB", Vector3(1.0, 0.78, 1.0), Vector3(7.6, 0.39, 3.2), Kit.finish("5c422c", 0.7))
	var sl_b := VolSlot.new()
	sl_b.slot_id = "slot_b"
	sl_b.required_units = 3
	sl_b.slot_radius = 0.85
	sl_b.cavity_grace = 6.0
	sl_b.debt_on_collapse = 2
	kit.put(vault, sl_b, "VolumeSlotB", Vector3(7.6, 0.80, 3.2))
	_make_prop(vault, "LargeChest", "large_chest", "large", Vector3(7.6, 0.88, 3.2), "大号密箱", "Large Chest", "d95b43", true)

	# ── Supply Bench (South) with 2 Medium(2) + 2 Small(1) props for 1:1, 2+1=3, and overload tests ──
	kit.furniture(vault, "SupplyBench", "pedestal_desk", Vector3(5.0, 0.0, 6.8), PI, {"width": 3.0, "depth": 0.75, "height": 0.78})
	_make_prop(vault, "SpareMedium1", "spare_medium_1", "medium", Vector3(3.9, 0.82, 6.8), "黄铜提灯", "Brass Lantern", "e8b85c", false)
	_make_prop(vault, "SpareMedium2", "spare_medium_2", "medium", Vector3(4.6, 0.82, 6.8), "干版木匣", "Plate Box", "d99e48", false)
	_make_prop(vault, "SpareSmall1", "spare_small_1", "small", Vector3(5.4, 0.82, 6.8), "铜镇纸", "Brass Weight", "7fd18b", false)
	_make_prop(vault, "SpareSmall2", "spare_small_2", "small", Vector3(6.0, 0.82, 6.8), "鲁班尺盒", "Ruler Case", "66c478", false)

	var reset_bell := kit.mesh_box(vault, "ResetBell", Vector3(0.10, 0.08, 0.10), Vector3(6.4, 0.82, 6.8), Kit.flat("6ec4e8", 0.8)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位测试关", "Reset testbed", "p03_reset", Vector3(0.0, 0.08, 0.0))

	# Exit gate locked if any slot collapses
	var exit_door := Port.new()
	exit_door.port_id = "vault_exit_gate"
	exit_door.zone = "vault"
	exit_door.leads_to = "north_exit"
	exit_door.expression = "not volume_any_collapsed"
	exit_door.swap_unseen = false
	exit_door.opening = Vector2(DOOR_W, DOOR_H)
	exit_door.variant_names = PackedStringArray(["Shut", "Open"])
	exit_door.index = 1
	kit.put(vault, exit_door, "VaultExitGate", Vector3(5.0, 0.0, 0.0), 0.0)
	var shut := kit.put(exit_door, Node3D.new(), "Shut") as Node3D
	kit.solid_box(shut, "IronLeaf", Vector3(DOOR_W, DOOR_H, 0.18), Vector3(0.0, DOOR_H * 0.5, 0.0), Kit.finish("7a2222", 0.55))
	var open_v := kit.put(exit_door, Node3D.new(), "Open") as Node3D
	kit.door_frame(open_v, DOOR_W, DOOR_H, 75.0)

	kit.enamel_sign(vault, "SlotASign", "SLOT A · REQ 2 (MEDIUM)", Vector3(0.14, 2.2, 3.2), PI * 0.5, Vector2(2.15, 0.26), "47231a", "ffd8cc")
	kit.enamel_sign(vault, "SlotBSign", "SLOT B · REQ 3 (2+1 COMBO)", Vector3(9.86, 2.2, 3.2), -PI * 0.5, Vector2(2.35, 0.26), "47231a", "ffd8cc")

	kit.rule_probe(vault, "vault", Vector3(5.0, 0.0, 4.0))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 5.0))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _make_prop(parent: Node3D, node_name: String, pid: String, vclass: String, pos: Vector3, tzh: String, ten: String, col: String, is_obj: bool) -> VolumeProp3D:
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
