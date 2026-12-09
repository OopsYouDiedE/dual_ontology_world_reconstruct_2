extends SceneTree
## Builds levels/sandbox/test_desk_calibration/test_desk_calibration.tscn — the desk calibration room (hand-feel benchmark for
## the desk kit). After building it is an ordinary authored scene: open it and drag things.
##   Godot --headless --path . -s levels/sandbox/test_desk_calibration/build_desk_calibration.gd
##
## Plan (x → east, z → south; walls 0.2 m thick, on the lines below):
##   study    x 0–6.4, z 0–5.6, a small Gothic reading room: walls rise 3.4 m to the springing
##            of one quadripartite rib vault (crown 5.1 m), clustered piers at the corners and
##            mid-walls carrying pointed wall arches, cracked stone flags. Walnut writing desk
##            1.50 × 0.80 m, top 0.77 m, against the north wall (centre 1.5, 0.75); a paired
##            lancet window (ArchBuilder gothic_lancet_bay) in the west wall beside it (cold
##            7500 K: a key light on the desk and a spill that lays the tracery on the flags),
##            bookcases along the east wall and the north wall's east bay, a dim warm sconce.
##   corridor x 1.7–3.1, z 5.6–10.6 (1.2 m clear, 3 m high: the shoulder cam's tight-hall test),
##            start at its south end facing the study door.
## Look reference: docs/production/media/desk_calibration/reference/ (spec v2 paint-overs).
## Spec: docs/design/desk-calibration-level.md.

const OUT := "res://levels/sandbox/test_desk_calibration/test_desk_calibration.tscn"
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Furniture := preload("res://world/hall/props/HallFurniture3D.gd")
const RenderProfile := preload("res://framework/rendering/AcademyRenderProfile.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const LevelScript := preload("res://levels/sandbox/test_desk_calibration/DeskCalibrationLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Note := preload("res://world/props/desk_kit/DeskNote3D.gd")
const Letter := preload("res://world/props/desk_kit/DeskLetter3D.gd")
const Lantern := preload("res://world/props/desk_kit/DeskLantern3D.gd")
const Watch := preload("res://world/props/desk_kit/PocketWatch3D.gd")
const Vault := preload("res://world/hall/gothic/GothicVault3D.gd")
const Column := preload("res://world/structure/StructureColumn3D.gd")
const Arch := preload("res://world/structure/StructureArch3D.gd")
const LancetRecipe := preload("res://world/building/recipes/Windows/RecipeGothicLancetBay.gd")

const H := 3.0
const STUDY := Vector2(6.4, 5.6)
## Study walls rise to the vault's springing; the corridor keeps a flat 3 m ceiling.
const SPRING := 3.4
const VAULT_RISE := 1.7
const WINDOW_Z := 1.1
## Window sill just above the desk top: from the desk the sill sits in frame, level with the work.
const WINDOW_SILL := 0.84
const EAST_DOOR_Z := 2.8
const FOCUS_YAW_DEG := 20.0
const DESK := Vector3(1.25, 0.77, 1.05)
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

func wall(node_name: String, a: Vector2, b: Vector2, mat: Material, openings := [], height := H) -> Node3D:
	var w = Wall.new()
	w.start_point = Vector3.ZERO
	w.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	w.wall_height = height
	w.wall_thickness = 0.2
	w.grid_snap = 0.0
	w.skirting_enabled = true
	w.wall_material = mat
	var ops: Array[Dictionary] = []
	for o in openings:
		ops.append({"from": o[0] - o[1] / 2.0, "to": o[0] + o[1] / 2.0, "bottom": o[2], "top": o[3]})
	w.openings = ops
	return put(group("Walls"), w, node_name, Vector3(a.x, 0, a.y))

func floor_room(room_id: String, x0: float, z0: float, x1: float, z1: float, mat: Material, ceil_mat: Material, ceil_y := H) -> void:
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
	if ceil_mat == null:
		# Under a vault: an invisible lid just above the crown keeps the camera probe inside.
		c.visible = false
	put(group("Ceilings"), c, "Ceiling_" + room_id, Vector3((x0 + x1) / 2, ceil_y + 0.08, (z0 + z1) / 2))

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

	# ── shell: a small Gothic reading room ──
	# Cool ashlar and dark slate (spec v2: a deep Prussian-blue room where the window and the
	# lantern are the only bright things); the flags carry joints and hairline cracks drawn as ink.
	var ashlar := RenderProfile.make_hall_finish(Color("5a6475"), 0.9, 0.07)
	var rib := RenderProfile.make_hall_finish(Color("74808f"), 0.86, 0.05)
	var floor_wood := RenderProfile.make_hall_finish(Color("4a3526"), 0.62, 0.08, true)
	var floor_stone := RenderProfile.make_hall_finish(Color("5b6472"), 0.86, 0.10)
	floor_stone.set_shader_parameter("flags", 1.0)
	var ceil_mat := RenderProfile.make_hall_finish(Color("3a414d"), 0.95, 0.04)
	var panel := RenderProfile.make_hall_finish(Color("3e2a1f"), 0.6, 0.06, true)
	floor_room("study", 0, 0, STUDY.x, STUDY.y, floor_stone, null, SPRING + VAULT_RISE)
	floor_room("corridor", 1.7, STUDY.y, 3.1, STUDY.y + 5.0, floor_wood, ceil_mat)
	wall("N_Study", Vector2(0, 0), Vector2(STUDY.x, 0), ashlar, [], SPRING)
	wall("W_Study", Vector2(0, 0), Vector2(0, STUDY.y), ashlar, [[WINDOW_Z, 1.9, WINDOW_SILL, 3.25]], SPRING)
	wall("E_Study", Vector2(STUDY.x, 0), Vector2(STUDY.x, STUDY.y), ashlar, [[EAST_DOOR_Z, 1.3, 0.0, 2.36]], SPRING)
	wall("S_Study", Vector2(0, STUDY.y), Vector2(STUDY.x, STUDY.y), ashlar, [[2.4, 1.24, 0.0, 2.26]], SPRING)
	wall("W_Corridor", Vector2(1.7, STUDY.y), Vector2(1.7, STUDY.y + 5.0), ashlar)
	wall("E_Corridor", Vector2(3.1, STUDY.y), Vector2(3.1, STUDY.y + 5.0), ashlar)
	wall("S_Corridor", Vector2(1.7, STUDY.y + 5.0), Vector2(3.1, STUDY.y + 5.0), ashlar)
	# East passage: through a deep pointed arch into a short, cold-lit vaulted passage whose far
	# end is another arch (the way on; the Explore_Carry shot frames it at the right).
	var vz0 := EAST_DOOR_Z - 0.8
	var vz1 := EAST_DOOR_Z + 0.8
	floor_room("passage", STUDY.x, vz0, STUDY.x + 2.4, vz1, floor_stone, ceil_mat)
	wall("N_Passage", Vector2(STUDY.x, vz0), Vector2(STUDY.x + 2.4, vz0), ashlar)
	wall("S_Passage", Vector2(STUDY.x, vz1), Vector2(STUDY.x + 2.4, vz1), ashlar)
	wall("E_Passage", Vector2(STUDY.x + 2.4, vz0), Vector2(STUDY.x + 2.4, vz1), ashlar)

	# One quadripartite rib vault over the study (its ribs land on the corner piers).
	var vault = Vault.new()
	vault.size = Vector2(STUDY.x - 0.2, STUDY.y - 0.2)
	vault.bays = 1
	vault.spring = SPRING
	vault.rise = VAULT_RISE
	vault.side_webs = true
	vault.rib_inset = 0.16
	put(group("Gothic"), vault, "Vault", Vector3(0.1, SPRING, 0.1))
	# Clustered piers at the corners and mid-walls; pointed wall arches between them frame the
	# bays (the desk sits in the north-west bay, the window in the west one).
	var piers := [Vector2(0.24, 0.24), Vector2(3.25, 0.22), Vector2(STUDY.x - 0.24, 0.24),
		Vector2(0.22, 3.0), Vector2(0.24, STUDY.y - 0.24), Vector2(4.1, STUDY.y - 0.22),
		Vector2(STUDY.x - 0.24, STUDY.y - 0.24)]
	for i in piers.size():
		var c = Column.new()
		c.style = Column.Style.CLUSTERED
		c.radius = 0.15
		c.height = SPRING
		c.base_height = 0.3
		c.capital_height = 0.24
		c.material = rib
		put(group("Gothic"), c, "Pier%d" % (i + 1), Vector3(piers[i].x, 0, piers[i].y))
	var arches := [[piers[0], piers[1]], [piers[1], piers[2]], [piers[3], piers[4]], [piers[5], piers[6]]]
	for i in arches.size():
		var ar = Arch.new()
		var a0: Vector2 = arches[i][0]
		var a1: Vector2 = arches[i][1]
		ar.start_point = Vector3.ZERO
		ar.end_point = Vector3(a1.x - a0.x, 0, a1.y - a0.y)
		ar.profile = Arch.Profile.POINTED
		ar.spring_height = 2.35
		ar.rise = 0.85
		ar.band = 0.16
		ar.depth = 0.14
		ar.jambs = false
		ar.fill_to = 0.0
		ar.material = rib
		ar.collision = false
		put(group("Gothic"), ar, "WallArch%d" % (i + 1), Vector3(a0.x, 0, a0.y))
	# The study door: a deep pointed stone arch with jambs, its spandrels filled to the opening.
	var door = Arch.new()
	door.start_point = Vector3.ZERO
	door.end_point = Vector3(1.24, 0, 0)
	door.profile = Arch.Profile.POINTED
	door.spring_height = 1.62
	door.rise = 0.62
	door.band = 0.26
	door.depth = 0.52
	door.jambs = true
	door.fill_to = 2.26
	door.material = rib
	door.collision = false
	put(group("Gothic"), door, "DoorArch", Vector3(1.78, 0, STUDY.y))
	for d in [[Vector3(STUDY.x, 0, EAST_DOOR_Z - 0.65), Vector3(0, 0, 1.3), 1.66, 0.7, 0.3, 0.42],
			[Vector3(STUDY.x + 2.4, 0, EAST_DOOR_Z - 0.55), Vector3(0, 0, 1.1), 1.5, 0.55, 0.18, 0.12]]:
		var ea = Arch.new()
		ea.start_point = Vector3.ZERO
		ea.end_point = d[1]
		ea.profile = Arch.Profile.POINTED
		ea.spring_height = d[2]
		ea.rise = d[3]
		ea.band = d[4]
		ea.depth = d[5]
		ea.jambs = true
		ea.fill_to = d[2] + d[3] + 0.02
		ea.material = rib
		ea.collision = false
		put(group("Gothic"), ea, "EastArch" if d[5] > 0.3 else "PassageArch", d[0])
	# Walnut wainscot on the north wall's east bay and the south wall (the bookcases stand on the
	# east wall), 1.1 m high with a moulded rail.
	var wainscot := [[Vector3(4.8, 0.55, 0.13), Vector3(2.6, 1.1, 0.05)], [Vector3(1.0, 0.55, STUDY.y - 0.13), Vector3(1.5, 1.1, 0.05)],
		[Vector3(5.0, 0.55, STUDY.y - 0.13), Vector3(2.2, 1.1, 0.05)]]
	for i in wainscot.size():
		var pos: Vector3 = wainscot[i][0]
		var sz: Vector3 = wainscot[i][1]
		mesh_box(group("Wainscot"), "Panel%d" % (i + 1), sz, pos, panel)
		mesh_box(group("Wainscot"), "Rail%d" % (i + 1), Vector3(sz.x + 0.04, 0.06, 0.09), pos + Vector3(0, 0.58, 0), panel)

	# ── window: an ArchBuilder paired lancet with tracery, night sky behind, cold light ──
	var win := group("Window")
	var lancet = LancetRecipe.new()
	lancet.recipe_parameters = {"width": 1.9, "height": 3.25, "sill_height": WINDOW_SILL, "bay_variant": 0}
	put(win, lancet, "LancetBay", Vector3(0.12, 0, WINDOW_Z), PI * 0.5)
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color("6f93c4")
	mesh_box(win, "NightSky", Vector3(0.02, 4.0, 5.0), Vector3(-1.6, 1.8, WINDOW_Z), sky, false)
	var spot := SpotLight3D.new()
	spot.light_color = Color("7aa7e8")
	spot.light_energy = 2.4
	spot.spot_range = 9.0
	spot.spot_angle = 20.0
	spot.spot_angle_attenuation = 0.35
	spot.spot_attenuation = 0.5
	spot.shadow_enabled = true
	spot.shadow_bias = 0.03
	spot.shadow_normal_bias = 1.0
	spot.shadow_blur = 1.2
	# The level puts the lancet's mullion and tracery on render layer 2 once the recipe has built:
	# the desk key light leaves that layer out of its shadow casters (no bars on the desk, V-01).
	spot.shadow_caster_mask = 0xFFFFF & ~WINDOW_BARS
	put(win, spot, "WindowLight", Vector3(-2.4, 2.9, WINDOW_Z - 0.1))
	spot.basis = Basis.looking_at(DESK - Vector3(-2.4, 2.9, WINDOW_Z - 0.1), Vector3.UP)
	# Cold spill: the same 7500 K sky, wide, through the lancets onto the flags; it casts shadows
	# so the mullion and the tracery draw the window on the floor (a spot: outside the budget of
	# 3 shadowed point lights).
	var spill := SpotLight3D.new()
	spill.light_color = Color("8fb4ea")
	spill.light_energy = 5.5
	spill.spot_range = 9.0
	spill.spot_angle = 32.0
	spill.spot_angle_attenuation = 0.7
	spill.light_specular = 0.2
	spill.shadow_enabled = true
	spill.shadow_bias = 0.015
	spill.shadow_normal_bias = 0.2
	spill.shadow_blur = 0.25
	spill.shadow_caster_mask = 0xFFFFF & ~WINDOW_BARS
	put(win, spill, "WindowSpill", Vector3(-1.8, 3.4, WINDOW_Z))
	spill.basis = Basis.looking_at(Vector3(2.3, 0, 2.2) - Vector3(-1.8, 3.4, WINDOW_Z), Vector3.UP)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("2b2d31")
	iron.metallic = 0.6
	iron.roughness = 0.55

	# The passage keeps the window's cold: a dim blue fill, no shadow.
	var cold := OmniLight3D.new()
	cold.light_color = Color("6d8fc4")
	cold.light_energy = 0.7
	cold.omni_range = 3.2
	cold.shadow_enabled = false
	put(scene, cold, "PassageCold", Vector3(STUDY.x + 1.6, 2.4, EAST_DOOR_Z))

	# ── sconce: always-on warm fill, no shadow (the lantern owns the shadow budget) ──
	var sconce := OmniLight3D.new()
	sconce.light_color = Color("ffd9a0")
	sconce.light_energy = 0.18
	sconce.omni_range = 2.6
	sconce.omni_attenuation = 1.8
	sconce.shadow_enabled = false
	put(scene, sconce, "Sconce", Vector3(5.3, 2.15, STUDY.y - 0.2), PI)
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
	# Victorian twin-pedestal writing desk (unified catalog, ArchBuilder StudyRecipes).
	desk.recipe = "pedestal_desk"
	# Oil-finished walnut from the unified catalog: roughness 0.65, metallic 0 (spec v2).
	desk.preset = "walnut_matte"
	desk.params = {"width": 1.5, "depth": 0.8, "height": 0.77}
	desk.station_size = Vector2(1.5, 0.8)
	desk.station_height = 0.77
	put(group("Furniture"), desk, "Desk", Vector3(DESK.x, 0, DESK.z))
	# Bookcases: two along the east wall, one in the north wall's east bay.
	var shelves := [[Vector3(STUDY.x - 0.35, 0, 1.05), -PI * 0.5, 1.4], [Vector3(STUDY.x - 0.35, 0, 4.45), -PI * 0.5, 1.5],
		[Vector3(4.8, 0, 0.35), 0.0, 2.2]]
	for i in shelves.size():
		var shelf = Furniture.new()
		shelf.recipe = "bookshelf"
		shelf.preset = "walnut_matte"
		shelf.params = {"width": shelves[i][2], "bays": 2, "shelves": 5}
		shelf.station_size = Vector2(shelves[i][2], 0.4)
		put(group("Furniture"), shelf, "Bookshelf%d" % (i + 1), shelves[i][0], shelves[i][1])
	var chair = Furniture.new()
	chair.recipe = "high_back_chair"
	chair.station_size = Vector2(0.5, 0.5)
	# Tucked behind the desk facing the room (matches ref_1/ref_4, clear of the front stand spot).
	put(group("Furniture"), chair, "Chair", Vector3(1.25, 0, 0.42), 0.15)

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
	# The sheet lies a little over the sealed envelope's right corner (spec v2 reference: natural
	# overlap, one thing laid on another, not two cards set out side by side).
	put(kit, note, "Note", Vector3(-0.015, 0.0045, 0.13), deg_to_rad(-9.0))
	interactable(note, "note", "纸条", "Note", "拿起来读", "Pick up and read", "note_pick")
	var letter = Letter.new()
	put(kit, letter, "Letter", Vector3(-0.17, 0, 0.07), deg_to_rad(8.0))
	interactable(letter, "letter", "信", "Letter", "拿起", "Pick up", "letter_pick", Vector3(0, 0.012, 0), "note_read")
	var watch = Watch.new()
	put(kit, watch, "Watch", Vector3(0.38, 0, 0.14), deg_to_rad(-25.0))
	interactable(watch, "watch", "怀表", "Pocket watch", "拿起", "Pick up", "watch_pick", Vector3(0, 0.024, 0), "note_read")
	# Set dressing (unified catalog): hardbacks and the inkwell with its quill at the back right,
	# loose written sheets at the right edge — someone was writing here a moment ago.
	var dressing := put(station, Node3D.new(), "Dressing") as Node3D
	for d in [["book_stack", Vector3(0.5, 0, -0.24), 0.25, {"count": 3, "seed": 3}],
			["inkwell_quill", Vector3(0.22, 0, -0.27), 0.4, {}],
			["loose_papers", Vector3(0.6, 0, 0.0), -0.35, {"count": 3, "seed": 5}],
			["book_stack", Vector3(-0.12, 0, -0.29), -0.1, {"count": 1, "seed": 11}]]:
		var f = Furniture.new()
		f.recipe = d[0]
		f.params = d[3]
		put(dressing, f, (d[0] as String).to_pascal_case() + str(dressing.get_child_count() + 1), d[1], d[2])
	var lantern = Lantern.new()
	put(kit, lantern, "Lantern", Vector3(-0.48, 0, -0.20), deg_to_rad(15.0))
	interactable(lantern, "lantern", "提灯", "Lantern", "提起", "Lift", "lantern_take", Vector3(0, 0.16, 0), "note_read")
	# Soft lock within 1.6 m of the desk's front edge (and, at runtime, only when the hero does not
	# hide it from the camera).
	interactable(station, "desk", "书桌", "Writing desk", "俯身检视桌面", "Lean over the desk", "desk_focus", Vector3(0, 0.08, 0.32), "", Vector3(1.2, 1.6, 1.6))
	station.get_node("Interactable").name = "DeskInteractable"
	var eye := Marker3D.new()
	# Table_Focus_1P: 0.52 m above the top, over the front edge right of centre, looking 42° down
	# and turned 20° toward the window, so the cold sill sits in the top-left corner (the light's
	# source in frame) and the desk reads at a slant, not square-on.
	var eye_local := Vector3(0.24, 0.52, 0.6)
	put(station, eye, "FocusEye", eye_local)
	eye.basis = Basis.from_euler(Vector3(deg_to_rad(-42.0), deg_to_rad(FOCUS_YAW_DEG), 0))
	put(station, Marker3D.new(), "StandSpot", Vector3(0, -DESK.y, 0.74))

	# ── the detective ──
	put(scene, Player.new(), "Player", Vector3(2.4, 0, STUDY.y + 4.4))

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])
