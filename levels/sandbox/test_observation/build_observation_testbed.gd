extends SceneTree
## Builds levels/sandbox/test_observation/test_observation.tscn — the observation-hold testbed: one room where
## every holder of the mechanic can be tried on its own (spec: docs/design/observation-hold.md).
##   Godot --headless --path . -s levels/sandbox/test_observation/build_observation_testbed.gd
##
## Plan (x → east, z → south; walls 0.2 m on the lines; 3 m ceiling):
##   room      x 0–10, z 0–8. The door that can be a wall in the north wall at x 5 (1.0 × 2.1 m),
##             a short corridor behind it (x 4–6, z -3–0).
##   desk      x 3, z 1.6: the desk lamp (holds the door from 2.6 m), a tray with a holed coin,
##             a shelf with a wedge, the reset bell.
##   work lamp ceiling x 3, z 3.5: glow only (lets you see, holds nothing), reach 5.5 m. The east
##             end past that reach stays dark: the chair there drifts even while you stare at it.
##   mirror    on the east wall at z 2.0, pane centre 1.35 m: from the floor mark at (5, 4) facing
##             east it shows the door behind you. The beam lamp beside it (off at start) folds its
##             light over the same mirror onto the door.
##   start     x 5, z 6.5 facing the door.

const OUT := "res://levels/sandbox/test_observation/test_observation.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/test_observation/ObservationTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Director := preload("res://gameplay/observation/ObservationDirector.gd")

const ROOM := Vector2(10.0, 8.0)
const DOOR_X := 5.0
const DOOR_W := 1.0
const DOOR_H := 2.1
const DESK := Vector3(3.0, 0.0, 1.6)
const MIRROR := Vector3(9.88, 0.0, 2.0)
const MIRROR_Y := 1.35
const MIRROR_MARK := Vector3(5.0, 0.0, 4.0)

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "ObservationTestbed"
	scene.template_id = "observation_testbed"
	scene.room_label = "Observation Testbed"
	scene.lot_size = 14
	kit = Kit.new(scene, 3.0)
	kit.put(scene, LevelScript.new(), "Level")
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("06080c")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("1a2230")
	we.ambient_light_energy = 0.18
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	# ── shell ──
	var plaster: Material = Kit.finish("8a8577", 0.9)
	var floor_mat: Material = Kit.finish("4d3a2c", 0.65, true)
	var ceil_mat: Material = Kit.finish("6b675e", 0.95)
	kit.floor_room("room", 0, 0, ROOM.x, ROOM.y, floor_mat, ceil_mat)
	kit.floor_room("corridor", DOOR_X - 1.0, -3.0, DOOR_X + 1.0, 0.0, floor_mat, ceil_mat)
	kit.wall("N_Room", Vector2(0, 0), Vector2(ROOM.x, 0), plaster, [[DOOR_X, DOOR_W + 0.1, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Room", Vector2(0, ROOM.y), Vector2(ROOM.x, ROOM.y), plaster)
	kit.wall("W_Room", Vector2(0, 0), Vector2(0, ROOM.y), plaster)
	var east: Node3D = kit.wall("E_Room", Vector2(ROOM.x, 0), Vector2(ROOM.x, ROOM.y), plaster)
	kit.wall("W_Corridor", Vector2(DOOR_X - 1.0, -3.0), Vector2(DOOR_X - 1.0, 0), plaster)
	kit.wall("E_Corridor", Vector2(DOOR_X + 1.0, -3.0), Vector2(DOOR_X + 1.0, 0), plaster)
	kit.wall("N_Corridor", Vector2(DOOR_X - 1.0, -3.0), Vector2(DOOR_X + 1.0, -3.0), plaster)
	# A cold bulb in the corridor: you can tell open door from wall by the light through it.
	var cold := OmniLight3D.new()
	cold.light_color = Color("9fb6d6")
	cold.light_energy = 0.6
	cold.omni_range = 3.0
	cold.shadow_enabled = false
	kit.put(scene, cold, "CorridorBulb", Vector3(DOOR_X, 2.6, -1.8))

	var obs := kit.group("Observation")
	# ── the door that can be a wall ──
	var door: Dictionary = kit.door_sector(obs, "testbed_door", Vector3(DOOR_X, 0, 0), 0.0, DOOR_W, DOOR_H, plaster, {"drift": 20.0, "closed": 2.5})
	var evict := kit.put(obs, Marker3D.new(), "DoorEvict", Vector3(DOOR_X + 0.9, 0, 0.9)) as Node3D
	door.sector.evict_marker = door.sector.get_path_to(evict)
	# Floor mark in front of the door (the doorway clearance shows where you would be in the way).
	kit.mesh_box(obs, "DoorwayMark", Vector3(DOOR_W + 0.1, 0.004, 0.5), Vector3(DOOR_X, 0.003, 0.0), Kit.flat("5b4f3d"), false)

	# ── desk: lamp, tray (coin), shelf (wedge), reset bell ──
	kit.furniture(kit.group("Furniture"), "Desk", "pedestal_desk", DESK, 0.0, {"width": 1.4, "depth": 0.7, "height": 0.76}, "walnut_matte", Vector2(1.4, 0.7))
	kit.switch_lamp(obs, "desk_lamp", DESK + Vector3(-0.45, 1.12, -0.1), ["台灯", "Desk lamp"],
		{"hold": 3.5, "glow": 7.0, "energy": 1.8, "range": 7.0, "bulb": 0.045, "shade": Vector3(0.22, 0.12, 0.22), "shade_y": 0.07})
	kit.mesh_box(obs.get_node("DeskLamp"), "Stem", Vector3(0.03, 0.34, 0.03), Vector3(0, -0.19, 0), Kit.flat("5b4a35"))
	kit.mesh_box(obs, "Tray", Vector3(0.18, 0.015, 0.12), DESK + Vector3(0.2, 0.768, 0.15), Kit.flat("6d5a3a"))
	kit.pin_socket(obs, "tray", DESK + Vector3(0.2, 0.776, 0.15), "coin", true, 0.0, ["托盘", "Tray"])
	kit.pin_socket(obs, "shelf", DESK + Vector3(0.55, 0.776, 0.12), "wedge", true, 0.0, ["桌角", "Desk corner"])
	var bell := kit.mesh_box(obs, "ResetBell", Vector3(0.08, 0.06, 0.08), DESK + Vector3(-0.1, 0.8, 0.22), Kit.flat("b08d57")) as Node3D
	kit.interactable(bell, "reset_bell", "复位铃", "Reset bell", "复位房间", "Reset the room", "obs_reset", Vector3(0, 0.05, 0))

	# ── ceiling work lamp: glow only ──
	kit.switch_lamp(obs, "work_lamp", Vector3(3.0, 2.85, 3.5), ["顶灯", "Work light"],
		{"switchable": false, "hold": 0.0, "glow": 5.5, "energy": 0.55, "range": 5.5, "color": "c9d4de", "shadow": false, "bulb": 0.06})

	# ── chair in the dark east end ──
	var chair: Dictionary = kit.sector(obs, "dark_chair", Vector3(9.0, 0, 7.0), PackedStringArray(["ByWall", "Turned"]),
		{"drift": 6.0, "closed": 2.0, "sample_size": Vector3(1.6, 1.0, 1.2), "sample_offset": Vector3(0, 0.5, 0), "nudge": Vector3(0.04, 0, -0.04), "twist": 6.0})
	kit.furniture(chair.ByWall, "Chair", "high_back_chair", Vector3(0.45, 0, 0.35), PI, {}, "", Vector2(0.5, 0.5))
	kit.furniture(chair.Turned, "Chair", "high_back_chair", Vector3(-0.4, 0, -0.3), deg_to_rad(-60.0), {}, "", Vector2(0.5, 0.5))

	# ── mirror and the beam lamp that folds over it ──
	var mirror: Node3D = kit.relay_mirror(obs, "east_mirror", MIRROR, -PI * 0.5, MIRROR_Y, Vector2(0.6, 1.5), [east])
	kit.mesh_box(obs, "MirrorMark", Vector3(0.5, 0.004, 0.5), MIRROR_MARK + Vector3(0, 0.003, 0), Kit.flat("4d5a66"), false)
	# Beam lamp on a stand: on the line from the door's image behind the glass through the pane
	# centre, so its folded beam lands on the door (6.8 m folded, holds out to 7.5 m).
	var glass_c := Vector3(MIRROR.x, MIRROR_Y, MIRROR.z)
	var door_image := Vector3(2.0 * glass_c.x - DOOR_X, 1.05, 0.11)
	var beam_pos := glass_c + (door_image.direction_to(glass_c)) * 1.5
	kit.switch_lamp(obs, "beam_lamp", beam_pos, ["射灯", "Beam lamp"],
		{"lit": false, "spot_deg": 14.0, "hold": 7.5, "glow": 10.0, "energy": 4.0, "range": 9.0, "aim": glass_c, "color": "ffe2b0", "bulb": 0.04})
	kit.mesh_box(obs, "BeamStand", Vector3(0.05, beam_pos.y, 0.05), Vector3(beam_pos.x, beam_pos.y / 2, beam_pos.z), Kit.flat("2e2b27"))

	# ── loose things (set down by the door if they would be walled in) ──
	var case_body: StaticBody3D = kit.solid_box(obs, "Suitcase", Vector3(0.55, 0.38, 0.22), Vector3(6.6, 0.19, 1.3), Kit.flat("5e3f2a"))
	case_body.add_to_group(&"observation_loose_item", true)

	# ── director and the player ──
	var dir = Director.new()
	kit.put(scene, dir, "ObservationDirector")
	var player = Player.new()
	kit.put(scene, player, "Player", Vector3(DOOR_X, 0, 6.5))
	print("mirror %s, beam %s" % [mirror.position, beam_pos])

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])
