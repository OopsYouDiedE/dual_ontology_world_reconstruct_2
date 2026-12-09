extends SceneTree
## Builds levels/sandbox/test_spin_rule/test_spin_rule.tscn — the resident spin rule (S-06) testbed: spin ½,
## spin ⅓ with a home box and a light-circuit anchor on its cut, a two-pillar winding room with a
## turn-sequence niche, and a corridor ring closed by a seam (angle deficit). Every cut, gate,
## gauge and seam is a scene node; nothing is switched on by script. The spin rule wakes on the
## "branch_cut" / "portal_seam" tags, the quantum rule on the one anchor.
## Spec: docs/design/world-rules-quantum-spin.md §3.
##   Godot --headless --path . -s levels/sandbox/test_spin_rule/build_spin_rule_testbed.gd
##
## Plan (x → east, z → south; walls 0.2 m on the lines; 3 m ceiling). "CCW" = seen from above,
## north up = turning left all the way round = the cut's plus token "L".
##   hub        x 0–6, z 0–6. Start (3, 4.5) facing north; desk and reset bell by the east wall;
##              STAIRS (safe exit) through the south wall at x 5.2; a clock over the north door.
##   spin ½     north, x -1–7, z -10–-2. Pillar (3, -6); the cut runs from its north face to the
##              north wall (arrow west: CCW is +1). Two clocks (hour hand 180° a leaf), two tinted
##              hall lights, a portrait on the east wall that turns to the wall, and the RELIC door
##              in the west wall: iron on leaf 0, wood and open on leaf 1 (relic room x -3.4–-1).
##   spin ⅓     east, x 8–16, z -1–7. Pillar (12, 3); the cut runs from its east face to the east
##              wall (arrow north). Home = the hall: walk out and it forgets your laps — unless the
##              PILLAR BEAM (a spot on a tripod, switch on it) is on: a light-circuit anchor on the
##              cut. Globes: white, red, blue. North corridor (it turns west, so the gate is hidden
##              when you leave the hall) to a gate that wants leaf 2 (goal room x 8.4–11, ROOF
##              STAIRS safe exit). South hatch: red leaf and the lamp off (latched; cellar).
##   winding    south, x -2–8, z 8–16. Pillars A (1, 12) and B (5, 12); A's cut to the west wall,
##              B's to the east wall (both CCW +1), so a lap between them counts for one pillar
##              only. Lamp boards on their north faces (white left laps, cyan right). VAULT in the
##              south wall: winding_a == 3 and winding_b == -2 (latched). Niche in the west wall:
##              the last five turns round A are L L L R R (latched).
##   ring       west, outer x -11.5–-2.5, z -1.5–7.5, core x -10–-4, z 0–6: a 1.3 m corridor round a
##              block. Seam: across the west leg at z 3 (front north) ↔ across the south leg at
##              x -7 (front east). Walk it either way: three corners and you are back.

const OUT := "res://levels/sandbox/test_spin_rule/test_spin_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/test_spin_rule/SpinRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")
const Gauge := preload("res://world/topology/PhaseIndicator3D.gd")

const DOOR_H := 2.15
const PASS_W := 1.2
const RING_W := 1.4
const LEAF_WARM := "ffe2bd"
const LEAF_COLD := "b2c6ff"
const GLOBES := ["f3ead8", "e0503f", "4f7fe0"]

var scene: Node3D
var kit: Kit
var plaster: Material
var stone: Material
var floor_mat: Material
var ceil_mat: Material
var tile: Material

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "SpinRuleTestbed"
	scene.template_id = "spin_rule_testbed"
	scene.room_label = "Spin Rule Testbed"
	scene.lot_size = 32
	kit = Kit.new(scene, 3.0)
	kit.put(scene, LevelScript.new(), "Level")
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("06080c")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("1c2230")
	we.ambient_light_energy = 0.22
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	plaster = Kit.finish("8a8577", 0.9)
	stone = Kit.finish("7d776c", 0.8)
	floor_mat = Kit.finish("4d3a2c", 0.65, true)
	ceil_mat = Kit.finish("6b675e", 0.95)
	tile = Kit.finish("5d5f5c", 0.8)

	var rooms := kit.group("Rooms")
	_hub(kit.group("Hub", rooms))
	_atrium(kit.group("Atrium", rooms))
	_atrium3(kit.group("Atrium3", rooms))
	_winding(kit.group("Winding", rooms))
	_ring(kit.group("Ring", rooms))

	var player = Player.new()
	kit.put(scene, player, "Player", LevelScript.START)
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

# ── hub ──────────────────────────────────────────────────────────────────────

func _hub(hub: Node3D) -> void:
	kit.floor_room("hub", 0, 0, 6, 6, floor_mat, ceil_mat)
	kit.floor_room("north_passage", 2.3, -2, 3.7, 0, floor_mat, ceil_mat)
	kit.floor_room("east_passage", 6, 2.3, 8, 3.7, floor_mat, ceil_mat)
	kit.floor_room("south_passage", 2.3, 6, 3.7, 8, floor_mat, ceil_mat)
	kit.floor_room("west_passage", -2.5, 2.3, 0, 3.7, floor_mat, ceil_mat)
	kit.floor_room("stairwell", 4.7, 6, 5.7, 7.6, tile, ceil_mat)
	var door := [3.0, PASS_W, 0.0, 2.4]
	kit.wall("N_Hub", Vector2(0, 0), Vector2(6, 0), plaster, [door])
	kit.wall("S_Hub", Vector2(0, 6), Vector2(6, 6), plaster, [door, [5.2, 1.0, 0.0, DOOR_H]])
	kit.wall("W_Hub", Vector2(0, 0), Vector2(0, 6), plaster, [door])
	kit.wall("E_Hub", Vector2(6, 0), Vector2(6, 6), plaster, [door])
	for p in [[2.3, -2, 2.3, 0], [3.7, -2, 3.7, 0], [6, 2.3, 8, 2.3], [6, 3.7, 8, 3.7], [2.3, 6, 2.3, 8], [3.7, 6, 3.7, 8],
			[-2.5, 2.3, 0, 2.3], [-2.5, 3.7, 0, 3.7], [4.7, 6, 4.7, 7.6], [5.7, 6, 5.7, 7.6], [4.7, 7.6, 5.7, 7.6]]:
		kit.wall("Passage_%d_%d" % [int(p[0] * 10), int(p[1] * 10)], Vector2(p[0], p[1]), Vector2(p[2], p[3]), plaster)
	var step_mat := Kit.finish("6e6a62", 0.85)
	for i in 4:
		kit.solid_box(hub, "StairStep%d" % i, Vector3(0.9, 0.17 * (i + 1), 0.3), Vector3(5.2, 0.085 * (i + 1), 6.45 + 0.3 * i), step_mat)
	kit.put(hub, _omni("9fb6d6", 0.5, 2.6), "StairsBulb", Vector3(5.2, 2.6, 6.9))
	kit.portal(hub, "stairs_exit", Vector3(5.2, 0, 6.0), PI, "hub", "stairwell", {"safe": true, "opening": Vector2(1.0, DOOR_H)})
	kit.enamel_sign(hub, "StairsSign", "STAIRS", Vector3(5.2, 2.45, 5.88), PI, Vector2(0.7, 0.2), "1f4a2e")
	kit.put(hub, _omni("e8dcc4", 0.8, 6.0), "HubLight", Vector3(3, 2.7, 3))
	# Where each door goes, over it.
	kit.enamel_sign(hub, "SignNorth", "SPIN 1/2", Vector3(3, 2.62, 0.12), 0.0, Vector2(0.8, 0.2))
	kit.enamel_sign(hub, "SignEast", "SPIN 1/3", Vector3(5.88, 2.62, 3), -PI * 0.5, Vector2(0.8, 0.2))
	kit.enamel_sign(hub, "SignSouth", "WINDING", Vector3(3, 2.62, 5.88), PI, Vector2(0.8, 0.2))
	kit.enamel_sign(hub, "SignWest", "RING", Vector3(0.12, 2.62, 3), PI * 0.5, Vector2(0.6, 0.2))
	# The leaf of the north hall shows out here too.
	_clock(hub, "HubClock", Vector3(1.6, 2.1, 0.12), 0.0, "phase_atrium", 0.2)
	kit.furniture(hub, "Desk", "pedestal_desk", Vector3(5.2, 0, 1.4), -PI * 0.5, {"width": 1.2, "depth": 0.6, "height": 0.76}, "walnut_matte", Vector2(1.2, 0.6))
	var bell := kit.mesh_box(hub, "ResetBell", Vector3(0.08, 0.06, 0.08), Vector3(5.05, 0.8, 1.1), Kit.flat("b08d57")) as Node3D
	kit.interactable(bell, "reset_bell", "复位铃", "Reset bell", "复位全部", "Reset everything", "spin_reset", Vector3(0, 0.05, 0))
	kit.rule_probe(hub, "hub", Vector3(3, 0, 3))

# ── spin ½ ───────────────────────────────────────────────────────────────────

func _atrium(at: Node3D) -> void:
	kit.floor_room("atrium", -1, -10, 7, -2, floor_mat, ceil_mat)
	kit.floor_room("relic", -3.4, -7.4, -1, -4.6, tile, ceil_mat)
	kit.wall("S_Atrium", Vector2(-1, -2), Vector2(7, -2), plaster, [[4.0, PASS_W, 0.0, 2.4]])
	kit.wall("N_Atrium", Vector2(-1, -10), Vector2(7, -10), plaster)
	kit.wall("W_Atrium", Vector2(-1, -10), Vector2(-1, -2), plaster, [[4.0, 1.1, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Atrium", Vector2(7, -10), Vector2(7, -2), plaster)
	kit.wall("N_Relic", Vector2(-3.4, -7.4), Vector2(-1, -7.4), plaster)
	kit.wall("S_Relic", Vector2(-3.4, -4.6), Vector2(-1, -4.6), plaster)
	kit.wall("W_Relic", Vector2(-3.4, -7.4), Vector2(-3.4, -4.6), plaster)
	_pillar(at, "Pillar", Vector3(3, 0, -6), 1.2)
	kit.branch_cut(at, "atrium", Vector3(3, 0, -8.3), -PI * 0.5, 2, Vector2(3.4, 3.0))

	# What the leaf turns: the relic door, the portrait.
	var relic: Node3D = kit.portal(at, "relic_door", Vector3(-1, 0, -6), PI * 0.5, "atrium", "relic", {
		"opening": Vector2(1.0, DOOR_H), "expression": "phase_atrium == 1", "variants": PackedStringArray(["Iron", "Wood"]),
		"sample_offset": Vector3(0, 1.05, 0.1), "sample_radius": 0.7})
	kit.iron_door(relic.get_node("Iron"), 1.0, DOOR_H)
	kit.door_frame(relic.get_node("Wood"), 1.0, DOOR_H, 75.0)
	kit.enamel_sign(at, "RelicSign", "RELIC", Vector3(-0.88, 2.45, -6), PI * 0.5, Vector2(0.6, 0.2), "3b2a1e", "e8d3a6")
	var plinth := kit.solid_box(kit.group("Relic", at), "Plinth", Vector3(0.5, 0.95, 0.5), Vector3(-2.7, 0.475, -6), stone)
	var relic_glow := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	sm.material = Kit.flat("d9b45a", 2.2)
	relic_glow.mesh = sm
	kit.put(plinth, relic_glow, "Relic", Vector3(0, 0.6, 0))
	kit.put(plinth, _omni("f2cf7a", 0.6, 2.4), "RelicLight", Vector3(0, 1.1, 0))

	var portrait: Node3D = kit.fact_switch(at, "Portrait", Vector3(6.88, 0, -6), -PI * 0.5, "phase_atrium",
		PackedStringArray(["Facing", "TurnedAway"]), {"sample_offset": Vector3(0, 1.7, 0.05), "sample_radius": 0.5})
	var face := portrait.get_node("Facing") as Node3D
	kit.mesh_box(face, "Frame", Vector3(0.74, 0.94, 0.05), Vector3(0, 1.7, 0.03), Kit.finish("6b4a31", 0.55, true))
	kit.mesh_box(face, "Canvas", Vector3(0.6, 0.8, 0.01), Vector3(0, 1.7, 0.06), Kit.flat("2c3a33"))
	kit.mesh_box(face, "Coat", Vector3(0.36, 0.3, 0.012), Vector3(0, 1.45, 0.065), Kit.flat("1b1f24"))
	kit.mesh_box(face, "Face", Vector3(0.16, 0.2, 0.012), Vector3(0, 1.74, 0.066), Kit.flat("c9a888"))
	kit.mesh_box(face, "Collar", Vector3(0.12, 0.05, 0.013), Vector3(0, 1.6, 0.067), Kit.flat("e6e0d2"))
	var back := portrait.get_node("TurnedAway") as Node3D
	kit.mesh_box(back, "Board", Vector3(0.74, 0.94, 0.05), Vector3(0, 1.7, 0.03), Kit.finish("8a6a48", 0.9, true))
	kit.mesh_box(back, "BarH", Vector3(0.7, 0.05, 0.02), Vector3(0, 1.7, 0.065), Kit.finish("6b4a31", 0.8, true))
	kit.mesh_box(back, "BarV", Vector3(0.05, 0.9, 0.02), Vector3(0, 1.7, 0.066), Kit.finish("6b4a31", 0.8, true))
	kit.mesh_box(back, "Wire", Vector3(0.5, 0.01, 0.01), Vector3(0, 2.05, 0.07), Kit.flat("8e8a82"))

	# What shows the leaf: clocks (six hours a leaf) and the light.
	_clock(at, "ClockSouth", Vector3(0.6, 2.15, -2.12), PI, "phase_atrium")
	_clock(at, "ClockNorth", Vector3(5.4, 2.15, -9.88), 0.0, "phase_atrium")
	var light_a := kit.put(at, _omni(LEAF_WARM, 0.85, 6.5), "HallLightWest", Vector3(0.6, 2.7, -4.2)) as Light3D
	var light_b := kit.put(at, _omni(LEAF_WARM, 0.85, 6.5), "HallLightEast", Vector3(5.4, 2.7, -8.0)) as Light3D
	kit.gauge(at, "TintWest", Vector3(0.6, 2.9, -4.2), 0.0, "phase_atrium", Gauge.Style.TINT, {"tint_light": light_a, "palette": [Color(LEAF_WARM), Color(LEAF_COLD)]})
	kit.gauge(at, "TintEast", Vector3(5.4, 2.9, -8.0), 0.0, "phase_atrium", Gauge.Style.TINT, {"tint_light": light_b, "palette": [Color(LEAF_WARM), Color(LEAF_COLD)]})
	kit.put(kit.group("Relic", at), _omni("b9c6d2", 0.35, 3.0), "RelicRoomLight", Vector3(-2.2, 2.6, -6))
	# Something on one side only, so the hall has a front and a back.
	kit.furniture(at, "Bench", "bench", Vector3(5.6, 0, -3.2), PI, {"width": 1.6})
	kit.furniture(at, "Plant", "potted_plant", Vector3(-0.4, 0, -9.4))
	kit.rule_probe(at, "atrium", Vector3(3, 0, -4.5))

# ── spin ⅓ ───────────────────────────────────────────────────────────────────

func _atrium3(at: Node3D) -> void:
	kit.floor_room("atrium3", 8, -1, 16, 7, floor_mat, ceil_mat)
	kit.floor_room("goal_corridor_a", 13.45, -3.6, 14.55, -1, tile, ceil_mat)
	kit.floor_room("goal_corridor_b", 11, -4.8, 14.55, -3.6, tile, ceil_mat)
	kit.floor_room("goal", 8.4, -6.2, 11, -2.2, floor_mat, ceil_mat)
	kit.floor_room("roof_stair", 9.2, -7.8, 10.2, -6.2, tile, ceil_mat)
	kit.floor_room("cellar", 13.3, 7, 14.7, 9, tile, ceil_mat)
	kit.wall("W_Atrium3", Vector2(8, -1), Vector2(8, 7), plaster, [[4.0, PASS_W, 0.0, 2.4]])
	kit.wall("N_Atrium3", Vector2(8, -1), Vector2(16, -1), plaster, [[6.0, 1.1, 0.0, 2.4]])
	kit.wall("S_Atrium3", Vector2(8, 7), Vector2(16, 7), plaster, [[6.0, 0.9, 0.0, 1.65]])
	kit.wall("E_Atrium3", Vector2(16, -1), Vector2(16, 7), plaster)
	kit.wall("W_CorridorA", Vector2(13.45, -3.6), Vector2(13.45, -1), plaster)
	kit.wall("E_CorridorA", Vector2(14.55, -4.8), Vector2(14.55, -1), plaster)
	kit.wall("N_CorridorB", Vector2(11, -4.8), Vector2(14.55, -4.8), plaster)
	kit.wall("S_CorridorB", Vector2(11, -3.6), Vector2(13.45, -3.6), plaster)
	kit.wall("N_Goal", Vector2(8.4, -6.2), Vector2(11, -6.2), plaster, [[1.3, 1.0, 0.0, DOOR_H]])
	kit.wall("S_Goal", Vector2(8.4, -2.2), Vector2(11, -2.2), plaster)
	kit.wall("W_Goal", Vector2(8.4, -6.2), Vector2(8.4, -2.2), plaster)
	kit.wall("E_Goal", Vector2(11, -6.2), Vector2(11, -2.2), plaster, [[2.0, 1.1, 0.0, DOOR_H + 0.05]])
	kit.wall("W_RoofStair", Vector2(9.2, -7.8), Vector2(9.2, -6.2), plaster)
	kit.wall("E_RoofStair", Vector2(10.2, -7.8), Vector2(10.2, -6.2), plaster)
	kit.wall("N_RoofStair", Vector2(9.2, -7.8), Vector2(10.2, -7.8), plaster)
	kit.wall("W_Cellar", Vector2(13.3, 7), Vector2(13.3, 9), plaster)
	kit.wall("E_Cellar", Vector2(14.7, 7), Vector2(14.7, 9), plaster)
	kit.wall("S_Cellar", Vector2(13.3, 9), Vector2(14.7, 9), plaster)
	_pillar(at, "Pillar", Vector3(12, 0, 3), 1.2)
	kit.branch_cut(at, "atrium3", Vector3(14.3, 0, 3), PI, 3, Vector2(3.4, 3.0), {
		"home_size": Vector3(8.0, 3.4, 8.0), "home_offset": Vector3(2.3, 1.5, 0.0)})

	# The beam on the pillar: a light-circuit anchor on the cut.
	var beam: Node3D = kit.switch_lamp(at, "pillar_beam", Vector3(9.5, 1.45, 0.7), ["柱灯", "Pillar beam"], {
		"lit": false, "hold": 0.0, "glow": 0.0, "spot_deg": 16.0, "range": 6.0, "energy": 3.0, "color": "fff0c8",
		"aim": Vector3(11.4, 1.35, 2.7), "bulb": 0.045, "shade": Vector3(0.18, 0.18, 0.26), "shade_y": 0.0})
	var iron := Kit.finish("2f2d2a", 0.45)
	for i in 3:
		var ang := TAU * float(i) / 3.0 + 0.4
		var leg := kit.mesh_box(at, "TripodLeg%d" % i, Vector3(0.03, 1.5, 0.03), Vector3(9.5 + cos(ang) * 0.22, 0.72, 0.7 + sin(ang) * 0.22), iron) as Node3D
		leg.rotation = Vector3(sin(ang) * 0.16, 0, -cos(ang) * 0.16)
	var hold: Node3D = kit.anchor(at, "pillar_hold", Vector3(11.38, 1.35, 2.9), Anchor.Mode.LIGHT_CIRCUIT, [at.get_node("Cut_Atrium3")], {"lamp": beam, "yaw": -PI * 0.5})
	var plate := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.16
	cm.height = 0.02
	cm.material = Kit.finish("b08d57", 0.35)
	plate.mesh = cm
	kit.put(hold, plate, "Plate", Vector3(0, 0, 0.01))
	plate.rotation.x = PI * 0.5

	# The three leaves: globes on the pillar and by the north door, and the hall light.
	_globes(at, "GlobesPillar", Vector3(11.38, 2.35, 3.0), -PI * 0.5)
	_globes(at, "GlobesNorth", Vector3(12.4, 2.45, -0.88), 0.0)
	var light := kit.put(at, _omni(GLOBES[0], 0.8, 7.0), "HallLight", Vector3(10, 2.7, 5.4)) as Light3D
	kit.put(at, _omni("d8d2c4", 0.45, 5.0), "HallLightNorth", Vector3(14.5, 2.7, 0.4))
	kit.gauge(at, "Tint", Vector3(10, 2.9, 5.4), 0.0, "phase_atrium3", Gauge.Style.TINT, {"tint_light": light, "palette": [Color("f3ead8"), Color("f2b2a2"), Color("aabcf2")]})

	# North: the corridor turns, the gate wants leaf 2; the goal room has its own stairs.
	var gate: Node3D = kit.portal(at, "goal_gate", Vector3(11, 0, -4.2), PI * 0.5, "goal_corridor", "goal", {
		"opening": Vector2(1.0, DOOR_H), "expression": "phase_atrium3 == 2", "sample_offset": Vector3(0, 1.05, 0.1), "sample_radius": 0.7})
	kit.iron_door(gate.get_node("Shut"), 1.0, DOOR_H)
	kit.door_frame(gate.get_node("Open"), 1.0, DOOR_H, 75.0)
	kit.put(at, _omni("c9d4de", 0.45, 3.0), "CorridorBulb", Vector3(14, 2.6, -4.2))
	kit.enamel_sign(at, "GateSign", "BLUE", Vector3(11.12, 2.45, -4.2), PI * 0.5, Vector2(0.5, 0.2), "24406e")
	var goal := kit.group("Goal", at)
	kit.put(goal, _omni("ffd9a0", 0.6, 3.6), "GoalLight", Vector3(9.7, 2.6, -4.2))
	kit.furniture(goal, "Crates", "crates", Vector3(9.0, 0, -2.9), 0.3)
	kit.enamel_sign(goal, "GoalPlaque", "YOU KEPT THE BLUE", Vector3(8.52, 1.6, -4.2), PI * 0.5, Vector2(1.1, 0.22), "3b2a1e", "e8d3a6")
	kit.portal(goal, "roof_exit", Vector3(9.7, 0, -6.2), 0.0, "goal", "roof_stair", {"safe": true, "opening": Vector2(1.0, DOOR_H)})
	kit.enamel_sign(goal, "RoofSign", "ROOF STAIRS", Vector3(9.7, 2.42, -6.08), 0.0, Vector2(0.9, 0.2), "1f4a2e")
	var step_mat := Kit.finish("6e6a62", 0.85)
	for i in 4:
		kit.solid_box(goal, "RoofStep%d" % i, Vector3(0.9, 0.17 * (i + 1), 0.3), Vector3(9.7, 0.085 * (i + 1), -6.65 - 0.3 * i), step_mat)

	# South: the hatch wants the red leaf with the beam off, and stays open once it opened.
	var hatch: Node3D = kit.portal(at, "cellar_hatch", Vector3(14, 0, 7), PI, "atrium3", "cellar", {
		"opening": Vector2(0.9, 1.6), "expression": "phase_atrium3 == 1 and not anchored_atrium3", "latch": true,
		"sample_offset": Vector3(0, 0.8, 0.1), "sample_radius": 0.6})
	kit.iron_door(hatch.get_node("Shut"), 0.9, 1.6)
	kit.door_frame(hatch.get_node("Open"), 0.9, 1.6, 80.0)
	kit.enamel_sign(at, "HatchSign", "RED · DARK", Vector3(14, 1.85, 6.88), PI, Vector2(0.7, 0.18), "6e2a24")
	var cellar := kit.group("Cellar", at)
	kit.put(cellar, _omni("d9b45a", 0.5, 2.4), "CellarLamp", Vector3(14, 1.4, 8.4))
	kit.furniture(cellar, "Crates", "crates", Vector3(14, 0, 8.4), 0.2)
	kit.furniture(at, "Bench", "bench", Vector3(15.5, 0, 5.4), -PI * 0.5, {"width": 1.4})
	kit.rule_probe(at, "atrium3", Vector3(10, 0, 3))

# ── winding ──────────────────────────────────────────────────────────────────

func _winding(at: Node3D) -> void:
	kit.floor_room("winding", -2, 8, 8, 16, floor_mat, ceil_mat)
	kit.floor_room("winding_vault", 2, 16, 4, 18.4, tile, ceil_mat)
	kit.wall("N_Winding", Vector2(-2, 8), Vector2(8, 8), plaster, [[5.0, PASS_W, 0.0, 2.4]])
	kit.wall("S_Winding", Vector2(-2, 16), Vector2(8, 16), plaster, [[5.0, 1.1, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Winding", Vector2(-2, 8), Vector2(-2, 16), plaster, [[6.5, 0.7, 0.95, 1.6]])
	kit.wall("E_Winding", Vector2(8, 8), Vector2(8, 16), plaster)
	kit.wall("W_Vault", Vector2(2, 16), Vector2(2, 18.4), plaster)
	kit.wall("E_Vault", Vector2(4, 16), Vector2(4, 18.4), plaster)
	kit.wall("S_Vault", Vector2(2, 18.4), Vector2(4, 18.4), plaster)
	_pillar(at, "PillarA", Vector3(1, 0, 12), 0.8)
	_pillar(at, "PillarB", Vector3(5, 0, 12), 0.8)
	kit.enamel_sign(at, "LetterA", "A", Vector3(1, 2.5, 11.58), PI, Vector2(0.3, 0.3))
	kit.enamel_sign(at, "LetterB", "B", Vector3(5, 2.5, 11.58), PI, Vector2(0.3, 0.3))
	kit.branch_cut(at, "a", Vector3(-0.7, 0, 12), 0.0, 1, Vector2(2.6, 3.0))
	kit.branch_cut(at, "b", Vector3(6.7, 0, 12), PI, 1, Vector2(2.6, 3.0))
	_board(at, "BoardA", Vector3(1, 1.7, 11.58), "winding_a")
	_board(at, "BoardB", Vector3(5, 1.7, 11.58), "winding_b")

	var vault: Node3D = kit.portal(at, "winding_vault_door", Vector3(3, 0, 16), PI, "winding", "winding_vault", {
		"opening": Vector2(1.0, DOOR_H), "expression": "winding_a == 3 and winding_b == -2", "latch": true,
		"sample_offset": Vector3(0, 1.05, 0.1), "sample_radius": 0.7})
	kit.iron_door(vault.get_node("Shut"), 1.0, DOOR_H)
	kit.door_frame(vault.get_node("Open"), 1.0, DOOR_H, 75.0)
	kit.enamel_sign(at, "VaultSign", "A: 3 LEFT · B: 2 RIGHT", Vector3(3, 2.45, 15.88), PI, Vector2(1.3, 0.2))
	var inside := kit.group("Vault", at)
	kit.put(inside, _omni("ffd9a0", 0.55, 3.0), "VaultLight", Vector3(3, 2.6, 17.4))
	kit.enamel_sign(inside, "Plaque", "THREE AND TWO", Vector3(3, 1.55, 18.28), PI, Vector2(1.0, 0.22), "3b2a1e", "e8d3a6")

	var niche: Node3D = kit.fact_switch(at, "SequenceNiche", Vector3(-2, 0, 14.5), PI * 0.5, 'tail_a.ends_with("LLLRR")',
		PackedStringArray(["Bricked", "Open"]), {"latch": true, "sample_offset": Vector3(0, 1.27, 0.1), "sample_radius": 0.4})
	kit.solid_box(niche.get_node("Bricked"), "Bricks", Vector3(0.8, 0.75, 0.214), Vector3(0, 1.275, 0), Kit.finish("7a4a36", 0.9))
	var open := niche.get_node("Open") as Node3D
	var dark := Kit.finish("3a3029", 0.9)
	kit.solid_box(open, "Back", Vector3(0.8, 0.75, 0.06), Vector3(0, 1.275, -0.42), dark)
	kit.mesh_box(open, "Shelf", Vector3(0.7, 0.04, 0.42), Vector3(0, 0.97, -0.2), dark)
	kit.mesh_box(open, "Top", Vector3(0.7, 0.04, 0.42), Vector3(0, 1.58, -0.2), dark)
	kit.mesh_box(open, "SideL", Vector3(0.04, 0.65, 0.42), Vector3(-0.35, 1.275, -0.2), dark)
	kit.mesh_box(open, "SideR", Vector3(0.04, 0.65, 0.42), Vector3(0.35, 1.275, -0.2), dark)
	var medal := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.07
	mm.bottom_radius = 0.07
	mm.height = 0.015
	mm.material = Kit.flat("d9b45a", 0.8)
	medal.mesh = mm
	kit.put(open, medal, "Medal", Vector3(0, 1.1, -0.25))
	medal.rotation.x = PI * 0.5
	kit.put(open, _omni("f2cf7a", 0.35, 1.4), "NicheGlow", Vector3(0, 1.4, -0.15))
	kit.enamel_sign(at, "NicheSign", "L L L R R", Vector3(-1.88, 1.85, 14.5), PI * 0.5, Vector2(0.6, 0.16))

	kit.put(at, _omni("e8dcc4", 0.7, 6.0), "LightWest", Vector3(1, 2.7, 9.6))
	kit.put(at, _omni("e8dcc4", 0.7, 6.0), "LightEast", Vector3(5, 2.7, 14.4))
	kit.furniture(at, "Bench", "bench", Vector3(7.4, 0, 9.2), -PI * 0.5, {"width": 1.4})
	kit.rule_probe(at, "winding", Vector3(3, 0, 10))

# ── ring ─────────────────────────────────────────────────────────────────────

func _ring(at: Node3D) -> void:
	kit.floor_room("ring_north", -11.5, -1.5, -2.5, 0, tile, ceil_mat)
	kit.floor_room("ring_south", -11.5, 6, -2.5, 7.5, tile, ceil_mat)
	kit.floor_room("ring_west", -11.5, 0, -10, 6, tile, ceil_mat)
	kit.floor_room("ring_east", -4, 0, -2.5, 6, tile, ceil_mat)
	kit.wall("N_Ring", Vector2(-11.5, -1.5), Vector2(-2.5, -1.5), plaster)
	kit.wall("S_Ring", Vector2(-11.5, 7.5), Vector2(-2.5, 7.5), plaster)
	kit.wall("W_Ring", Vector2(-11.5, -1.5), Vector2(-11.5, 7.5), plaster)
	kit.wall("E_Ring", Vector2(-2.5, -1.5), Vector2(-2.5, 7.5), plaster, [[4.5, PASS_W, 0.0, 2.4]])
	kit.wall("N_Core", Vector2(-10, 0), Vector2(-4, 0), plaster)
	kit.wall("S_Core", Vector2(-10, 6), Vector2(-4, 6), plaster)
	kit.wall("W_Core", Vector2(-10, 0), Vector2(-10, 6), plaster)
	kit.wall("E_Core", Vector2(-4, 0), Vector2(-4, 6), plaster)
	# The same lamp at every corner and the same sconce on every leg's outer wall: what you see
	# through a seam is what you get.
	for c in [Vector2(-10.75, -0.75), Vector2(-3.25, -0.75), Vector2(-10.75, 6.75), Vector2(-3.25, 6.75)]:
		kit.put(at, _omni("e8dcc4", 0.6, 3.4), "Corner_%d_%d" % [int(c.x), int(c.y)], Vector3(c.x, 2.7, c.y))
	var brass := Kit.flat("b08d57")
	for s in [[Vector3(-7, 1.9, -1.38), 0.0], [Vector3(-7, 1.9, 7.38), PI], [Vector3(-11.38, 1.9, 3), PI * 0.5], [Vector3(-2.62, 1.9, 1.0), -PI * 0.5]]:
		var sconce := kit.put(at, Node3D.new(), "Sconce_%d_%d" % [int(s[0].x), int(s[0].z)], s[0], s[1]) as Node3D
		kit.mesh_box(sconce, "Plate", Vector3(0.14, 0.24, 0.03), Vector3.ZERO, brass, false)
		kit.mesh_box(sconce, "Bulb", Vector3(0.07, 0.09, 0.07), Vector3(0, 0.1, 0.07), Kit.flat("ffe2bd", 2.0), false)
	var west: Node3D = kit.portal(at, "seam_west", Vector3(-10.75, 0, 3), PI, "ring", "", {"opening": Vector2(RING_W, 3.0)})
	var south: Node3D = kit.portal(at, "seam_south", Vector3(-7, 0, 6.75), PI * 0.5, "ring", "", {"opening": Vector2(RING_W, 3.0)})
	kit.seam(west, south)
	kit.portal(at, "ring_door", Vector3(-2.5, 0, 3), -PI * 0.5, "ring", "hub", {"opening": Vector2(PASS_W, 2.4)})
	kit.rule_probe(at, "ring", Vector3(-3.25, 0, 4.4), 3, Vector3(0, 2.5, 0))

# ── pieces ───────────────────────────────────────────────────────────────────

func _pillar(parent: Node3D, node_name: String, pos: Vector3, side: float) -> void:
	var body := kit.solid_box(parent, node_name, Vector3(side, 3.0, side), pos + Vector3(0, 1.5, 0), stone)
	kit.mesh_box(body, "Base", Vector3(side + 0.16, 0.18, side + 0.16), Vector3(0, -1.41, 0), Kit.finish("5f5a52", 0.8))
	kit.mesh_box(body, "Capital", Vector3(side + 0.12, 0.14, side + 0.12), Vector3(0, 1.38, 0), Kit.finish("5f5a52", 0.8))

## A wall clock reading `expression`: the hour hand jumps six hours (180°) a leaf.
func _clock(parent: Node3D, node_name: String, pos: Vector3, yaw: float, expression: String, radius := 0.26) -> void:
	var g: Node3D = kit.gauge(parent, node_name, pos, yaw, expression, Gauge.Style.ROTATE, {"degrees": 180.0, "settle": 0.5})
	var face := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.03
	cm.material = Kit.flat("efe6cf")
	face.mesh = cm
	kit.put(g, face, "Face", Vector3(0, 0, 0.0))
	face.rotation.x = PI * 0.5
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius
	tm.outer_radius = radius + 0.03
	tm.material = Kit.finish("3b2a1e", 0.5, true)
	rim.mesh = tm
	kit.put(g, rim, "Rim")
	rim.rotation.x = PI * 0.5
	var ink := Kit.flat("1d1b18")
	for i in 12:
		var a := TAU * float(i) / 12.0
		var tick := kit.mesh_box(g, "Tick%d" % i, Vector3(0.012, 0.05 if i % 3 == 0 else 0.025, 0.005),
			Vector3(sin(a) * radius * 0.82, cos(a) * radius * 0.82, 0.02), ink, false) as Node3D
		tick.rotation.z = -a
	# Minute hand fixed at twelve; the hour hand (the needle) rests at three.
	kit.mesh_box(g, "MinuteHand", Vector3(0.014, radius * 0.8, 0.006), Vector3(0, radius * 0.36, 0.024), ink, false)
	var needle := kit.put(g, Node3D.new(), "Needle", Vector3(0, 0, 0.03)) as Node3D
	needle.rotation.z = -PI * 0.5
	kit.mesh_box(needle, "HourHand", Vector3(0.022, radius * 0.55, 0.006), Vector3(0, radius * 0.24, 0), ink, false)

## Three glass globes (white, red, blue): the one lit is the leaf you are on.
func _globes(parent: Node3D, node_name: String, pos: Vector3, yaw: float) -> void:
	var g: Node3D = kit.gauge(parent, node_name, pos, yaw, "phase_atrium3", Gauge.Style.SELECT, {
		"palette": GLOBES.map(func(c): return Color(c)), "lamp_points": [Vector3(-0.26, 0, 0.12), Vector3(0, 0, 0.12), Vector3(0.26, 0, 0.12)],
		"lamp_radius": 0.08, "lamp_lights": true, "lamp_light_range": 2.4, "lamp_light_energy": 0.7})
	kit.mesh_box(g, "Bracket", Vector3(0.74, 0.05, 0.16), Vector3(0, -0.1, 0.08), Kit.finish("3a3d40", 0.4), false)

## A lamp board of four (white for left laps, cyan for right) reading `expression`.
func _board(parent: Node3D, node_name: String, pos: Vector3, expression: String) -> void:
	var g: Node3D = kit.gauge(parent, node_name, pos, PI, expression, Gauge.Style.LAMPS, {
		"lamp_points": [Vector3(-0.27, 0, 0.03), Vector3(-0.09, 0, 0.03), Vector3(0.09, 0, 0.03), Vector3(0.27, 0, 0.03)],
		"lamp_radius": 0.05, "plus": "f6ecd0", "minus": "7fd8ea"})
	kit.mesh_box(g, "Plate", Vector3(0.72, 0.2, 0.02), Vector3.ZERO, Kit.flat("23211e"), false)

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.3
	o.shadow_enabled = false
	return o
