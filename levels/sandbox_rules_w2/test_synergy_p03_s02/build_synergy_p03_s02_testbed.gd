extends SceneTree
## Builds levels/sandbox_rules_w2/test_synergy_p03_s02/test_synergy_p03_s02.tscn — P-03 × S-02 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w2/test_synergy_p03_s02/build_synergy_p03_s02_testbed.gd

const OUT := "res://levels/sandbox_rules_w2/test_synergy_p03_s02/test_synergy_p03_s02.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w2/test_synergy_p03_s02/SynergyP03S02TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")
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
	scene.name = "SynergyP03S02Testbed"
	scene.template_id = "synergy_p03_s02_testbed"
	scene.room_label = "Synergy P-03 x S-02 Quantum Substitute"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0d0d12")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("363a47")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d0c6b6", 0.85)
	var floor_mat := Kit.finish("5c4738", 0.68, true)
	var exit_floor := Kit.finish("4b6b52", 0.80)
	var ceil_mat := Kit.finish("7e7870", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("hall", 0.0, 0.0, 10.0, 9.0, floor_mat, ceil_mat)
	kit.floor_room("east_exit", 10.0, 3.0, 13.0, 6.0, exit_floor, ceil_mat)
	kit.wall("N_Hall", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Hall", Vector2(0, 9), Vector2(10, 9), plaster)
	kit.wall("W_Hall", Vector2(0, 0), Vector2(0, 9), plaster)
	kit.wall("E_Hall", Vector2(10, 0), Vector2(10, 9), plaster, [[4.5, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(10, 3), Vector2(13, 3), plaster)
	kit.wall("S_Exit", Vector2(10, 6), Vector2(13, 6), plaster)
	kit.wall("E_Exit", Vector2(13, 3), Vector2(13, 6), plaster)

	var shell := kit.group("Shell")
	var hall_light := kit.put(shell, _omni("ffe6c4", 1.7, 12.0), "HallLight", Vector3(5.0, 2.8, 4.5)) as OmniLight3D
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(11.5, 2.6, 4.5))

	var rooms := kit.group("Rooms")
	var hall := kit.group("Hall", rooms)

	# Safe exit so S-02 QuantumConnectivity passes cleanly
	kit.portal(hall, "east_safe_exit", Vector3(10.0, 0.0, 4.5), -PI * 0.5, "hall", "east_exit", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})

	# Non-anchoring ceiling glow so looking at north_alcove registers S-02 gaze
	kit.switch_lamp(hall, "hall_glow", Vector3(5.0, 2.85, 3.0), ["大厅灯", "Hall light"], {
		"switchable": false, "hold": 0.0, "glow": 7.5, "energy": 0.6, "range": 8.0, "color": "ffe6bd", "shadow": false, "bulb": 0.06,
	})

	# ── S-02 North Quantum Alcove carrying the medium (2) Quantum Globe ──
	kit.solid_box(hall, "AlcoveTable", Vector3(1.2, 0.78, 0.7), Vector3(5.0, 0.39, 0.9), Kit.finish("5c422c", 0.7))
	var alcove: Dictionary = kit.sector(hall, "north_alcove", Vector3(5.0, 0.80, 0.9), PackedStringArray(["Present", "Empty"]), {
		"yaw": 0.0, "drift": 2.5, "closed": 1.5,
		"sample_size": Vector3(0.8, 0.8, 0.6),
		"sample_offset": Vector3(0.0, 0.3, 0.0),
		"nudge": Vector3.ZERO, "twist": 0.0,
	})
	var globe := VolProp.new()
	globe.prop_id = "quantum_globe"
	globe.volume_class = "medium"
	globe.title_zh = "量子铜地球仪"
	globe.title_en = "Quantum Brass Globe"
	kit.put(alcove.Present, globe, "QuantumGlobe", Vector3(0.0, 0.02, 0.0))
	kit.mesh_box(globe, "GlobeMesh", Vector3(0.26, 0.26, 0.26), Vector3(0.0, 0.13, 0.0), Kit.flat("5ec8e5", 1.2), false)
	kit.quantum(alcove.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 2.5, "zone": "hall"})

	# North-left SwitchLamp3D + QuantumAnchor3D targeting north_alcove (visible right from spawn)
	var anchor_lamp: Node3D = kit.switch_lamp(hall, "alcove_anchor_lamp", Vector3(3.1, 2.0, 0.24), ["壁龛锚定灯", "Alcove anchor lamp"], {
		"lit": false, "hold": 0.0, "glow": 3.5, "energy": 1.5, "range": 4.5, "color": "7ce0ff",
		"bulb": 0.06, "shade": Vector3(0.16, 0.10, 0.16), "shade_y": 0.06,
	})
	(anchor_lamp.get_node("Switch") as Node3D).position = Vector3(0.0, -0.85, 0.05)
	kit.mesh_box(anchor_lamp, "SwitchBox", Vector3(0.24, 0.34, 0.14), Vector3(0.0, -0.85, -0.08), Kit.finish("323b45", 0.5))
	kit.mesh_box(anchor_lamp, "SwitchLever", Vector3(0.12, 0.05, 0.12), Vector3(0.0, -0.85, 0.03), Kit.flat("e8c468", 0.9), false)
	kit.anchor(hall, "alcove_hold", Vector3(3.1, 2.35, 0.22), Anchor.Mode.LIGHT_CIRCUIT, [alcove.sector], {"lamp": anchor_lamp})
	kit.enamel_sign(hall, "AnchorSwitchSign", "ALCOVE ANCHOR SWITCH", Vector3(3.1, 2.58, 0.14), 0.0, Vector2(2.05, 0.24), "19384a", "a8e8ff")
	kit.enamel_sign(hall, "AlcoveSign", "QUANTUM ALCOVE · ANCHOR BEFORE MOVING", Vector3(6.2, 2.58, 0.14), 0.0, Vector2(3.1, 0.24), "3b2814", "ffe49a")
	kit.enamel_sign(hall, "EastExitSign", "EAST SAFE EXIT", Vector3(9.86, 2.65, 4.5), -PI * 0.5, Vector2(1.5, 0.24), "1d4a2c", "d4ffe0")

	# ── P-03 South Core Slot (req=2) holding the Core Key Box (medium=2) ──
	var vz := VolZone.new()
	vz.zone_id = "hall_anomaly"
	vz.bounds_size = Vector3(10.0, 3.2, 9.0)
	vz.bounds_offset = Vector3(0.0, 1.6, 0.0)
	kit.put(hall, vz, "HallAnomalyZone", Vector3(5.0, 0.0, 4.5))
	vz.target_lights = [vz.get_path_to(hall_light)]

	kit.solid_box(hall, "CorePedestal", Vector3(0.9, 0.78, 0.9), Vector3(5.0, 0.39, 7.6), Kit.finish("5c422c", 0.7))
	var slot := VolSlot.new()
	slot.slot_id = "core_slot"
	slot.required_units = 2
	slot.slot_radius = 0.85
	slot.cavity_grace = 6.0
	slot.debt_on_collapse = 2
	kit.put(hall, slot, "CoreVolumeSlot", Vector3(5.0, 0.80, 7.6))

	var key_box := VolProp.new()
	key_box.prop_id = "core_key_box"
	key_box.volume_class = "medium"
	key_box.title_zh = "核心钥匙匣"
	key_box.title_en = "Core Key Box"
	key_box.is_key_objective = true
	kit.put(hall, key_box, "CoreKeyBox", Vector3(5.0, 0.88, 7.6))
	kit.mesh_box(key_box, "BoxMesh", Vector3(0.26, 0.22, 0.24), Vector3(0.0, 0.11, 0.0), Kit.flat("ffd24a", 1.3), false)

	# Anti-softlock blue Reset Bell well away from CorePedestal
	kit.solid_box(hall, "ResetStand", Vector3(0.45, 0.78, 0.45), Vector3(8.2, 0.39, 7.6), Kit.finish("5c422c", 0.7))
	var reset_bell := kit.mesh_box(hall, "ResetBell", Vector3(0.12, 0.10, 0.12), Vector3(8.2, 0.83, 7.6), Kit.flat("6ec4e8", 1.1)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位联动关", "Reset synergy testbed", "syn_reset", Vector3(0.0, 0.10, 0.0))

	kit.rule_probe(hall, "hall", Vector3(5.0, 0.0, 4.5))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 4.8))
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
