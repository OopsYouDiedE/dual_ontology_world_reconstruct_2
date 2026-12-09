extends SceneTree
## Builds levels/sandbox_rules_w2/test_synergy_s05_s06/test_synergy_s05_s06.tscn — S-05 × S-06 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_synergy_s05_s06/build_synergy_s05_s06_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_synergy_s05_s06/test_synergy_s05_s06.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_synergy_s05_s06/SynergyS05S06TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Cut := preload("res://world/topology/BranchCutPlane3D.gd")
const Gauge := preload("res://world/topology/PhaseIndicator3D.gd")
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
	scene.name = "SynergyS05S06Testbed"
	scene.template_id = "synergy_s05_s06_testbed"
	scene.room_label = "Synergy S-05 x S-06 Spin & Revolving Door"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0f0e16")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("3a394c")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d0c6b8", 0.85)
	var floor_mat := Kit.finish("5c483a", 0.68, true)
	var vault_floor := Kit.finish("4b6b52", 0.80)
	var ceil_mat := Kit.finish("7e7870", 0.95)
	var opening := DOOR_W + 0.1

	# Atrium (0..10, 0..10) + Secret Vault (3.5..6.5, -3..0)
	kit.floor_room("atrium", 0.0, 0.0, 10.0, 10.0, floor_mat, ceil_mat)
	kit.floor_room("secret_vault", 3.5, -3.0, 6.5, 0.0, vault_floor, ceil_mat)
	kit.wall("N_Atrium", Vector2(0, 0), Vector2(10, 0), plaster, [[5.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Atrium", Vector2(0, 10), Vector2(10, 10), plaster)
	kit.wall("W_Atrium", Vector2(0, 0), Vector2(0, 10), plaster)
	kit.wall("E_Atrium", Vector2(10, 0), Vector2(10, 10), plaster)
	kit.wall("N_Vault", Vector2(3.5, -3.0), Vector2(6.5, -3.0), plaster)
	kit.wall("W_Vault", Vector2(3.5, -3.0), Vector2(3.5, 0.0), plaster)
	kit.wall("E_Vault", Vector2(6.5, -3.0), Vector2(6.5, 0.0), plaster)

	var shell := kit.group("Shell")
	kit.solid_box(shell, "AtriumPillar", Vector3(1.2, 3.2, 1.2), Vector3(5.0, 1.6, 6.0), Kit.finish("7d7870", 0.88))
	kit.put(shell, _omni("ffe6c4", 1.7, 13.0), "AtriumLight", Vector3(5.0, 2.8, 4.5))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "VaultLight", Vector3(5.0, 2.6, -1.5))

	var rooms := kit.group("Rooms")
	var atrium := kit.group("Atrium", rooms)

	# ── S-06 BranchCutPlane3D + PhaseIndicator3D ──
	var cut := Cut.new()
	cut.axis_id = "atrium"
	cut.modulus = 2
	cut.start_phase = 0
	cut.size = Vector2(4.4, 3.2)
	cut.hysteresis = 0.2
	kit.put(atrium, cut, "AtriumSpinCut", Vector3(7.8, 0.0, 6.0), 0.0)

	var gauge := Gauge.new()
	gauge.expression = "phase_atrium"
	gauge.style = Gauge.Style.ROTATE
	kit.put(atrium, gauge, "AtriumPhaseGauge", Vector3(5.0, 2.0, 5.35), 0.0)
	var needle := kit.mesh_box(gauge, "Needle", Vector3(0.06, 0.34, 0.04), Vector3(0.0, 0.0, 0.04), Kit.flat("c48df2", 1.4), false)
	gauge.needle = gauge.get_path_to(needle)

	# ── Combined FactSwitch3D requiring BOTH phase_atrium == 1 AND transit_layer_north_revolving == 1 ──
	var vault_sw := FactSwitch.new()
	vault_sw.expression = "phase_atrium == 1 and transit_layer_north_revolving == 1"
	vault_sw.variant_names = PackedStringArray(["Locked", "SecretOpen"])
	vault_sw.swap_unseen = false
	vault_sw.index = 0
	kit.put(atrium, vault_sw, "SecretVaultSwitch", Vector3(5.0, 0.0, 0.0))

	var locked := kit.put(vault_sw, Node3D.new(), "Locked") as Node3D
	kit.solid_box(locked, "SealedWall", Vector3(DOOR_W + 0.26, DOOR_H + 0.14, 0.24), Vector3(0.0, (DOOR_H + 0.14) * 0.5, 0.0), plaster)
	var open_v := kit.put(vault_sw, Node3D.new(), "SecretOpen") as Node3D
	kit.door_frame(open_v, DOOR_W, DOOR_H, 75.0)
	var ret_port := Port.new()
	ret_port.port_id = "vault_safe_port"
	ret_port.zone = "atrium"
	ret_port.leads_to = "secret_vault"
	ret_port.safe_exit = true
	kit.put(open_v, ret_port, "VaultSafePort")

	# ── S-05 Revolving Door Zone in front of North Vault ──
	var rev := TransitZone.new()
	rev.transit_id = "north_revolving"
	rev.mode = TransitZone.TransitMode.REVOLVING_DOOR
	rev.zone_radius = 1.6
	rev.dwell_thresholds = PackedFloat32Array([2.5, 5.5])
	kit.put(atrium, rev, "NorthRevolvingDoor", Vector3(5.0, 0.0, 2.2))
	rev.exit_switch_path = rev.get_path_to(vault_sw)
	rev.return_port_path = rev.get_path_to(ret_port)
	kit.mesh_box(rev, "BrassTriggerMat", Vector3(3.0, 0.03, 3.0), Vector3(0.0, 0.015, 0.0), Kit.flat("e0b248", 0.55), false)
	kit.mesh_box(rev, "LeftBrassPillar", Vector3(0.16, 2.4, 0.16), Vector3(-1.45, 1.2, 0.0), Kit.finish("8a622a", 0.4), false)
	kit.mesh_box(rev, "RightBrassPillar", Vector3(0.16, 2.4, 0.16), Vector3(1.45, 1.2, 0.0), Kit.finish("8a622a", 0.4), false)
	kit.enamel_sign(atrium, "RevolvingSign", "REVOLVING TRANSIT · DWELL 2.5s (L1) + LEAF 1", Vector3(5.0, 2.72, 0.14), 0.0, Vector2(3.3, 0.24), "3b2814", "ffe49a")

	# Anti-softlock blue Reset Bell in South-East corner (recovers from Layer 2 overshoot)
	kit.solid_box(atrium, "ResetStand", Vector3(0.45, 0.78, 0.45), Vector3(8.2, 0.39, 8.2), Kit.finish("5c422c", 0.7))
	var reset_bell := kit.mesh_box(atrium, "ResetBell", Vector3(0.12, 0.10, 0.12), Vector3(8.2, 0.83, 8.2), Kit.flat("6ec4e8", 1.1)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位联动关", "Reset synergy testbed", "syn_reset", Vector3(0.0, 0.10, 0.0))

	kit.rule_probe(atrium, "atrium", Vector3(5.0, 0.0, 3.8))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.8, 0.0, 8.0))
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
