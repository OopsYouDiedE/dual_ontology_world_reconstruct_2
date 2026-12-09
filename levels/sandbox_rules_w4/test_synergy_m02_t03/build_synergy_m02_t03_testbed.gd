extends SceneTree
## Builds levels/sandbox_rules_w4/test_synergy_m02_t03/test_synergy_m02_t03.tscn — M-02 × T-03 synergy testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w4/test_synergy_m02_t03/build_synergy_m02_t03_testbed.gd

const OUT := "res://levels/sandbox_rules_w4/test_synergy_m02_t03/test_synergy_m02_t03.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w4/test_synergy_m02_t03/SynergyM02T03TestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Armillary := preload("res://world/temporal/CelestialArmillary3D.gd")
const PlateSrc := preload("res://world/matter/DryPlateSource3D.gd")
const PlateWall := preload("res://world/matter/PlateTargetWall3D.gd")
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
	scene.name = "SynergyM02T03Testbed"
	scene.template_id = "synergy_m02_t03_testbed"
	scene.room_label = "Synergy M-02 x T-03 Crypt Exposure"
	scene.lot_size = 22
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0c0d14")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("343648")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("ccc9c2", 0.85)
	var obs_floor := Kit.finish("46424c", 0.72, true)
	var crypt_floor := Kit.finish("2c3242", 0.65, true)
	var exit_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("6f707a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("observatory", 0.0, 0.0, 6.0, 8.0, obs_floor, ceil_mat)
	kit.floor_room("crypt", 6.0, 0.0, 13.0, 8.0, crypt_floor, ceil_mat)
	kit.floor_room("east_exit", 13.0, 2.0, 17.0, 6.0, exit_floor, ceil_mat)

	kit.wall("N_All", Vector2(0, 0), Vector2(13, 0), plaster)
	kit.wall("S_All", Vector2(0, 8), Vector2(13, 8), plaster)
	kit.wall("W_Obs", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("Mid_Crypt", Vector2(6, 0), Vector2(6, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Crypt", Vector2(13, 0), Vector2(13, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Exit", Vector2(13, 2), Vector2(17, 2), plaster)
	kit.wall("S_Exit", Vector2(13, 6), Vector2(17, 6), plaster)
	kit.wall("E_Exit", Vector2(17, 2), Vector2(17, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("d4d4ff", 1.6, 10.0), "ObsLight", Vector3(3.0, 2.7, 4.0))
	kit.put(shell, _omni("7d8ce0", 1.5, 10.0), "CryptLight", Vector3(9.5, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "ExitLight", Vector3(15.0, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("CryptExposure", rooms)

	var shaft := Marker3D.new()
	kit.put(hall, shaft, "EscapeShaftMarker", Vector3(1.5, 0.0, 4.0))
	var knockback := Marker3D.new()
	kit.put(hall, knockback, "CryptKnockback", Vector3(10.5, 0.0, 4.0))

	# T-03 CelestialArmillary3D + TidalStairsDoor
	var arm := Armillary.new()
	arm.armillary_id = "crypt_sky"
	arm.alignment_window = 180.0
	arm.closed_cycle = 60.0
	arm.start_aligned = false
	arm.crypt_bounds = Vector3(6.6, 3.2, 7.6)
	arm.crypt_offset = Vector3(6.5, 1.6, 0.0)
	kit.put(hall, arm, "CryptArmillary", Vector3(3.0, 0.0, 4.0))
	arm.escape_shaft_marker = arm.get_path_to(shaft)

	var stairs := FactSw.new()
	stairs.swap_unseen = false
	stairs.expression = "stars_aligned_crypt_sky"
	stairs.variant_names = PackedStringArray(["Submerged", "StairsOpen"])
	stairs.index = 0
	kit.put(hall, stairs, "TidalStairsDoor", Vector3(5.85, 0.0, 4.0))
	var st_sub := kit.put(stairs, Node3D.new(), "Submerged") as Node3D
	kit.solid_box(st_sub, "SubmergedRock", Vector3(0.34, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("3b445e", 0.65))
	var st_open := kit.put(stairs, Node3D.new(), "StairsOpen") as Node3D
	kit.solid_box(st_open, "OpenStairs", Vector3(0.25, 0.2, 1.3), Vector3(0.0, 0.1, 0.0), Kit.finish("f0d478", 0.5))

	# M-02 Darkroom + Door Source + Crypt Dead-End Target Wall
	var darkroom := PlateSrc.new()
	darkroom.source_id = "obs_darkroom"
	darkroom.is_darkroom_station = true
	kit.put(hall, darkroom, "ObsDarkroomTray", Vector3(1.5, 0.0, 1.8))

	var src := PlateSrc.new()
	src.source_id = "obs_door_src"
	src.plate_kind = "door"
	src.is_darkroom_station = false
	kit.put(hall, src, "ObsDoorSource", Vector3(4.2, 0.0, 0.35))

	var wall := PlateWall.new()
	wall.wall_id = "crypt_dead_wall"
	wall.accepts_kind = "door"
	wall.exposure_duration = 15.0
	kit.put(hall, wall, "CryptDeadTargetWall", Vector3(12.65, 0.0, 4.0))
	wall.eject_marker = wall.get_path_to(knockback)

	var shortcut := FactSw.new()
	shortcut.swap_unseen = false
	shortcut.expression = "plate_wall_open_crypt_dead_wall"
	shortcut.variant_names = PackedStringArray(["SolidWall", "ExposedDoor"])
	shortcut.index = 0
	kit.put(hall, shortcut, "CryptShortcutGate", Vector3(12.95, 0.0, 4.0))
	var sc_s := kit.put(shortcut, Node3D.new(), "SolidWall") as Node3D
	kit.solid_box(sc_s, "CryptSolid", Vector3(0.26, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("4a4854", 0.7))
	var sc_o := kit.put(shortcut, Node3D.new(), "ExposedDoor") as Node3D
	kit.solid_box(sc_o, "CryptShortcutOpen", Vector3(0.18, 0.16, 1.3), Vector3(0.0, 0.08, 0.0), Kit.finish("f0d890", 0.5))

	kit.rule_probe(hall, "crypt_exposure", Vector3(3.0, 0.0, 6.4))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(2.0, 0.0, 5.2))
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
