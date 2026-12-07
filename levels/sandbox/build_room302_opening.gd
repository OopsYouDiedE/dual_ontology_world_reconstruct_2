extends SceneTree
## Builds levels/sandbox/room302_opening.tscn — room 302 for the opening (story:
## Room302OpeningLevel.gd; the lobby and the blizzard are the flat film, Room302OpeningFilm.gd).
##   Godot --headless --path . -s levels/sandbox/build_room302_opening.gd
##
## The two resident rules carry the night and the morning (docs/design/world-rules-quantum-spin.md §5):
## the room's shape is a quantum subject (S-02) — a one-shot lock that holds its night shape until
## the ritual (he shuts his eyes and sleeps) collapses it into the morning, for good — and the
## morning room is built round a column with a branch cut (S-06, spin ½): walk round the room once
## and it is on its other leaf, where the vent is; round again and the vent is wall.
##
## Plan (x → east, z → south; walls 0.2 m on the lines). Under Room302:
##   Shared   what he wakes up with: the bed (head on the east wall x 4.4), the bedside cabinet
##            and its lamp, where he gets up (WakeSpot).
##   Layout   ObservedSector3D "room302_layout" + QuantumSubject (one-shot, ritual, not superposed);
##            its two shapes:
##     Night    the room as he found it: x 0–4.4, z 0–5.6, 2.7 m, the door in the north wall at x 0.9
##              (opens inward; the corridor stub outside, where the walk in starts, has the stairs —
##              the safe way out while this is the shape), window in the south wall, washstand,
##              chest, rug.
##     Morning  the room he wakes in: another shape — north wall pulled in to z 1.0 with no door, the
##              west wall slanted, an alcove to the south-east, 3.4 m, the window moved and the
##              morning coming through it, a column at (2.2, 5.0) with its cut to the south wall.
##              In the north wall under the ceiling, VentSheet: plaster on leaf 0, the vent on leaf 1
##              (the way out, a safe exit; VentCam looks up at it), the chest beneath. The clock over
##              the bed jumps six hours a leaf, the sun through the window turns cold.

const OUT := "res://levels/sandbox/room302_opening.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/Room302OpeningLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Director := preload("res://gameplay/observation/ObservationDirector.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Gauge := preload("res://world/topology/PhaseIndicator3D.gd")
const Rug := preload("res://world/hall/props/HallRug3D.gd")

const ROOM := Vector2(4.4, 5.6)
const H := 2.7
const DOOR_X := 0.9
const DOOR_W := 0.9
const DOOR_H := 2.05
const CABINET := Vector3(4.05, 0.0, 1.95)
const LAMP := Vector3(4.05, 0.93, 1.95)
const WINDOW_X := 3.3
const WAKE := Vector3(2.4, 0, 1.7)
## Morning: plan polygon, height, the vent (centre, size) and the window.
const MORNING_PLAN := [Vector2(-0.6, 1.0), Vector2(4.4, 1.0), Vector2(4.4, 4.4), Vector2(5.6, 4.4), Vector2(5.6, 6.8), Vector2(0.8, 6.8)]
const MH := 3.4
const VENT := Vector3(1.2, 2.41, 1.0)
const VENT_SIZE := Vector2(0.62, 0.42)
const M_WINDOW_X := 3.0
const LAYOUT_ID := "room302_layout"
## The morning column (centre on the floor, side) and its cut, from its south face to the south wall.
const COLUMN := Vector3(2.2, 0, 5.0)
const COLUMN_SIDE := 0.5
const SOUTH_Z := 6.8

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
	var room := kit.group("Room302")
	_shared(kit.group("Shared", room))
	# The room's shape: night until the ritual, then morning for good (rule S-02).
	var layout: Dictionary = kit.sector(room, LAYOUT_ID, Vector3.ZERO, PackedStringArray(["Night", "Morning"]), {
		"drift": 60.0, "closed": 60.0, "sample_size": Vector3(4.0, 2.4, 5.0), "sample_offset": Vector3(2.2, 1.3, 3.0),
		"nudge": Vector3.ZERO, "twist": 0.0})
	(layout.sector as Node).name = "Layout"
	kit.quantum(layout.sector, Quantum.Lifecycle.ONE_SHOT_LOCK, {"collapse": "Morning", "confirm": Quantum.Confirm.RITUAL,
		"superposed": false, "persist": false, "zone": "room302"})
	_night(layout.Night)
	_morning(layout.Morning)
	_cameras(room)
	kit.rule_probe(room, "room302", Vector3(2.2, 0, 3.0), 3, Vector3(0, 2.5, 0))
	kit.put(scene, Director.new(), "ObservationDirector")
	kit.put(scene, Player.new(), "Player", WAKE, deg_to_rad(20.0))
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

## A marker whose -Z looks from `from` at `at` (a camera pose to move to).
func _pose(parent: Node, node_name: String, from: Vector3, at: Vector3) -> Node3D:
	var m := kit.put(parent, Marker3D.new(), node_name, from) as Node3D
	m.basis = Basis.looking_at(at - from, Vector3.UP)
	return m

# ── Shared: the bed, the cabinet, the lamp ───────────────────────────────────

func _shared(g: Node3D) -> void:
	kit.furniture(g, "Bed", "bed", Vector3(3.3, 0, 3.0), -PI * 0.5, {"width": 1.15, "length": 2.15, "height": 0.52}, "", Vector2(2.15, 1.15))
	kit.furniture(g, "BedsideCabinet", "bedside_cabinet", CABINET, -PI * 0.5, {"width": 0.6, "depth": 0.48, "height": 0.58})
	var lamp: Node3D = kit.switch_lamp(g, "bedside_lamp", LAMP, ["床头灯", "Bedside lamp"],
		{"hold": 3.9, "glow": 8.0, "energy": 1.5, "range": 6.0, "bulb": 0.04, "color": "ffc77d", "shade": Vector3(0.26, 0.16, 0.26), "shade_y": 0.04})
	kit.mesh_box(lamp, "Base", Vector3(0.14, 0.03, 0.14), Vector3(0, -0.335, 0), Kit.flat("6b5233"))
	kit.mesh_box(lamp, "Stem", Vector3(0.025, 0.3, 0.025), Vector3(0, -0.18, 0), Kit.flat("8d7445"))
	kit.mesh_box(g, "Ashtray", Vector3(0.1, 0.018, 0.1), CABINET + Vector3(-0.1, 0.589, -0.16), Kit.flat("4c4c4c"))
	kit.put(g, Marker3D.new(), "WakeSpot", WAKE, deg_to_rad(20.0))

# ── Night: the room as he found it ───────────────────────────────────────────

func _night(g: Node3D) -> void:
	kit.height = H
	var paper: Material = Kit.finish("6f6a5c", 0.9)
	kit.floor_room("room302_night", 0, 0, ROOM.x, ROOM.y, Kit.finish("4a3628", 0.62, true), Kit.finish("5f5a50", 0.95), g)
	kit.wall("N_302", Vector2(0, 0), Vector2(ROOM.x, 0), paper, [[DOOR_X, DOOR_W + 0.1, 0.0, DOOR_H + 0.05]], -1.0, g)
	kit.wall("S_302", Vector2(0, ROOM.y), Vector2(ROOM.x, ROOM.y), paper, [[WINDOW_X, 1.1, 0.9, 2.2]], -1.0, g)
	kit.wall("W_302", Vector2(0, 0), Vector2(0, ROOM.y), paper, [], -1.0, g)
	kit.wall("E_302", Vector2(ROOM.x, 0), Vector2(ROOM.x, ROOM.y), paper, [], -1.0, g)
	_door(g)
	# The window: night, a little street glow.
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color("1f2a3c")
	kit.mesh_box(g, "NightOutside", Vector3(1.6, 1.8, 0.02), Vector3(WINDOW_X, 1.55, ROOM.y + 0.6), sky, false)
	kit.mesh_box(g, "Sash", Vector3(1.1, 0.05, 0.08), Vector3(WINDOW_X, 1.55, ROOM.y), Kit.finish("5a4636", 0.6, true))
	kit.mesh_box(g, "Sill", Vector3(1.2, 0.04, 0.26), Vector3(WINDOW_X, 0.9, ROOM.y - 0.08), Kit.finish("5a4636", 0.6, true))
	var glow := OmniLight3D.new()
	glow.light_color = Color("8fa6c8")
	glow.light_energy = 0.3
	glow.omni_range = 6.0
	glow.shadow_enabled = false
	kit.put(g, glow, "StreetGlow", Vector3(WINDOW_X, 1.7, ROOM.y - 0.35))
	kit.furniture(g, "Washstand", "washstand", Vector3(1.4, 0, 5.22), PI, {"width": 0.8, "depth": 0.54, "height": 0.84})
	kit.furniture(g, "Chest", "foot_chest", Vector3(1.95, 0, 3.0), -PI * 0.5)
	var rug := Rug.new()
	rug.size = Vector2(1.4, 2.0)
	rug.material_key = "runner"
	kit.put(g, rug, "Rug", Vector3(1.6, 0, 3.0))
	# The corridor stub outside the door, where the walk in starts.
	kit.floor_room("corridor_night", -1.0, -2.2, 6.0, 0.0, Kit.finish("3c2b20", 0.62, true), Kit.finish("5a5447", 0.95), g)
	var cpaper: Material = Kit.finish("6a5f4d", 0.9)
	kit.wall("N_Corridor", Vector2(-1.0, -2.2), Vector2(6.0, -2.2), cpaper, [], -1.0, g)
	kit.wall("W_Corridor", Vector2(-1.0, -2.2), Vector2(-1.0, 0), cpaper, [], -1.0, g)
	kit.wall("E_Corridor", Vector2(6.0, -2.2), Vector2(6.0, 0), cpaper, [[1.1, 1.0, 0.0, DOOR_H]], -1.0, g)
	kit.floor_room("stairs_night", 6.0, -1.7, 7.4, -0.5, Kit.finish("3c2b20", 0.62, true), Kit.finish("5a5447", 0.95), g)
	kit.wall("N_Stairs", Vector2(6.0, -1.7), Vector2(7.4, -1.7), cpaper, [], -1.0, g)
	kit.wall("S_Stairs", Vector2(6.0, -0.5), Vector2(7.4, -0.5), cpaper, [], -1.0, g)
	kit.wall("E_Stairs", Vector2(7.4, -1.7), Vector2(7.4, -0.5), cpaper, [], -1.0, g)
	var step_mat := Kit.finish("4a3a2c", 0.7, true)
	for i in 4:
		kit.solid_box(g, "StairStep%d" % i, Vector3(0.3, 0.17 * (i + 1), 1.0), Vector3(6.45 + 0.3 * i, 0.085 * (i + 1), -1.1), step_mat)
	kit.portal(g, "room302_door", Vector3(DOOR_X, 0, 0), PI, "room302", "corridor", {"opening": Vector2(DOOR_W, DOOR_H)})
	kit.portal(g, "corridor_stairs", Vector3(6.0, 0, -1.1), -PI * 0.5, "corridor", "stairs", {"safe": true, "opening": Vector2(1.0, DOOR_H)})
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("d8c29a")
	bulb.light_energy = 0.7
	bulb.omni_range = 4.5
	bulb.shadow_enabled = false
	kit.put(g, bulb, "CorridorLamp", Vector3(2.0, 2.4, -1.1))
	# The walk in: just inside the door, then beside the bed.
	var path := kit.group("EnterPath", g)
	_pose(path, "Inside", Vector3(DOOR_X + 0.05, 1.6, 0.9), Vector3(3.0, 0.9, 2.8))
	_pose(path, "Bedside", Vector3(2.4, 1.5, 2.2), Vector3(3.6, 0.6, 3.0))

## The door of 302: frame, a leaf on its hinge (closed; the story swings it in), the number.
func _door(g: Node3D) -> void:
	var door := kit.put(g, Node3D.new(), "Door", Vector3(DOOR_X, 0, 0)) as Node3D
	var wood := Kit.finish("5a3b26", 0.6, true)
	var jamb := Kit.finish("6b4a31", 0.6, true)
	kit.mesh_box(door, "JambL", Vector3(0.08, DOOR_H, 0.26), Vector3(-DOOR_W / 2 - 0.02, DOOR_H / 2, 0), jamb)
	kit.mesh_box(door, "JambR", Vector3(0.08, DOOR_H, 0.26), Vector3(DOOR_W / 2 + 0.02, DOOR_H / 2, 0), jamb)
	kit.mesh_box(door, "Lintel", Vector3(DOOR_W + 0.12, 0.1, 0.26), Vector3(0, DOOR_H + 0.03, 0), jamb)
	var hinge := kit.put(door, Node3D.new(), "Hinge", Vector3(-DOOR_W / 2 + 0.03, 0, 0.05)) as Node3D
	kit.mesh_box(hinge, "Leaf", Vector3(DOOR_W - 0.06, DOOR_H - 0.04, 0.045), Vector3(DOOR_W / 2 - 0.03, DOOR_H / 2, 0), wood)
	kit.mesh_box(hinge, "Knob", Vector3(0.05, 0.05, 0.14), Vector3(DOOR_W - 0.14, DOOR_H * 0.47, 0), Kit.flat("b08d57"))
	var plate := Label3D.new()
	plate.text = "302"
	plate.font_size = 48
	plate.pixel_size = 0.002
	plate.modulate = Color("c9a96a")
	kit.put(hinge, plate, "Plate", Vector3(DOOR_W / 2 - 0.03, 1.62, -0.03), PI)

# ── Morning: another shape, no door, the vent ────────────────────────────────

func _morning(g: Node3D) -> void:
	kit.height = MH
	var paper: Material = Kit.finish("6f6a5c", 0.9)
	var plan := PackedVector2Array(MORNING_PLAN)
	kit.floor_poly("room302_morning", plan, Kit.finish("4a3628", 0.62, true), Kit.finish("5f5a50", 0.95), g)
	var vent_along := VENT.x - plan[0].x
	var window_along := plan[4].x - M_WINDOW_X
	var openings := {
		0: [[vent_along, VENT_SIZE.x, VENT.y - VENT_SIZE.y / 2, VENT.y + VENT_SIZE.y / 2]],
		4: [[window_along, 1.3, 0.9, 2.4]],
	}
	var names := ["N", "E", "Step", "Alcove", "S", "W"]
	for i in plan.size():
		kit.wall(names[i] + "_302_Morning", plan[i], plan[(i + 1) % plan.size()], paper, openings.get(i, []), -1.0, g)
	# The vent: plaster on leaf 0, the vent (and the way out) on leaf 1.
	var sheet: Node3D = kit.fact_switch(g, "VentSheet", Vector3(VENT.x, 0, VENT.z), 0.0, "phase_room302 == 1",
		PackedStringArray(["Plaster", "Vent"]), {"sample_offset": Vector3(0, VENT.y, 0.12), "sample_radius": 0.45})
	kit.solid_box(sheet.get_node("Plaster"), "Patch", Vector3(VENT_SIZE.x + 0.12, VENT_SIZE.y + 0.12, 0.214), Vector3(0, VENT.y, 0), paper)
	_vent(sheet.get_node("Vent"))
	# The column the room was rebuilt round; its cut runs from its south face to the south wall.
	var column := kit.solid_box(g, "Column", Vector3(COLUMN_SIDE, MH, COLUMN_SIDE), COLUMN + Vector3(0, MH / 2, 0), paper)
	kit.mesh_box(column, "Skirting", Vector3(COLUMN_SIDE + 0.03, 0.12, COLUMN_SIDE + 0.03), Vector3(0, -MH / 2 + 0.06, 0), Kit.finish("3e2c20", 0.6, true))
	var reach := SOUTH_Z - (COLUMN.z + COLUMN_SIDE / 2)
	kit.branch_cut(g, "room302", Vector3(COLUMN.x, 0, COLUMN.z + COLUMN_SIDE / 2 + reach / 2), PI * 0.5, 2, Vector2(reach, MH))
	_clock(g, "WallClock", Vector3(4.28, 2.4, 3.0), -PI * 0.5)
	# The window, moved: morning outside, and the sun coming in.
	var day := StandardMaterial3D.new()
	day.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	day.albedo_color = Color("d4dfeb")
	kit.mesh_box(g, "DayOutside", Vector3(2.0, 2.2, 0.02), Vector3(M_WINDOW_X, 1.65, 7.5), day, false)
	kit.mesh_box(g, "Sash", Vector3(1.3, 0.05, 0.08), Vector3(M_WINDOW_X, 1.65, 6.8), Kit.finish("5a4636", 0.6, true))
	kit.mesh_box(g, "Sill", Vector3(1.4, 0.04, 0.26), Vector3(M_WINDOW_X, 0.9, 6.72), Kit.finish("5a4636", 0.6, true))
	var sun := SpotLight3D.new()
	sun.light_color = Color("fff1dc")
	sun.light_energy = 10.0
	sun.spot_range = 12.0
	sun.spot_angle = 28.0
	sun.shadow_enabled = true
	var sun_at := Vector3(M_WINDOW_X + 0.9, 3.4, 8.8)
	kit.put(g, sun, "MorningSun", sun_at)
	sun.basis = Basis.looking_at(Vector3(2.4, 0.0, 4.2) - sun_at, Vector3.UP)
	var fill := OmniLight3D.new()
	fill.light_color = Color("dfe6f0")
	fill.light_energy = 1.2
	fill.omni_range = 9.0
	fill.shadow_enabled = false
	kit.put(g, fill, "WindowBounce", Vector3(M_WINDOW_X, 1.8, 6.3))
	# The time light shows the leaf: the morning turns cold on the other one.
	kit.gauge(g, "SunTint", sun_at, 0.0, "phase_room302", Gauge.Style.TINT, {"tint_light": sun, "palette": [Color("fff1dc"), Color("d8e4ff")]})
	kit.gauge(g, "BounceTint", Vector3(M_WINDOW_X, 1.8, 6.3), 0.0, "phase_room302", Gauge.Style.TINT, {"tint_light": fill, "palette": [Color("dfe6f0"), Color("c9d6ee")]})
	# Moved too: the washstand into the alcove, the chest under the vent.
	kit.furniture(g, "Washstand", "washstand", Vector3(5.0, 0, 6.42), PI, {"width": 0.8, "depth": 0.54, "height": 0.84})
	kit.furniture(g, "Chest", "foot_chest", Vector3(VENT.x, 0, 1.45))
	var rug := Rug.new()
	rug.size = Vector2(1.4, 2.0)
	rug.material_key = "runner"
	kit.put(g, rug, "Rug", Vector3(1.2, 0, 3.0), PI * 0.5)
	# Eyes open on the bed, looking across to where the door was.
	_pose(g, "WakeLook", Vector3(3.8, 0.95, 2.7), Vector3(DOOR_X, 1.1, 1.0))
	var cam := Camera3D.new()
	cam.fov = 58.0
	kit.put(g, cam, "VentCam", Vector3(2.1, 1.55, 3.1))
	cam.basis = Basis.looking_at(VENT - cam.position, Vector3.UP)
	_pose(g, "VentInside", Vector3(VENT.x, VENT.y, VENT.z - 0.4), Vector3(VENT.x, VENT.y, -2.0))
	kit.height = H

## The vent (in VentSheet's "Vent" shape, which stands at the vent on the floor): a grille in the
## north wall under the ceiling, the duct running north behind it, the way out.
func _vent(g: Node3D) -> void:
	var vent := kit.put(g, Node3D.new(), "Grille", Vector3(0, VENT.y, 0)) as Node3D
	var tin: Material = Kit.flat("6d6a63")
	var dark: Material = Kit.flat("2a2926")
	var w := VENT_SIZE.x
	var h := VENT_SIZE.y
	kit.mesh_box(vent, "FrameTop", Vector3(w + 0.1, 0.05, 0.03), Vector3(0, h / 2 + 0.02, 0.11), tin)
	kit.mesh_box(vent, "FrameBottom", Vector3(w + 0.1, 0.05, 0.03), Vector3(0, -h / 2 - 0.02, 0.11), tin)
	kit.mesh_box(vent, "FrameL", Vector3(0.05, h + 0.1, 0.03), Vector3(-w / 2 - 0.02, 0, 0.11), tin)
	kit.mesh_box(vent, "FrameR", Vector3(0.05, h + 0.1, 0.03), Vector3(w / 2 + 0.02, 0, 0.11), tin)
	for i in 5:
		var slat := kit.mesh_box(vent, "Slat%d" % i, Vector3(w, 0.012, 0.05), Vector3(0, -h / 2 + 0.06 + i * 0.075, 0.1), tin, false)
		slat.rotation.x = deg_to_rad(-35.0)
	# The duct: 2 m north, open at the far end into the dark.
	var length := 2.0
	kit.mesh_box(vent, "DuctTop", Vector3(w + 0.04, 0.02, length), Vector3(0, h / 2 + 0.01, -length / 2), dark)
	kit.mesh_box(vent, "DuctBottom", Vector3(w + 0.04, 0.02, length), Vector3(0, -h / 2 - 0.01, -length / 2), dark)
	kit.mesh_box(vent, "DuctL", Vector3(0.02, h, length), Vector3(-w / 2 - 0.01, 0, -length / 2), dark)
	kit.mesh_box(vent, "DuctR", Vector3(0.02, h, length), Vector3(w / 2 + 0.01, 0, -length / 2), dark)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	kit.mesh_box(vent, "DuctEnd", Vector3(w, h, 0.02), Vector3(0, 0, -length), black, false)
	kit.interactable(vent, "vent", "通风口", "Vent", "爬上去看看", "Climb up and look", "climb_vent",
		Vector3(0, 0, 0.2), "Interactable", Vector3(2.4, 3.2, 4.5), "vent_noticed")
	kit.portal(g, "vent_exit", Vector3(0, VENT.y - h / 2, 0), 0.0, "room302", "vent_duct", {"safe": true, "opening": VENT_SIZE})

## The clock over the bed: the hour hand (the needle) rests at seven and jumps six hours a leaf.
func _clock(parent: Node3D, node_name: String, pos: Vector3, yaw: float, radius := 0.2) -> void:
	var g: Node3D = kit.gauge(parent, node_name, pos, yaw, "phase_room302", Gauge.Style.ROTATE, {"degrees": 180.0, "settle": 0.6})
	var face := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.03
	cm.material = Kit.flat("e9e0c8")
	face.mesh = cm
	kit.put(g, face, "Face")
	face.rotation.x = PI * 0.5
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 0.025
	tm.material = Kit.finish("3b2a1e", 0.5, true)
	rim.mesh = tm
	kit.put(g, rim, "Rim")
	rim.rotation.x = PI * 0.5
	var ink := Kit.flat("1d1b18")
	for i in 12:
		var a := TAU * float(i) / 12.0
		var tick := kit.mesh_box(g, "Tick%d" % i, Vector3(0.01, 0.04 if i % 3 == 0 else 0.02, 0.005),
			Vector3(sin(a) * radius * 0.82, cos(a) * radius * 0.82, 0.02), ink, false) as Node3D
		tick.rotation.z = -a
	kit.mesh_box(g, "MinuteHand", Vector3(0.012, radius * 0.8, 0.006), Vector3(0, radius * 0.36, 0.024), ink, false)
	var needle := kit.put(g, Node3D.new(), "Needle", Vector3(0, 0, 0.03)) as Node3D
	needle.rotation.z = -deg_to_rad(210.0)
	kit.mesh_box(needle, "HourHand", Vector3(0.018, radius * 0.55, 0.006), Vector3(0, radius * 0.24, 0), ink, false)

# ── cameras ──────────────────────────────────────────────────────────────────

func _cameras(room: Node3D) -> void:
	# The walk in starts in the corridor, facing the door.
	var enter := Camera3D.new()
	enter.fov = 62.0
	var from := Vector3(DOOR_X, 1.6, -1.6)
	kit.put(room, enter, "EnterCam", from)
	enter.basis = Basis.looking_at(Vector3(DOOR_X, 1.3, 2.0) - from, Vector3.UP)
	# Lying on the bed, head on the pillow, the lamp a hand's reach away.
	var sleep := Camera3D.new()
	sleep.fov = 60.0
	kit.put(room, sleep, "SleepCam", Vector3(3.85, 0.82, 2.75))
	sleep.basis = Basis.looking_at(LAMP + Vector3(0, -0.02, 0) - sleep.position, Vector3.UP)
	sleep.rotate_object_local(Vector3.FORWARD, deg_to_rad(-14.0))
