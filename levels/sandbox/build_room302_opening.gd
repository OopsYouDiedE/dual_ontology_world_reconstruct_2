extends SceneTree
## Builds levels/sandbox/room302_opening.tscn — the opening whitebox: the hotel lobby counter and
## room 302 with north_corridor outside its door (story: Room302OpeningLevel.gd).
##   Godot --headless --path . -s levels/sandbox/build_room302_opening.gd
##
## Plan (x → east, z → south; walls 0.2 m on the lines). The lobby and the room are not joined:
## the walk upstairs is skipped (a fade).
##   lobby          x 20–28, z 0–8, 3.4 m: the counter (reception desk) across the north end,
##                  key pigeonholes on the wall behind it, the manager (whitebox figure), a
##                  triple candle and the guest's spot at the south door.
##   room 302       x 0–4.4, z 0–5.6, 2.7 m. Door in the north wall at x 0.9 (0.9 × 2.05 m) —
##                  the one thing in the room that can change. Bed with its head on the east
##                  wall, bedside cabinet north of it with the lamp (holds the door from 3.65 m),
##                  the half slip and an ashtray (the holed coin) beside it. Window in the south
##                  wall at x 3.3: street glow (lets you see, holds nothing) and a wedge in its
##                  sash. Washstand on the south wall at x 1.4 with a mirror over it: standing at
##                  MirrorSpot you see the door behind you in it.
##   north_corridor x -1–6, z -2.2–0, 2.7 m: the way on.

const OUT := "res://levels/sandbox/room302_opening.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/Room302OpeningLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Director := preload("res://gameplay/observation/ObservationDirector.gd")
const Rug := preload("res://world/hall/props/HallRug3D.gd")

const ROOM := Vector2(4.4, 5.6)
const H := 2.7
const DOOR_X := 0.9
const DOOR_W := 0.9
const DOOR_H := 2.05
const CABINET := Vector3(4.05, 0.0, 1.95)
const LAMP := Vector3(4.05, 0.93, 1.95)
const WINDOW_X := 3.3
const WASH := Vector3(1.4, 0.0, 5.22)
const MIRROR := Vector3(1.4, 0.0, 5.47)
const MIRROR_Y := 1.45
const MIRROR_PANE := Vector2(0.55, 0.7)
const EYE_Y := 1.6
const LOBBY := Rect2(20, 0, 8, 8)
const LOBBY_H := 3.4
const COUNTER := Vector3(24.0, 0.0, 2.3)
const COUNTER_TOP := 1.08

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "Room302Opening"
	scene.template_id = "room302_opening"
	scene.room_label = "Room 302"
	scene.lot_size = 30
	kit = Kit.new(scene, H)
	kit.put(scene, LevelScript.new(), "Level")
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("05070b")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("141a26")
	we.ambient_light_energy = 0.12
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")
	_lobby()
	_room()
	_corridor()
	kit.put(scene, Director.new(), "ObservationDirector")
	kit.put(scene, Player.new(), "Player", Vector3(LOBBY.position.x + 4.0, 0, 7.2))
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

# ── Act 1: the lobby counter ─────────────────────────────────────────────────

func _lobby() -> void:
	var lobby := kit.group("Lobby")
	var x0 := LOBBY.position.x
	var x1 := LOBBY.end.x
	var z1 := LOBBY.end.y
	var paper: Material = Kit.finish("7b2f2a", 0.85)
	var floor_mat: Material = Kit.finish("3f2c22", 0.6, true)
	var ceil_mat: Material = Kit.finish("5a4b3c", 0.95)
	kit.height = LOBBY_H
	kit.floor_room("lobby", x0, 0, x1, z1, floor_mat, ceil_mat)
	kit.wall("N_Lobby", Vector2(x0, 0), Vector2(x1, 0), paper)
	kit.wall("S_Lobby", Vector2(x0, z1), Vector2(x1, z1), paper, [[4.0, 1.6, 0.0, 2.6]])
	kit.wall("W_Lobby", Vector2(x0, 0), Vector2(x0, z1), paper)
	kit.wall("E_Lobby", Vector2(x1, 0), Vector2(x1, z1), paper)
	kit.height = H
	# Night beyond the street door.
	kit.mesh_box(lobby, "Street", Vector3(3.0, 3.0, 0.02), Vector3(x0 + 4.0, 1.5, z1 + 0.6), Kit.flat("1b2433", 0.6), false)
	var rug := Rug.new()
	rug.size = Vector2(2.2, 4.0)
	rug.material_key = "runner"
	kit.put(lobby, rug, "Runner", Vector3(COUNTER.x, 0, 5.2))
	var counter := kit.group("Counter", lobby)
	counter.position = COUNTER
	kit.furniture(counter, "Desk", "reception_desk", Vector3.ZERO, PI, {"width": 2.35, "depth": 0.95, "height": COUNTER_TOP}, "", Vector2(2.35, 0.95))
	# Pigeonholes for the keys on the wall behind (whitebox).
	var holes := kit.group("Pigeonholes", lobby)
	var wood: Material = Kit.finish("4a3020", 0.6, true)
	kit.mesh_box(holes, "Back", Vector3(1.8, 1.0, 0.25), Vector3(COUNTER.x, 1.75, 0.23), wood)
	for r in 3:
		for c in 6:
			kit.mesh_box(holes, "Hole%d%d" % [r, c], Vector3(0.24, 0.26, 0.04), Vector3(COUNTER.x - 0.75 + c * 0.3, 1.43 + r * 0.32, 0.37), Kit.flat("1d140e"), false)
	kit.mesh_box(holes, "Key302", Vector3(0.03, 0.12, 0.01), Vector3(COUNTER.x - 0.15, 1.75, 0.39), Kit.flat("b08d57"), false)
	# The manager (whitebox figure, 1.76 m, 6.5 heads) behind the counter, facing the guest.
	var manager := kit.put(lobby, Node3D.new(), "Manager", Vector3(COUNTER.x + 0.25, 0, COUNTER.z - 0.85), PI) as Node3D
	var suit: Material = Kit.flat("2a2d33")
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.21
	cap.height = 1.5
	cap.material = suit
	body.mesh = cap
	kit.put(manager, body, "Body", Vector3(0, 0.75, 0))
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.115
	hs.height = 0.27
	hs.material = Kit.flat("b89a82")
	head.mesh = hs
	kit.put(manager, head, "Head", Vector3(0, 1.62, 0))
	kit.interactable(manager, "manager", "前台", "Front desk", "登记入住", "Check in", "check_in", Vector3(0, 1.3, 0), "Interactable", Vector3(2.2, 3.0, 6.0))
	# On the counter: the candle, the slip (two halves, one goes to the flame), the cigarette's ember.
	var top := COUNTER_TOP
	var candle = Kit.Furniture.new()
	candle.glb = "brass_candle_triple"
	candle.uniform_scale = 0.3
	kit.put(counter, candle, "Candle", Vector3(0.75, top, 0.15), 0.3)
	var flare := OmniLight3D.new()
	flare.light_color = Color("ff9a3c")
	flare.light_energy = 0.0
	flare.omni_range = 2.5
	flare.shadow_enabled = false
	kit.put(candle, flare, "Flare", Vector3(0, 0.14, 0))
	var warm := OmniLight3D.new()
	warm.light_color = Color("ffc98a")
	warm.light_energy = 0.6
	warm.omni_range = 3.0
	warm.shadow_enabled = false
	kit.put(candle, warm, "CandleGlow", Vector3(0, 0.13, 0))
	var slip := kit.put(counter, Node3D.new(), "Slip", Vector3(0.05, top + 0.002, 0.2), deg_to_rad(-8.0)) as Node3D
	slip.visible = false
	var paper_mat: Material = Kit.flat("e9dfc8")
	kit.put(slip, Node3D.new(), "Kept", Vector3(-0.026, 0, 0))
	kit.mesh_box(slip.get_node("Kept"), "Half", Vector3(0.05, 0.001, 0.18), Vector3.ZERO, paper_mat, false)
	kit.put(slip, Node3D.new(), "Burnt", Vector3(0.026, 0, 0))
	kit.mesh_box(slip.get_node("Burnt"), "Half", Vector3(0.05, 0.001, 0.18), Vector3.ZERO, paper_mat, false)
	var ember := kit.put(counter, Node3D.new(), "Ember", Vector3(-0.2, top + 0.32, 0.95)) as Node3D
	var em := MeshInstance3D.new()
	var es := SphereMesh.new()
	es.radius = 0.006
	es.height = 0.012
	es.material = Kit.flat("ff5a1a", 6.0)
	em.mesh = es
	kit.put(ember, em, "Tip")
	var ember_light := OmniLight3D.new()
	ember_light.light_color = Color("ff6a2a")
	ember_light.light_energy = 0.35
	ember_light.omni_range = 0.6
	ember_light.shadow_enabled = false
	kit.put(ember, ember_light, "Glow")
	ember.visible = false
	# Lobby light: a warm hanging lamp over the counter, a dim one by the door.
	var hang := OmniLight3D.new()
	hang.light_color = Color("ffd39a")
	hang.light_energy = 1.3
	hang.omni_range = 6.5
	hang.shadow_enabled = true
	kit.put(lobby, hang, "CounterLamp", Vector3(COUNTER.x, 2.9, COUNTER.z + 0.6))
	var door_lamp := OmniLight3D.new()
	door_lamp.light_color = Color("c6b090")
	door_lamp.light_energy = 0.4
	door_lamp.omni_range = 4.0
	door_lamp.shadow_enabled = false
	kit.put(lobby, door_lamp, "DoorLamp", Vector3(x0 + 4.0, 2.6, z1 - 0.8))
	kit.furniture(lobby, "Bench", "bench", Vector3(x0 + 0.6, 0, 5.5), PI * 0.5)
	kit.furniture(lobby, "Plant", "potted_plant", Vector3(x1 - 0.6, 0, 6.8))
	# The guest's eye over the counter (first person: the slip, the candle, the manager's hands).
	var cam := Camera3D.new()
	cam.fov = 52.0
	kit.put(lobby, cam, "CounterCam", COUNTER + Vector3(-0.15, 1.6, 1.25))
	cam.basis = Basis.looking_at(COUNTER + Vector3(0.15, top + 0.15, -0.2) - cam.position, Vector3.UP)

# ── Acts 2–4: room 302 ───────────────────────────────────────────────────────

func _room() -> void:
	var room := kit.group("Room302")
	var paper: Material = Kit.finish("6f6a5c", 0.9)
	var floor_mat: Material = Kit.finish("4a3628", 0.62, true)
	var ceil_mat: Material = Kit.finish("5f5a50", 0.95)
	kit.floor_room("room302", 0, 0, ROOM.x, ROOM.y, floor_mat, ceil_mat)
	kit.wall("N_302", Vector2(0, 0), Vector2(ROOM.x, 0), paper, [[DOOR_X, DOOR_W + 0.1, 0.0, DOOR_H + 0.05]])
	kit.wall("S_302", Vector2(0, ROOM.y), Vector2(ROOM.x, ROOM.y), paper, [[WINDOW_X, 1.1, 0.9, 2.2]])
	kit.wall("W_302", Vector2(0, 0), Vector2(0, ROOM.y), paper)
	kit.wall("E_302", Vector2(ROOM.x, 0), Vector2(ROOM.x, ROOM.y), paper)
	var obs := kit.group("Observation", room)
	# The door — the only thing in 302 that can change.
	var door: Dictionary = kit.door_sector(obs, "room302_door", Vector3(DOOR_X, 0, 0), 0.0, DOOR_W, DOOR_H, paper,
		{"drift": 24.0, "closed": 3.0, "leaf_open_deg": 0.0})
	var evict := kit.put(obs, Marker3D.new(), "DoorEvict", Vector3(DOOR_X + 0.8, 0, 0.9)) as Node3D
	door.sector.evict_marker = door.sector.get_path_to(evict)
	kit.interactable(door.Door, "room302_exit", "302 的门", "The door of 302", "开门出去", "Open it and go out", "room_exit",
		Vector3(0.2, 1.05, 0.25), "ExitDoor", Vector3(1.2, 1.7, 3.0))
	var plate := Label3D.new()
	plate.text = "302"
	plate.font_size = 48
	plate.pixel_size = 0.002
	plate.modulate = Color("c9a96a")
	kit.put(door.Door, plate, "Plate", Vector3(0, 1.62, -0.13), PI)
	kit.interactable(door.Wall.get_node("FallenChain"), "chain", "门链", "Door chain", "看看", "Look", "inspect_chain", Vector3(0, 0.05, 0), "Interactable", Vector3(1.2, 1.8, 3.0))
	kit.interactable(door.Wall.get_node("CoatHook"), "hook", "衣钩", "Coat hook", "看看", "Look", "inspect_hook", Vector3(0, 0.05, 0), "Interactable", Vector3(1.2, 1.8, 3.0))

	# Bed, head on the east wall; the cabinet north of it with the lamp, the half slip, the coin.
	var furn := kit.group("Furniture", room)
	kit.furniture(furn, "Bed", "bed", Vector3(3.3, 0, 3.0), -PI * 0.5, {"width": 1.15, "length": 2.15, "height": 0.52}, "", Vector2(2.15, 1.15))
	kit.furniture(furn, "BedsideCabinet", "bedside_cabinet", CABINET, -PI * 0.5, {"width": 0.6, "depth": 0.48, "height": 0.58})
	var lamp: Node3D = kit.switch_lamp(obs, "bedside_lamp", LAMP, ["床头灯", "Bedside lamp"],
		{"hold": 3.9, "glow": 8.0, "energy": 1.5, "range": 6.0, "bulb": 0.04, "color": "ffc77d", "shade": Vector3(0.26, 0.16, 0.26), "shade_y": 0.04})
	kit.mesh_box(lamp, "Base", Vector3(0.14, 0.03, 0.14), Vector3(0, -0.335, 0), Kit.flat("6b5233"))
	kit.mesh_box(lamp, "Stem", Vector3(0.025, 0.3, 0.025), Vector3(0, -0.18, 0), Kit.flat("8d7445"))
	var cab_top := 0.58
	var slip := kit.mesh_box(furn, "HalfSlip", Vector3(0.05, 0.001, 0.18), CABINET + Vector3(-0.12, cab_top + 0.002, 0.14), Kit.flat("e9dfc8"), false) as Node3D
	slip.rotation.y = deg_to_rad(12.0)
	kit.interactable(slip, "half_slip", "半张住店须知", "Half of the house rules", "读", "Read", "read_slip", Vector3(0, 0.02, 0),
		"Interactable", Vector3(1.2, 1.8, 3.0), "slip_kept")
	kit.mesh_box(furn, "Ashtray", Vector3(0.1, 0.018, 0.1), CABINET + Vector3(-0.1, cab_top + 0.009, -0.16), Kit.flat("4c4c4c"))
	kit.pin_socket(obs, "ashtray", CABINET + Vector3(-0.1, cab_top + 0.019, -0.16), "coin", true, 0.0, ["烟灰缸", "Ashtray"])

	# Window: street glow (sight only), cold, and the wedge in the sash.
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color("27344a")
	kit.mesh_box(room, "NightOutside", Vector3(1.6, 1.8, 0.02), Vector3(WINDOW_X, 1.55, ROOM.y + 0.6), sky, false)
	kit.mesh_box(room, "Sash", Vector3(1.1, 0.05, 0.08), Vector3(WINDOW_X, 1.55, ROOM.y), Kit.finish("5a4636", 0.6, true))
	kit.mesh_box(room, "Sill", Vector3(1.2, 0.04, 0.26), Vector3(WINDOW_X, 0.9, ROOM.y - 0.08), Kit.finish("5a4636", 0.6, true))
	kit.switch_lamp(obs, "street_glow", Vector3(WINDOW_X, 1.7, ROOM.y - 0.35), ["窗外", "Window"],
		{"switchable": false, "hold": 0.0, "glow": 6.5, "energy": 0.32, "range": 6.5, "color": "8fa6c8", "shadow": false, "bulb": 0.001})
	kit.pin_socket(obs, "window_wedge", Vector3(WINDOW_X + 0.42, 0.925, ROOM.y - 0.1), "wedge", true, PI * 0.5, ["窗框", "Window sash"])

	# Washstand and the mirror over it (fixed to the wall).
	kit.furniture(furn, "Washstand", "washstand", WASH, PI, {"width": 0.8, "depth": 0.54, "height": 0.84})
	var south := scene.get_node("Walls/S_302")
	kit.relay_mirror(obs, "wash_mirror", MIRROR, PI, MIRROR_Y, MIRROR_PANE, [south], false)
	# Where the door behind you sits in the middle of the glass (eye at EYE_Y).
	var glass := Vector3(MIRROR.x, MIRROR_Y, MIRROR.z)
	var door_c: Vector3 = door.sector.position + door.sector.sample_offset
	var image := Vector3(door_c.x, door_c.y, 2.0 * glass.z - door_c.z)
	var along := glass - image
	var spot := glass + along * ((EYE_Y - glass.y) / along.y)
	kit.put(room, Marker3D.new(), "MirrorSpot", Vector3(spot.x, 0, spot.z), PI)

	var rug := Rug.new()
	rug.size = Vector2(1.4, 2.0)
	rug.material_key = "runner"
	kit.put(room, rug, "Rug", Vector3(1.6, 0, 3.0))
	kit.furniture(furn, "Chest", "foot_chest", Vector3(1.95, 0, 3.0), -PI * 0.5)
	# Lying on the bed, head on the pillow, the lamp a hand's reach away.
	var sleep := Camera3D.new()
	sleep.fov = 60.0
	kit.put(room, sleep, "SleepCam", Vector3(3.85, 0.82, 2.75))
	sleep.basis = Basis.looking_at(LAMP + Vector3(0, -0.02, 0) - sleep.position, Vector3.UP)
	sleep.rotate_object_local(Vector3.FORWARD, deg_to_rad(-14.0))
	# Up beside the bed, the door ahead on the left.
	kit.put(room, Marker3D.new(), "WakeSpot", Vector3(2.4, 0, 1.7), deg_to_rad(20.0))

# ── north_corridor: the way on ───────────────────────────────────────────────

func _corridor() -> void:
	var corridor := kit.group("NorthCorridor")
	var paper: Material = Kit.finish("6a5f4d", 0.9)
	var floor_mat: Material = Kit.finish("3c2b20", 0.62, true)
	var ceil_mat: Material = Kit.finish("5a5447", 0.95)
	kit.floor_room("north_corridor", -1.0, -2.2, 6.0, 0.0, floor_mat, ceil_mat)
	kit.wall("N_Corridor", Vector2(-1.0, -2.2), Vector2(6.0, -2.2), paper)
	kit.wall("W_Corridor", Vector2(-1.0, -2.2), Vector2(-1.0, 0), paper)
	kit.wall("E_Corridor", Vector2(6.0, -2.2), Vector2(6.0, 0), paper)
	kit.wall("S_Corridor_W", Vector2(-1.0, 0), Vector2(0, 0), paper)
	kit.wall("S_Corridor_E", Vector2(ROOM.x, 0), Vector2(6.0, 0), paper)
	var rug := Rug.new()
	rug.size = Vector2(1.0, 6.4)
	rug.material_key = "runner"
	kit.put(corridor, rug, "Runner", Vector3(2.5, 0, -1.1), PI * 0.5)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("d8c29a")
	bulb.light_energy = 0.7
	bulb.omni_range = 4.5
	bulb.shadow_enabled = false
	kit.put(corridor, bulb, "CorridorLamp", Vector3(2.0, 2.4, -1.1))
	kit.put(corridor, Marker3D.new(), "ArriveSpot", Vector3(DOOR_X + 0.3, 0, -1.4), PI)
