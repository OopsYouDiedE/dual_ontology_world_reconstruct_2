extends SceneTree
## Builds levels/sandbox/desk_calibration.tscn — the desk calibration room (hand-feel benchmark for
## the desk kit). After building it is an ordinary authored scene: open it and drag things.
##   Godot --headless --path . -s levels/sandbox/build_desk_calibration.gd
##
## Plan (x → east, z → south; walls 3 m, 0.2 m thick, on the lines below):
##   study    x 0–4.8, z 0–4.2, stone-flagged   walnut writing desk 1.50 × 0.80 m, top 0.77 m,
##            against the north wall (centre 1.5, 0.75); tall gridded window in the west wall
##            beside it (cold 7500 K: a key light on the desk and a spill that lays the window
##            grid on the flags), sconce on the east wall (warm, no shadow), bookshelf east
##   corridor x 1.7–3.1, z 4.2–9.2  (1.2 m clear: the shoulder cam's tight-hall test), start at
##            its south end facing the study door.
## Spec: docs/design/desk-calibration-level.md.

const OUT := "res://levels/sandbox/desk_calibration.tscn"
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Furniture := preload("res://world/hall/props/HallFurniture3D.gd")
const RenderProfile := preload("res://framework/rendering/AcademyRenderProfile.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const LevelScript := preload("res://levels/sandbox/DeskCalibrationLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Note := preload("res://world/props/desk_kit/DeskNote3D.gd")
const Letter := preload("res://world/props/desk_kit/DeskLetter3D.gd")
const Lantern := preload("res://world/props/desk_kit/DeskLantern3D.gd")
const Watch := preload("res://world/props/desk_kit/PocketWatch3D.gd")

const H := 3.0
const DESK := Vector3(1.5, 0.77, 0.75)
const WINDOW_BARS := 1 << 1
const NOTE_ZH := "致醒来的人：\n\n桌上的信，替我带走。别拆。\n提灯一路点着。
火若发白，原地站住。\n表已经上好发条。\n\n不必找我。"
const NOTE_EN := "To whoever wakes here —\n\nTake the letter on the desk. Do not open it.\nKeep the lantern lit.
If the flame turns pale, stand still.\nThe watch is wound.\n\nDon't look for me."

var scene: Node3D

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func own(n: Node) -> void:
	n.owner = scene
	for c in n.get_children():
		own(c)

func put(parent: Node, n: Node, node_name: String, pos := Vector3.ZERO, yaw := 0.0) -> Node:
	n.name = node_name
	if n is Node3D:
		n.position = pos
		n.rotation.y = yaw
	parent.add_child(n)
	own(n)
	return n

func group(node_name: String, parent: Node = null) -> Node3D:
	var p := parent if parent != null else scene
	var g := p.get_node_or_null(node_name) as Node3D
	if g == null:
		g = put(p, Node3D.new(), node_name)
	return g

func rect(w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-w / 2, -d / 2), Vector2(w / 2, -d / 2), Vector2(w / 2, d / 2), Vector2(-w / 2, d / 2)])

func wall(node_name: String, a: Vector2, b: Vector2, mat: Material, openings := []) -> Node3D:
	var w = Wall.new()
	w.start_point = Vector3.ZERO
	w.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	w.wall_height = H
	w.wall_thickness = 0.2
	w.grid_snap = 0.0
	w.skirting_enabled = true
	w.wall_material = mat
	var ops: Array[Dictionary] = []
	for o in openings:
		ops.append({"from": o[0] - o[1] / 2.0, "to": o[0] + o[1] / 2.0, "bottom": o[2], "top": o[3]})
	w.openings = ops
	return put(group("Walls"), w, node_name, Vector3(a.x, 0, a.y))

func floor_room(room_id: String, x0: float, z0: float, x1: float, z1: float, mat: Material, ceil_mat: Material) -> void:
	var f = FloorZone.new()
	f.room_id = room_id
	f.polygon = rect(x1 - x0, z1 - z0)
	f.floor_thickness = 0.15
	f.show_grid = false
	f.floor_material = mat
	put(group("Floors"), f, "Floor_" + room_id, Vector3((x0 + x1) / 2, 0, (z0 + z1) / 2))
	var c := CSGBox3D.new()
	c.size = Vector3(x1 - x0, 0.16, z1 - z0)
	c.material = ceil_mat
	# Solid ceiling: the shoulder cam's probe must not rise through it when looking down.
	c.use_collision = true
	put(group("Ceilings"), c, "Ceiling_" + room_id, Vector3((x0 + x1) / 2, H + 0.08, (z0 + z1) / 2))

func mesh_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return put(parent, mi, node_name, pos)

func interactable(host: Node3D, id: String, title_zh: String, title_en: String, verb_zh: String, verb_en: String,
		action: String, anchor := Vector3(0, 0.01, 0), unlock := "", dists := Vector3(1.4, 2.0, 3.0)) -> void:
	var it = Interactable.new()
	it.interactable_id = id
	it.title_zh = title_zh
	it.title_en = title_en
	it.verb_zh = verb_zh
	it.verb_en = verb_en
	it.action_id = action
	it.unlock_flag = unlock
	it.anchor_offset = anchor
	it.dist_selected = dists.x
	it.dist_activatable = dists.y
	it.dist_potential = dists.z
	put(host, it, "Interactable")

func build() -> void:
	scene = Structure.new()
	scene.name = "DeskCalibration"
	scene.template_id = "desk_calibration"
	scene.room_label = "Desk Calibration Room"
	scene.lot_size = 12
	put(scene, LevelScript.new(), "Level")
	# The stage replaces this Environment at runtime (AcademyStage + the level's AcademyLook);
	# it is here so the editor preview is not black.
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("0e1420")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("1e324a")
	we.ambient_light_energy = 0.55
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	put(scene.get_node("Level"), env, "WorldEnvironment")

	# ── shell ──
	var plaster := RenderProfile.make_hall_finish(Color("6f7886"), 0.88, 0.06)
	var floor_wood := RenderProfile.make_hall_finish(Color("4a3526"), 0.62, 0.08, true)
	# Cold grey flags in the study: the window's 7500 K grid reads on stone, not on warm boards.
	var floor_stone := RenderProfile.make_hall_finish(Color("5b616b"), 0.84, 0.12)
	var ceil_mat := RenderProfile.make_hall_finish(Color("3a414d"), 0.95, 0.04)
	floor_room("study", 0, 0, 4.8, 4.2, floor_stone, ceil_mat)
	floor_room("corridor", 1.7, 4.2, 3.1, 9.2, floor_wood, ceil_mat)
	wall("N_Study", Vector2(0, 0), Vector2(4.8, 0), plaster)
	wall("W_Study", Vector2(0, 0), Vector2(0, 4.2), plaster, [[1.1, 1.2, 0.9, 2.4]])
	wall("E_Study", Vector2(4.8, 0), Vector2(4.8, 4.2), plaster)
	wall("S_Study", Vector2(0, 4.2), Vector2(4.8, 4.2), plaster, [[2.4, 1.2, 0.0, 2.2]])
	wall("W_Corridor", Vector2(1.7, 4.2), Vector2(1.7, 9.2), plaster)
	wall("E_Corridor", Vector2(3.1, 4.2), Vector2(3.1, 9.2), plaster)
	wall("S_Corridor", Vector2(1.7, 9.2), Vector2(3.1, 9.2), plaster)

	# ── window: iron frame, faint glass, night sky behind, cold side light through it ──
	var win := group("Window")
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("2b2d31")
	iron.metallic = 0.6
	iron.roughness = 0.55
	# 3 × 3 panes: the spill light lays this grid on the floor.
	# The bars sit on render layer 2: the desk key light leaves that layer out of its shadow casters
	# (no bars across the desk top, V-01), the floor spill keeps it.
	for i in 2:
		(mesh_box(win, "Mullion%d" % (i + 1), Vector3(0.06, 1.5, 0.05), Vector3(0.0, 1.65, 0.9 + 0.4 * i), iron) as MeshInstance3D).layers = WINDOW_BARS
		(mesh_box(win, "Transom%d" % (i + 1), Vector3(0.06, 0.05, 1.2), Vector3(0.0, 1.4 + 0.5 * i, 1.1), iron) as MeshInstance3D).layers = WINDOW_BARS
	mesh_box(win, "Sill", Vector3(0.32, 0.05, 1.3), Vector3(0.06, 0.88, 1.1), RenderProfile.make_hall_finish(Color("5b4433"), 0.6, 0.06, true))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.75, 0.85, 0.95, 0.10)
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	mesh_box(win, "Glass", Vector3(0.01, 1.5, 1.2), Vector3(0.0, 1.65, 1.1), glass, false)
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color("2e4a78")
	mesh_box(win, "NightSky", Vector3(0.02, 4.0, 5.0), Vector3(-1.6, 1.8, 1.1), sky, false)
	var spot := SpotLight3D.new()
	spot.light_color = Color("7aa7e8")
	spot.light_energy = 6.0
	spot.spot_range = 9.0
	spot.spot_angle = 24.0
	spot.spot_angle_attenuation = 0.35
	spot.spot_attenuation = 0.5
	spot.shadow_enabled = true
	spot.shadow_bias = 0.03
	spot.shadow_normal_bias = 1.0
	spot.shadow_blur = 1.2
	spot.shadow_caster_mask = 0xFFFFF & ~WINDOW_BARS
	put(win, spot, "WindowLight", Vector3(-2.4, 2.9, 1.0))
	spot.basis = Basis.looking_at(DESK - Vector3(-2.4, 2.9, 1.0), Vector3.UP)
	# Cold spill: the same 7500 K sky, wide, through the panes onto the flags. It casts shadows so
	# the mullions and transoms draw the window grid on the floor (a spot: outside the budget of
	# 3 shadowed point lights).
	var spill := SpotLight3D.new()
	spill.light_color = Color("8fb4ea")
	spill.light_energy = 3.2
	spill.spot_range = 8.0
	spill.spot_angle = 40.0
	spill.spot_angle_attenuation = 0.7
	spill.light_specular = 0.2
	spill.shadow_enabled = true
	spill.shadow_bias = 0.03
	spill.shadow_normal_bias = 1.0
	spill.shadow_blur = 0.6
	put(win, spill, "WindowSpill", Vector3(-1.6, 3.0, 1.1))
	spill.basis = Basis.looking_at(Vector3(1.9, 0, 1.7) - Vector3(-1.6, 3.0, 1.1), Vector3.UP)

	# ── sconce: always-on warm fill, no shadow (the lantern owns the shadow budget) ──
	var sconce := OmniLight3D.new()
	sconce.light_color = Color("ffd9a0")
	sconce.light_energy = 1.0
	sconce.omni_range = 6.5
	sconce.omni_attenuation = 1.4
	sconce.shadow_enabled = false
	put(scene, sconce, "Sconce", Vector3(4.6, 2.05, 2.4))
	var globe := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.07
	gm.height = 0.14
	var gmat := StandardMaterial3D.new()
	gmat.emission_enabled = true
	gmat.emission = Color("ffd9a0")
	gmat.emission_energy_multiplier = 2.2
	gmat.albedo_color = Color("fff1d6")
	gm.material = gmat
	globe.mesh = gm
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(sconce, globe, "Globe")
	mesh_box(sconce, "Bracket", Vector3(0.12, 0.03, 0.03), Vector3(0.07, -0.08, 0), iron)

	# ── furniture (unified catalog) ──
	var desk = Furniture.new()
	desk.recipe = "dining_table"
	# Oil-finished walnut from the unified catalog: roughness 0.65, metallic 0 (spec v2).
	desk.preset = "walnut_matte"
	desk.params = {"width": 1.5, "depth": 0.8, "height": 0.77}
	desk.station_size = Vector2(1.5, 0.8)
	desk.station_height = 0.77
	put(group("Furniture"), desk, "Desk", Vector3(DESK.x, 0, DESK.z))
	var shelf = Furniture.new()
	shelf.recipe = "bookshelf"
	shelf.params = {"width": 1.6, "bays": 2, "shelves": 4}
	shelf.station_size = Vector2(1.6, 0.4)
	put(group("Furniture"), shelf, "Bookshelf", Vector3(4.45, 0, 1.4), -PI * 0.5)
	var chair = Furniture.new()
	chair.glb = "res://assets/props/academy/academy_side_chair.glb"
	chair.preset = "walnut_varnish"
	put(group("Furniture"), chair, "Chair", Vector3(2.62, 0, 1.05), -0.7)

	# ── desk station: the kit at true scale, the desk's own interactable, the focus eye ──
	var station := put(scene, Node3D.new(), "DeskStation", DESK) as Node3D
	var kit := put(station, Node3D.new(), "DeskKit") as Node3D
	var note = Note.new()
	note.text_zh = NOTE_ZH
	note.text_en = NOTE_EN
	note.takeable = false
	# Balanced triangle (spec v2, V-04): the lantern back-left rakes warm light across the paper
	# and the watch; the sealed letter and the sheet (turned 10°) front-centre, side by side;
	# the watch front-right in its coiled chain.
	put(kit, note, "Note", Vector3(0.05, 0, 0.13), deg_to_rad(10.0))
	interactable(note, "note", "纸条", "Note", "拿起来读", "Pick up and read", "note_pick")
	var letter = Letter.new()
	put(kit, letter, "Letter", Vector3(-0.22, 0, 0.10), deg_to_rad(14.0))
	interactable(letter, "letter", "信", "Letter", "拿起", "Pick up", "letter_pick", Vector3(0, 0.012, 0), "note_read")
	var watch = Watch.new()
	put(kit, watch, "Watch", Vector3(0.38, 0, 0.14), deg_to_rad(-25.0))
	interactable(watch, "watch", "怀表", "Pocket watch", "拿起", "Pick up", "watch_pick", Vector3(0, 0.024, 0), "note_read")
	var lantern = Lantern.new()
	put(kit, lantern, "Lantern", Vector3(-0.48, 0, -0.20), deg_to_rad(15.0))
	interactable(lantern, "lantern", "提灯", "Lantern", "提起", "Lift", "lantern_take", Vector3(0, 0.16, 0), "note_read")
	# Soft lock within 1.6 m of the desk's front edge (and, at runtime, only when the hero does not
	# hide it from the camera).
	interactable(station, "desk", "书桌", "Writing desk", "俯身检视桌面", "Lean over the desk", "desk_focus", Vector3(0, 0.08, 0.32), "", Vector3(1.2, 1.6, 1.6))
	station.get_node("Interactable").name = "DeskInteractable"
	var eye := Marker3D.new()
	# Table_Focus_1P: 0.52 m above the top, over the front edge, looking 42° down.
	var eye_local := Vector3(0, 0.52, 0.62)
	put(station, eye, "FocusEye", eye_local)
	eye.basis = Basis.from_euler(Vector3(deg_to_rad(-42.0), 0, 0))
	put(station, Marker3D.new(), "StandSpot", Vector3(0, -DESK.y, 0.74))

	# ── the detective ──
	put(scene, Player.new(), "Player", Vector3(2.4, 0, 8.6))

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])
