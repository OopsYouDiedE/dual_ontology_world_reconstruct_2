extends SceneTree
## Builds levels/sandbox_rules_w4/test_dry_plate_rule/test_dry_plate_rule.tscn — M-02 single-mechanic testbed.
##   godot --headless --path . -s res://levels/sandbox_rules_w4/test_dry_plate_rule/build_dry_plate_rule_testbed.gd

const OUT := "res://levels/sandbox_rules_w4/test_dry_plate_rule/test_dry_plate_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox_rules_w4/test_dry_plate_rule/DryPlateRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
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
	scene.name = "DryPlateRuleTestbed"
	scene.template_id = "dry_plate_rule_testbed"
	scene.room_label = "M-02 Silver-Halide Dry Plate Studio"
	scene.lot_size = 20
	kit = Kit.new(scene, 3.2)
	kit.put(scene, LevelScript.new(), "Level")

	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("110e0b")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("40372d")
	we.ambient_light_energy = 0.45
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	var plaster := Kit.finish("cfc9bc", 0.85)
	var studio_floor := Kit.finish("4f463c", 0.72, true)
	var vault_floor := Kit.finish("426652", 0.78)
	var ceil_mat := Kit.finish("75706a", 0.95)
	var opening := DOOR_W + 0.1

	kit.floor_room("studio", 0.0, 0.0, 10.0, 8.0, studio_floor, ceil_mat)
	kit.floor_room("east_vault", 10.0, 2.0, 14.0, 6.0, vault_floor, ceil_mat)

	kit.wall("N_Studio", Vector2(0, 0), Vector2(10, 0), plaster)
	kit.wall("S_Studio", Vector2(0, 8), Vector2(10, 8), plaster)
	kit.wall("W_Studio", Vector2(0, 0), Vector2(0, 8), plaster)
	kit.wall("E_Studio", Vector2(10, 0), Vector2(10, 8), plaster, [[4.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("N_Vault", Vector2(10, 2), Vector2(14, 2), plaster)
	kit.wall("S_Vault", Vector2(10, 6), Vector2(14, 6), plaster)
	kit.wall("E_Vault", Vector2(14, 2), Vector2(14, 6), plaster)

	var shell := kit.group("Shell")
	kit.put(shell, _omni("ffdeb0", 1.7, 11.0), "StudioLight", Vector3(5.0, 2.7, 4.0))
	kit.put(shell, _omni("9effb8", 1.5, 6.0), "VaultLight", Vector3(12.0, 2.6, 4.0))

	var rooms := kit.group("Rooms")
	var hall := kit.group("DarkroomStudio", rooms)

	var knockback := Marker3D.new()
	kit.put(hall, knockback, "SafeKnockbackMarker", Vector3(7.5, 0.0, 4.0))

	var darkroom := PlateSrc.new()
	darkroom.source_id = "darkroom_tray"
	darkroom.is_darkroom_station = true
	kit.put(hall, darkroom, "DarkroomRecoatTray", Vector3(2.0, 0.0, 2.0))

	var src := PlateSrc.new()
	src.source_id = "arch_door_src"
	src.plate_kind = "door"
	src.is_darkroom_station = false
	kit.put(hall, src, "ArchDoorSource", Vector3(5.0, 0.0, 0.35))

	var wall := PlateWall.new()
	wall.wall_id = "dead_end_wall"
	wall.accepts_kind = "door"
	wall.exposure_duration = 15.0
	wall.aperture_bounds = Vector3(1.6, 2.4, 1.4)
	kit.put(hall, wall, "DeadEndTargetWall", Vector3(9.65, 0.0, 4.0))
	wall.eject_marker = wall.get_path_to(knockback)

	var door_sw := FactSw.new()
	door_sw.swap_unseen = false
	door_sw.expression = "plate_wall_open_dead_end_wall"
	door_sw.variant_names = PackedStringArray(["SolidWall", "ExposedDoor"])
	door_sw.index = 0
	kit.put(hall, door_sw, "ExposedDoorSwitch", Vector3(9.95, 0.0, 4.0))
	var sw_s := kit.put(door_sw, Node3D.new(), "SolidWall") as Node3D
	kit.solid_box(sw_s, "SolidBacking", Vector3(0.26, 2.34, 1.68), Vector3(0.0, 1.17, 0.0), Kit.finish("5c5246", 0.7))
	var sw_o := kit.put(door_sw, Node3D.new(), "ExposedDoor") as Node3D
	kit.solid_box(sw_o, "OpenThreshold", Vector3(0.18, 0.16, 1.3), Vector3(0.0, 0.08, 0.0), Kit.finish("f0d890", 0.5))

	kit.rule_probe(hall, "darkroom_studio", Vector3(5.0, 0.0, 6.2))

	var player := Player.new()
	kit.put(scene, player, "Player", Vector3(4.0, 0.0, 4.5))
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
