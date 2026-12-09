extends SceneTree
## Builds levels/sandbox_rules_w3/test_wainscot_rule/test_wainscot_rule.tscn — C-02 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w3/test_wainscot_rule/build_wainscot_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w3/test_wainscot_rule/test_wainscot_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w3/test_wainscot_rule/WainscotRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Wainscot := preload("res://world/transaction/WainscotChain3D.gd")
const Ward := preload("res://world/transaction/OminousWard3D.gd")
const FactSw := preload("res://world/topology/FactSwitch3D.gd")

const DOOR_W := 1.4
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
	scene.name = "WainscotRuleTestbed"
	scene.template_id = "wainscot_rule_testbed"
	scene.room_label = "C-02 Auspicious Wainscot Chain"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0e0c14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("3c3448")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc7bc", 0.85)
	var tea_floor := Kit.finish("5c4f3d", 0.72, true)
	var study_floor := Kit.finish("43374d", 0.72, true)
	var ceil_mat := Kit.finish("75727a", 0.95)
	var opening := DOOR_W + 0.1

	# Left: Auspicious Tea Room (0..6, 0..8); Right: Sealed Study (6..13, 0..8)
	kit.floor_room("tea_room", 0.0, 0.0, 6.0, 8.0, tea_floor, ceil_mat)
	kit.floor_room("sealed_study", 6.0, 0.0, 13.0, 8.0, study_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(13, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(13, 8), plaster)
	kit.wall("W_Tea", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Study", Vector2(13, 0), Vector2(13, 8), plaster)
	# Partition wall at x=6 with two doorways: z=1.4 (wainscot corridor) and z=4.5 (direct trap door)
	kit.wall("Mid_Partition", Vector2(6, 0), Vector2(6, 8), plaster, [
		[1.4, opening, 0.0, DOOR_H + 0.05],
		[4.5, opening, 0.0, DOOR_H + 0.05],
	])

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffebc4", 1.7, 10.0), "TeaRoomLight", Vector3(3.0, 2.7, 4.0))
	kit.put(shell, _omni("b880e8", 1.4, 10.0), "StudyMistLight", Vector3(9.5, 2.7, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("WainscotHall", rooms)

	var evict := Marker3D.new()
	kit.put(hall, evict, "EvictMarker", Vector3(1.5, 0.0, 2.0))

	var chain := Wainscot.new()
	chain.chain_id = "study_rail"
	chain.points = PackedVector3Array([
		Vector3(1.5, 0.0, 0.6),
		Vector3(5.2, 0.0, 0.6),
		Vector3(7.2, 0.0, 0.6),
		Vector3(11.8, 0.0, 0.6),
		Vector3(11.8, 0.0, 4.0),
	])
	chain.start_zone_radius = 1.4
	chain.reach_radius = 1.15
	chain.coyote_seconds = 0.45
	chain.start_is_auspicious = true
	chain.bridge_segment_index = 1
	chain.bridge_closed = false
	kit.put(hall, chain, "StudyWainscotChain")

	var ward := Ward.new()
	ward.ward_id = "sealed_study"
	ward.box_size = Vector3(6.6, 3.2, 7.6)
	ward.box_offset = Vector3(0.0, 1.6, 0.0)
	ward.required_chain_id = "study_rail"
	ward.penalty_grace = 0.6
	kit.put(hall, ward, "SealedStudyWard", Vector3(9.5, 0.0, 4.0))
	ward.evict_marker = ward.get_path_to(evict)

	# Vault door at east wall inside Sealed Study: unlocks when ward_exempt_sealed_study is true
	var vault := FactSw.new()
	vault.expression = "ward_exempt_sealed_study"
	vault.variant_names = PackedStringArray(["Locked", "Unlocked"])
	vault.index = 0
	kit.put(hall, vault, "WardVaultDoor", Vector3(12.4, 0.0, 4.0))
	var v_lock := kit.put(vault, Node3D.new(), "Locked") as Node3D
	kit.solid_box(v_lock, "SealedVault", Vector3(0.4, 2.1, 1.4), Vector3(0.0, 1.05, 0.0), Kit.finish("4f365c", 0.5))
	var v_open := kit.put(vault, Node3D.new(), "Unlocked") as Node3D
	kit.solid_box(v_open, "OpenVault", Vector3(0.4, 0.4, 1.4), Vector3(0.0, 0.2, 0.0), Kit.finish("48a878", 0.5))

	kit.rule_probe(hall, "wainscot_hall", Vector3(3.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 4.0))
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
