extends SceneTree
## Builds levels/sandbox_rules/test_media_rule/test_media_rule.tscn — I-03 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules/test_media_rule/build_media_rule_testbed.gd

const OUT := "res://levels/sandbox_rules/test_media_rule/test_media_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules/test_media_rule/MediaRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const MapBoard := preload("res://world/cognition/AnnotatedMapBoard3D.gd")
const WaxPlayer := preload("res://world/cognition/WaxCylinderPlayer3D.gd")
const MisSign := preload("res://world/cognition/MisleadingSign3D.gd")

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
	scene.name = "MediaRuleTestbed"
	scene.template_id = "media_rule_testbed"
	scene.room_label = "I-03 Unreliable Media Testbed"
	scene.lot_size = 18
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("120e0c")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("423832")
	we.ambient_light_energy = 0.44
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("d6cbb8", 0.85)
	var west_wall := Kit.finish("b8cfb9", 0.85)
	var east_wall := Kit.finish("784840", 0.88)
	var floor_mat := Kit.finish("5c4636", 0.68, true)
	var ceil_mat := Kit.finish("827b72", 0.95)
	var opening := DOOR_W + 0.1

	# Gallery (0..10, 0..8) + West Archive (-3.5..0, 2..6) + East Dead End (10..13.5, 2..6)
	kit.floor_room("gallery", 0.0, 0.0, 10.0, 8.0, floor_mat, ceil_mat)
	kit.floor_room("west_archive", -3.5, 2.0, 0.0, 6.0, Kit.finish("4b6b52", 0.80), ceil_mat)
	kit.floor_room("east_deadend", 10.0, 2.0, 13.5, 6.0, Kit.finish("5c3632", 0.85), ceil_mat)

	kit.wall("N_Gal", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Gal", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Gal", Vector2(0, 0), Vector2(0, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Gal", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_West", Vector2(-3.5, 2), Vector2(0, 2), west_wall)
	kit.wall("S_West", Vector2(-3.5, 6), Vector2(0, 6), west_wall)
	kit.wall("W_West", Vector2(-3.5, 2), Vector2(-3.5, 6), west_wall)
	kit.wall("N_East", Vector2(10, 2), Vector2(13.5, 2), east_wall)
	kit.wall("S_East", Vector2(10, 6), Vector2(13.5, 6), east_wall)
	kit.wall("E_East", Vector2(13.5, 2), Vector2(13.5, 6), east_wall)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffe6c4", 1.8, 12.0), "GalleryLight", Vector3(5.0, 2.8, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "WestArchiveLight", Vector3(-1.8, 2.6, 4.0))
	kit.put(shell, _omni("ff8a7a", 1.4, 6.0), "EastTrapLight", Vector3(11.8, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var gal := kit.group("Gallery", rooms)

	# ── 1. AnnotatedMapBoard3D on South-West wall/desk ──
	var map_b := MapBoard.new()
	map_b.map_id = "wing_map"
	map_b.printed_label = "PRINTED INK: EAST DOOR (OUTDATED)"
	map_b.pencil_truth_label = "CREASE & PENCIL: WEST ARCHIVE (TRUE)"
	kit.put(gal, map_b, "WingMapBoard", Vector3(3.0, 1.55, 7.74), PI)
	kit.mesh_box(map_b, "MapBacking", Vector3(2.30, 0.98, 0.06), Vector3.ZERO, Kit.finish("c9bfa6", 0.9))

	# ── 2. WaxCylinderPlayer3D on South-East table (>= 0.95m spacing from Damp Cloth) ──
	kit.furniture(gal, "PhonoTable", "pedestal_desk", Vector3(7.0, 0.0, 7.2), PI, {"width": 2.2, "depth": 0.65, "height": 0.78})
	var wax := WaxPlayer.new()
	wax.cylinder_id = "tape_01"
	wax.safe_replay_limit = 3
	kit.put(gal, wax, "ArchivistWaxPlayer", Vector3(7.35, 0.80, 7.2), PI)
	kit.mesh_box(wax, "PhonoBox", Vector3(0.42, 0.20, 0.32), Vector3(0.0, 0.10, 0.0), Kit.finish("5c3d24", 0.65, true))
	kit.mesh_box(wax, "WaxRoller", Vector3(0.24, 0.10, 0.10), Vector3(-0.04, 0.25, 0.0), Kit.flat("d96b52", 0.5), false)
	kit.mesh_box(wax, "DampCloth", Vector3(0.20, 0.04, 0.18), Vector3(0.95, 0.02, 0.0), Kit.flat("8cc8e8", 0.6), false)

	# ── 3. MisleadingSign3D on North Wall (flips unseen when wax_polluted_tape_01 is true!) ──
	var sign := MisSign.new()
	sign.sign_id = "fork_sign"
	sign.pollution_expression = "wax_polluted_tape_01"
	sign.clean_text = "← WEST ARCHIVE (SAFE EXIT)"
	sign.polluted_text = "→ EAST DOOR (SAFE EXIT)"
	sign.swap_unseen = true
	kit.put(gal, sign, "CorridorForkSign", Vector3(5.0, 1.85, 0.14), 0.0)

	# Clear destination plaques
	kit.enamel_sign(gal, "WestPlaque", "WEST ARCHIVE (TRUE)", Vector3(-3.36, 2.0, 4.0), PI * 0.5, Vector2(2.0, 0.26), "1d4a2c", "d4ffe0")
	kit.enamel_sign(gal, "EastPlaque", "EAST DEAD END (TRAP)", Vector3(13.36, 2.0, 4.0), -PI * 0.5, Vector2(2.1, 0.26), "5e1d1d", "ffd4cc")

	var reset_bell := kit.mesh_box(gal, "ResetBell", Vector3(0.10, 0.08, 0.10), Vector3(7.90, 0.84, 7.2), Kit.flat("6ec4e8", 0.8)) as Node3D
	kit.interactable(reset_bell, "reset_bell", "复位铃", "Reset bell", "复位测试关", "Reset testbed", "i03_reset", Vector3(0.0, 0.08, 0.0))

	# Rule probe
	kit.rule_probe(gal, "gallery", Vector3(5.0, 0.0, 4.0))

	# Player
	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(5.0, 0.0, 4.5))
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
