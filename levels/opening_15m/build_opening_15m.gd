extends SceneTree
## Builds res://levels/opening_15m/opening_15m_structure.tscn — the multi-storey 1900 opening level.
## ArchBuilder pieces only: SmartFloorZone3D / SmartWall3D / SmartStair3D / SmartRailing3D, a
## LevelMover3D lift, RoomLight3D lamps, plus authored props and Opening15mVisionMarker3D nodes.
## Catalog furniture is declared in the level manifest (AcademyFurnitureCatalog PBR refinement).
## Run: Godot --headless --path . -s res://levels/opening_15m/build_opening_15m.gd [-- --out=<scene path>]

const OUT := "res://levels/opening_15m/opening_15m_structure.tscn"
const Ambience := preload("res://levels/opening_15m/props/Opening15mAmbience.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Stair := preload("res://world/building/recipes/Stairs/SmartStair3D.gd")
const Railing := preload("res://world/building/recipes/Railings/SmartRailing3D.gd")
const Mover := preload("res://world/structure/LevelMover3D.gd")
const RoomLight := preload("res://world/structure/RoomLight3D.gd")
const Marker := preload("res://levels/opening_15m/props/Opening15mVisionMarker3D.gd")
const Figure := preload("res://levels/opening_15m/props/Opening15mFigure3D.gd")
const Layout := preload("res://levels/opening_15m/Opening15mLayout.gd")
const LevelScript := preload("res://levels/opening_15m/Opening15mLevel.gd")
const Catalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const H := Layout.H
const HT := Layout.HT
const YU := Layout.Y_UP
const YD := Layout.Y_DN
const DOOR := 3.0
const DOOR_TOP := 2.9

var scene: Node3D
var m_plaster: Material
var m_oak: Material
var m_slate: Material
var m_walnut: Material
var m_brass: Material
var m_iron: Material
var m_linen: Material
var m_leather: Material
var m_wax: Material
var m_deck: Material

func _initialize() -> void:
	build.call_deferred()

# ── authoring helpers ────────────────────────────────────────────────────────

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
	var host: Node = parent if parent != null else scene
	var g := host.get_node_or_null(node_name) as Node3D
	if g == null:
		g = put(host, Node3D.new(), node_name)
	return g

func rect(w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-w / 2.0, -d / 2.0), Vector2(w / 2.0, -d / 2.0), Vector2(w / 2.0, d / 2.0), Vector2(-w / 2.0, d / 2.0)])

## Wall from a to b (x,z). `doors`: world coordinate along the wall (3 m door) or
## [coord, width, bottom, top]. Walls must run in +x or +z direction.
func wall(node_name: String, a: Vector2, b: Vector2, doors := [], y := 0.0, height := H, mat: Material = null) -> Node3D:
	var w = Wall.new()
	w.start_point = Vector3.ZERO
	w.end_point = Vector3(b.x - a.x, 0.0, b.y - a.y)
	w.wall_height = height
	w.wall_thickness = 0.24
	w.grid_snap = 0.0
	w.skirting_enabled = true
	w.wall_material = mat if mat != null else m_plaster
	var along_x := absf(b.x - a.x) >= absf(b.y - a.y)
	var ops: Array[Dictionary] = []
	for d in doors:
		var coord: float
		var width := DOOR
		var bottom := 0.0
		var top := DOOR_TOP
		if d is Array:
			coord = float(d[0]); width = float(d[1]); bottom = float(d[2]); top = float(d[3])
		else:
			coord = float(d)
		var along := (coord - a.x) if along_x else (coord - a.y)
		ops.append({"from": along - width / 2.0, "to": along + width / 2.0, "bottom": bottom, "top": minf(top, height - 0.1)})
	w.openings = ops
	return put(group("Walls"), w, node_name, Vector3(a.x, y, a.y))

func floor_rect(room_id: String, x0: float, z0: float, x1: float, z1: float, y := 0.0, ceil_h := 0.0, mat: Material = null, thick := 0.2) -> Node3D:
	var f = FloorZone.new()
	f.room_id = room_id
	f.polygon = rect(x1 - x0, z1 - z0)
	f.floor_thickness = thick
	f.show_grid = false
	f.floor_material = mat if mat != null else m_slate
	f.ceiling_enabled = ceil_h > 0.0
	if ceil_h > 0.0:
		f.ceiling_height = ceil_h
		f.ceiling_material = m_plaster
	return put(group("Floors"), f, "Floor_" + room_id, Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5))

func stair(node_name: String, from: Vector3, to: Vector3, width := 2.4, rails := true) -> Node3D:
	var s = Stair.new()
	s.start_point = Vector3.ZERO
	s.end_point = to - from
	s.stair_width = width
	s.has_left_railing = rails
	s.has_right_railing = rails
	s.stair_material = m_oak
	s.railing_material = m_iron
	return put(group("Stairs"), s, node_name, from)

func railing(node_name: String, pts: Array) -> Node3D:
	var r = Railing.new()
	r.railing_height = 1.0
	r.railing_material = m_iron
	var origin: Vector3 = pts[0]
	var local := PackedVector3Array()
	for p in pts:
		local.append((p as Vector3) - origin)
	put(group("Railings"), r, node_name, origin)
	r.set_points(local)
	return r

## `parent` (optional): author the light under that node instead of "Lamps"; `pos` is then local.
func lamp(node_name: String, pos: Vector3, kind := "lamp", rng := 11.0, energy := 1.5, col := Color(1.0, 0.86, 0.66), shadow := false, parent: Node = null) -> Node3D:
	var l = RoomLight.new()
	l.kind = kind
	l.omni_range = rng
	l.light_energy = energy
	l.light_color = col
	l.shadow_enabled = shadow
	return put(parent if parent != null else group("Lamps"), l, node_name, pos)

func box(parent: Node, node_name: String, pos: Vector3, size: Vector3, mat: Material, yaw := 0.0, collide := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	put(parent, mi, node_name, pos, yaw)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		put(mi, sb, "Body")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		put(sb, cs, "Shape")
	return mi

func cyl(parent: Node, node_name: String, pos: Vector3, radius: float, height: float, mat: Material, collide := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 20
	mi.mesh = cm
	mi.material_override = mat
	put(parent, mi, node_name, pos)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		put(mi, sb, "Body")
		var cs := CollisionShape3D.new()
		var cshape := CylinderShape3D.new()
		cshape.radius = radius
		cshape.height = height
		cs.shape = cshape
		put(sb, cs, "Shape")
	return mi

func sphere(parent: Node, node_name: String, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.material_override = mat
	put(parent, mi, node_name, pos)
	return mi

func glow_mat(col: Color, energy := 1.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m

func plain_mat(col: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func label(parent: Node, text: String, pos: Vector3, size := 0.0045, col := Color(1.0, 0.95, 0.8), yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = size
	l.font_size = 64
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.no_depth_test = false
	put(parent, l, "Label_" + text.replace(" ", "_").substr(0, 18), pos, yaw)
	return l

## A vision marker: probe + authored visual children (added by the caller afterwards).
func marker(id: String, tag: String, room: String, state: String) -> Node3D:
	var spec: Dictionary = Layout.MARKERS[id]
	var mk = Marker.new()
	mk.vision_id = id
	mk.vision_tag = tag
	mk.vision_room = room
	mk.vision_state = state
	mk.probe_size = spec.size
	return put(group("Markers"), mk, "VM_" + id, spec.pos)

func figure(parent: Node, node_name: String, hero: String, pos: Vector3, yaw: float) -> Node3D:
	var f = Figure.new()
	f.hero_id = hero
	return put(parent, f, node_name, pos, yaw)

func hearth_plate(id: String, room: String, radius: float) -> void:
	var mk = marker(id, "warm_tile", room, "warm")
	cyl(mk, "BrassRing", Vector3(0, -0.07, 0), radius, 0.03, m_brass)
	cyl(mk, "WarmInlay", Vector3(0, -0.05, 0), radius - 0.22, 0.03, glow_mat(Color(1.0, 0.55, 0.2), 0.9))

func hung_lamp(id: String, tag: String, room: String, rod_len: float, pipe_id: String, pipe_pos: Vector3) -> void:
	var mk = marker(id, tag, room, "normal")
	var spec: Dictionary = Layout.MARKERS[id]
	cyl(mk, "Rod", Vector3(0, rod_len * 0.5 + 0.3, 0), 0.03, rod_len, m_iron)
	var shade := cyl(mk, "Shade", Vector3(0, 0.0, 0), 0.34, 0.5, m_brass)
	var flame := sphere(mk, "Flame", Vector3(0, -0.02, 0), 0.2, glow_mat(Color(1.0, 0.8, 0.45), 1.5))
	var glow := lamp("Glow_" + id, spec.pos + Vector3(0, -0.3, 0), "lamp", 9.0, 1.4, Color(1.0, 0.8, 0.5), false)
	mk.tint_target = mk.get_path_to(flame)
	mk.tint_colors = {"cyan": Color(0.15, 1.0, 0.75), "normal": Color(1.0, 0.8, 0.45)}
	mk.light_target = mk.get_path_to(glow)
	mk.light_colors = {"cyan": Color(0.15, 1.0, 0.75), "normal": Color(1.0, 0.8, 0.5)}
	var pm = marker(pipe_id, "copper_pipe", room, "ready")
	cyl(pm, "Pipe", Vector3(0, 0, 0), 0.11, 2.8, plain_mat(Color(0.72, 0.4, 0.2), 0.35, 0.85))
	cyl(pm, "CollarLow", Vector3(0, -0.9, 0), 0.17, 0.12, m_brass)
	cyl(pm, "CollarHigh", Vector3(0, 0.9, 0), 0.17, 0.12, m_brass)

func gate_sign(id: String, text: String, tag: String, room: String, yaw: float) -> void:
	var mk = marker(id, tag, room, "open")
	var panel := box(mk, "Panel", Vector3.ZERO, Vector3(0.18, 0.9, 3.0) if absf(sin(yaw)) < 0.5 else Vector3(3.0, 0.9, 0.18), glow_mat(Color(0.3, 1.0, 0.4), 1.1))
	mk.tint_target = mk.get_path_to(panel)
	mk.tint_colors = {
		"open": Color(0.3, 1.0, 0.4), "double_tick": Color(1.0, 0.2, 0.2), "phase_locked": Color(1.0, 0.7, 0.2),
		"locked": Color(0.45, 0.45, 0.5), "idle": Color(0.3, 1.0, 0.4),
	}
	label(mk, text, Vector3(0, 0.7, 0), 0.004, Color(1, 1, 1))

func gallery_rail(node_name: String, a: Vector3, b: Vector3) -> void:
	railing(node_name, [a, b])

# ── build ────────────────────────────────────────────────────────────────────

func build() -> void:
	scene = Structure.new()
	scene.name = "Opening15mStructure"
	scene.template_id = "opening_15m"
	scene.room_label = "Metropolitan Transit Station & Grand Hotel"
	m_plaster = Catalog.material("linen_cream")
	m_oak = Catalog.material("oak_aged")
	m_slate = Catalog.material("slate_honed")
	m_walnut = Catalog.material("walnut_matte")
	m_brass = Catalog.material("brass_antique")
	m_iron = Catalog.material("iron_wrought")
	m_linen = Catalog.material("linen_cream")
	m_leather = Catalog.material("leather_oxblood")
	m_wax = Catalog.material("beeswax")
	m_deck = Catalog.material("iron_wrought")
	group("Walls"); group("Floors"); group("Stairs"); group("Railings"); group("Lamps"); group("Markers"); group("Props")

	_hotel_wing()
	_atrium()
	_dining()
	_archive()
	_concourse_and_lift()
	_clocktower()
	_platform()
	_spiral()
	_lighting()
	_dressing()
	_ambience()

	var level_node := Node3D.new()
	level_node.set_script(LevelScript)
	put(scene, level_node, "Level")

	var out := OUT
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var packed := PackedScene.new()
	var perr := packed.pack(scene)
	assert(perr == OK, "pack opening_15m failed: %d" % perr)
	var serr := ResourceSaver.save(packed, out)
	print("Saved %s: %s (%d nodes)" % [out, error_string(serr), scene.find_children("*", "", true, false).size()])
	scene.queue_free()
	await process_frame
	quit(0 if serr == OK else 1)

# ── 302 / 304 / corridor ─────────────────────────────────────────────────────

func _hotel_wing() -> void:
	# 304 (4.2 m) and 302 (9.6 m: the winding stair rises in it)
	floor_rect("r304", -10, -192, 10, -174, 0.0, H, m_walnut)
	floor_rect("r302", -10, -174, 10, -156, 0.0, HT, m_walnut)
	wall("r304_n", Vector2(-10, -192), Vector2(10, -192), [], 0.0, H)
	wall("r304_w", Vector2(-10, -192), Vector2(-10, -174), [], 0.0, H)
	wall("r304_e", Vector2(10, -192), Vector2(10, -174), [], 0.0, H)
	wall("r304_s", Vector2(-10, -174), Vector2(10, -174), [0.0], 0.0, HT)
	wall("r302_w", Vector2(-10, -174), Vector2(-10, -156), [], 0.0, HT)
	wall("r302_e", Vector2(10, -174), Vector2(10, -156), [], 0.0, HT)
	wall("r302_s", Vector2(-10, -156), Vector2(10, -156), [0.0], 0.0, HT)

	# North corridor (S-01) with three brass-threshold alcoves
	floor_rect("north_corridor", -4.5, -156, 4.5, 0, 0.0, H, m_walnut)
	wall("nc_w", Vector2(-4.5, -156), Vector2(-4.5, 0), [-119.0, -31.0], 0.0, H)
	wall("nc_e", Vector2(4.5, -156), Vector2(4.5, 0), [-75.0], 0.0, H)
	for spec in [["a", -15.0, -4.5, -124.0, -114.0, "alcove_a"], ["b", 4.5, 15.0, -80.0, -70.0, "alcove_b"], ["c", -15.0, -4.5, -36.0, -26.0, "alcove_c"]]:
		var tag: String = spec[0]
		floor_rect(spec[5], spec[1], spec[3], spec[2], spec[4], 0.0, H, m_walnut)
		wall("alc%s_n" % tag, Vector2(spec[1], spec[3]), Vector2(spec[2], spec[3]), [], 0.0, H)
		wall("alc%s_s" % tag, Vector2(spec[1], spec[4]), Vector2(spec[2], spec[4]), [], 0.0, H)
		var outer: float = spec[1] if tag != "b" else spec[2]
		wall("alc%s_o" % tag, Vector2(outer, spec[3]), Vector2(outer, spec[4]), [], 0.0, H)
	for id in ["a", "b", "c"]:
		var side := -1.0 if id != "b" else 1.0
		var zc: float = {"a": -119.0, "b": -75.0, "c": -31.0}[id]
		var tm = marker("thresh_alc" + id, "copper_threshold", "alcove_" + id, "ready")
		box(tm, "BrassSill", Vector3.ZERO, Vector3(1.3, 0.08, 3.4), m_brass)
		hearth_plate("hearth_alc" + id, "alcove_" + id, 2.1)
		box(group("Props"), "AlcoveBench_" + id, Vector3(side * 13.5, 0.4, zc), Vector3(0.9, 0.8, 3.0), m_oak, 0.0, true)

	# Corridor props: striped wallpaper that shivers when the coordinates drift (S-01)
	var wp = marker("wallpaper_nc", "wallpaper_strip", "north_corridor", "steady")
	for i in 22:
		var stripe := box(wp, "Stripe_%02d" % i, Vector3(0.0, 0.0, -50.0 + i * 5.0), Vector3(0.05, 2.4, 2.2), plain_mat(Color(0.55, 0.2, 0.22) if i % 2 == 0 else Color(0.82, 0.7, 0.5), 0.9))
		stripe.position.x = 0.0
	# the marker sits on the west wall; strips are authored relative to it
	hung_lamp("lamp_nc_1", "gas_lamp", "north_corridor", 1.0, "pipe_nc_1", Vector3.ZERO)
	hung_lamp("lamp_nc_2", "gas_lamp", "north_corridor", 1.0, "pipe_nc_2", Vector3.ZERO)

	# 302: notice, anchor desk + coin, hearth; 304: page, lecture leaf, Hale
	hearth_plate("hearth_302", "room_302", 3.2)
	var notice = marker("notice_302", "official_notice", "room_302", "unread")
	box(notice, "Paper", Vector3.ZERO, Vector3(1.0, 1.3, 0.04), plain_mat(Color(0.93, 0.9, 0.78), 0.95))
	label(notice, "NOTICE", Vector3(0, 0.85, 0.1), 0.004)
	var anchor302 = marker("anchor_desk_302", "s02_anchor_desk", "room_302", "unanchored")
	cyl(anchor302, "Coin", Vector3(0, -0.2, 0.0), 0.06, 0.01, m_brass)
	var spiral_top = marker("spiral_302_top", "s06_spiral_top", "room_302", "sealed")
	box(spiral_top, "Plate", Vector3(0.6, -0.1, 0), Vector3(0.05, 0.5, 1.4), m_brass)
	label(spiral_top, "WIND UP", Vector3(0, 0.7, 0), 0.004, Color(0.8, 1.0, 0.9))

	var page = marker("page_304", "charred_page_304", "room_304", "unread")
	box(page, "Leaf", Vector3(0, -0.15, 0), Vector3(0.9, 0.02, 0.7), plain_mat(Color(0.12, 0.09, 0.07), 1.0))
	label(page, "CHARRED PAGE", Vector3(0, 0.75, 0), 0.004, Color(1.0, 0.6, 0.4))
	var lec = marker("lecture_304", "lecture_leaf", "room_304", "unread")
	box(lec, "Leaf", Vector3(0, -0.1, 0), Vector3(0.7, 0.02, 0.5), plain_mat(Color(0.88, 0.85, 0.75), 0.9))
	label(lec, "RED-CROSS LEAF", Vector3(0, 0.75, 0), 0.004, Color(1.0, 0.4, 0.4))
	hung_lamp("lamp_304", "gas_lamp", "room_304", 1.0, "pipe_304", Vector3.ZERO)
	var hale = marker("hale_actor", "companion_hale", "room_304", "telegraph_valve")
	figure(hale, "Hale", "hale", Vector3(0, -1.4, 0), PI)
	label(hale, "HALE", Vector3(0, 1.3, 0), 0.004, Color(0.6, 0.8, 1.0))

# ── Atrium: double height, gallery ring, two flights, Foucault pendulum, lift closet ──

func _atrium() -> void:
	floor_rect("atrium", -22, 0, 22, 32, 0.0, HT, m_slate)
	wall("atr_n", Vector2(-22, 0), Vector2(22, 0), [0.0], 0.0, HT, m_oak)
	wall("atr_w", Vector2(-22, 0), Vector2(-22, 32), [16.0], 0.0, HT, m_oak)
	wall("atr_e", Vector2(22, 0), Vector2(22, 32), [16.0], 0.0, HT, m_oak)
	wall("atr_s", Vector2(-22, 32), Vector2(22, 32), [-14.0, 0.0, 14.0, [0.0, 3.0, YU, YU + 2.9]], 0.0, HT, m_oak)
	# gallery ring at +4.8 (west strip, east strip, south bridge) and the catwalk landing
	floor_rect("gallery_w", -22, 11, -15, 30, YU, 0.0, m_walnut, 0.35)
	floor_rect("gallery_e", 15, 11, 22, 30, YU, 0.0, m_walnut, 0.35)
	floor_rect("gallery_s", -15, 26, 15, 30, YU, 0.0, m_walnut, 0.35)
	stair("Stair_Atrium_W", Vector3(-18.5, 0.0, 2.0), Vector3(-18.5, YU, 11.0))
	stair("Stair_Atrium_E", Vector3(18.5, 0.0, 2.0), Vector3(18.5, YU, 11.0))
	gallery_rail("Rail_Gallery_W", Vector3(-15.0, YU, 12.0), Vector3(-15.0, YU, 26.0))
	gallery_rail("Rail_Gallery_S", Vector3(-15.0, YU, 26.0), Vector3(15.0, YU, 26.0))
	gallery_rail("Rail_Gallery_E", Vector3(15.0, YU, 26.0), Vector3(15.0, YU, 12.0))

	# Foucault pendulum, Brouwer pin disc, brazier tile, gate signs, chime plate
	# Precession (slow yaw) > Pivot (swing about x, at the ceiling hook) > Cable + Bob; the
	# marker body itself stays still. Opening15mAmbience animates both.
	var bob = marker("pendulum_bob", "foucault_pendulum", "pendulum_atrium", "safe")
	var precess := put(bob, Node3D.new(), "Precession")
	var pivot := put(precess, Node3D.new(), "Pivot", Vector3(0, 6.65, 0))
	cyl(pivot, "Cable", Vector3(0, -3.3, 0), 0.015, 6.6, m_iron)
	var bob_mesh := sphere(pivot, "Bob", Vector3(0, -6.65, 0), 0.55, m_brass)
	bob.tint_target = bob.get_path_to(bob_mesh)
	bob.tint_colors = {"safe": Color(0.85, 0.62, 0.25), "double_tick": Color(1.0, 0.2, 0.2)}
	var pin = marker("fixed_point_s03", "brouwer_pin", "pendulum_atrium", "idle")
	var pin_disc := cyl(pin, "Disc", Vector3(0, -0.12, 0), 1.7, 0.04, m_brass)
	pin.tint_target = pin.get_path_to(pin_disc)
	pin.tint_colors = {"idle": Color(0.8, 0.6, 0.25), "shift_active": Color(1.0, 0.25, 0.2)}
	label(pin, "FIXED POINT", Vector3(0, 0.6, 0), 0.004, Color(1, 0.8, 0.6))
	hearth_plate("hearth_atrium", "pendulum_atrium", 2.7)
	gate_sign("gate_west_sign", "WEST GATE", "t01_gate", "pendulum_atrium", 0.0)
	gate_sign("gate_east_sign", "EAST GATE", "t01_gate", "pendulum_atrium", 0.0)
	var chime = marker("chime_indicator", "t02_chime", "pendulum_atrium", "quiet")
	var chime_bar := box(chime, "Plate", Vector3.ZERO, Vector3(3.0, 0.5, 0.15), glow_mat(Color(0.35, 0.4, 0.5), 0.5))
	chime.tint_target = chime.get_path_to(chime_bar)
	chime.tint_colors = {"quiet": Color(0.35, 0.4, 0.5), "imminent": Color(1.0, 0.75, 0.2)}
	label(chime, "CHIME", Vector3(0, 0.55, 0), 0.004)

# ── Dining salon + cellar below ──────────────────────────────────────────────

func _dining() -> void:
	floor_rect("dining_a", -130, 4, -113, 28, 0.0, H, m_walnut)
	floor_rect("dining_b", -113, 4, -104, 20.8, 0.0, H, m_walnut)
	floor_rect("dining_c", -113, 23.2, -104, 28, 0.0, H, m_walnut)
	floor_rect("dining_d", -104, 4, -22, 28, 0.0, H, m_walnut)
	wall("din_n", Vector2(-130, 4), Vector2(-22, 4), [], 0.0, H, m_plaster)
	wall("din_s", Vector2(-130, 28), Vector2(-22, 28), [], 0.0, H, m_plaster)
	wall("din_w", Vector2(-130, 4), Vector2(-130, 28), [], 0.0, H, m_plaster)
	# cellar (y -4.8): stair, rails round the well, vault walls
	floor_rect("cellar", -128, 6, -100, 26, YD, 0.0, m_slate)
	wall("cel_n", Vector2(-128, 6), Vector2(-100, 6), [], YD, 4.6, m_slate)
	wall("cel_s", Vector2(-128, 26), Vector2(-100, 26), [], YD, 4.6, m_slate)
	wall("cel_w", Vector2(-128, 6), Vector2(-128, 26), [], YD, 4.6, m_slate)
	wall("cel_e", Vector2(-100, 6), Vector2(-100, 26), [], YD, 4.6, m_slate)
	stair("Stair_Cellar", Vector3(-113.0, YD, 22.0), Vector3(-104.0, 0.0, 22.0))

	var boot = marker("boot_u02", "displaced_boot", "dining_salon", "on_table")
	box(boot, "Sole", Vector3(0, -0.28, 0), Vector3(0.34, 0.06, 0.9), plain_mat(Color(0.12, 0.08, 0.05), 0.9))
	box(boot, "Shaft", Vector3(0, -0.04, -0.12), Vector3(0.3, 0.5, 0.34), plain_mat(Color(0.2, 0.12, 0.07), 0.85))
	var mud := box(boot, "Mud", Vector3(0, -0.22, 0.2), Vector3(0.36, 0.14, 0.4), plain_mat(Color(0.28, 0.2, 0.1), 1.0))
	mud.name = "Mud"
	label(boot, "BOOT", Vector3(0, 0.55, 0), 0.004)
	var rack = marker("shoerack_u02", "shoe_rack", "dining_salon", "empty")
	box(rack, "Rail", Vector3(0, 0.0, 0), Vector3(1.8, 0.08, 0.5), m_iron)
	label(rack, "SHOE RACK", Vector3(0, 0.7, 0), 0.004)
	var sign = marker("sign_c03", "literal_sign_c03", "dining_salon", "active")
	box(sign, "Slab", Vector3(0, 0.0, 0), Vector3(0.14, 0.9, 2.4), Catalog.material("slate_honed"))
	cyl(sign, "PostA", Vector3(0, -1.2, -1.0), 0.06, 2.4, m_iron)
	cyl(sign, "PostB", Vector3(0, -1.2, 1.0), 0.06, 2.4, m_iron)
	label(sign, "STEP ON MARBLE ONLY", Vector3(0.15, 0.1, 0), 0.0035, Color(1, 0.9, 0.5), PI / 2.0)
	var cart = marker("cart_c03", "luggage_cart", "dining_salon", "ready")
	box(cart, "Bed", Vector3(0, -0.4, 0), Vector3(2.0, 0.12, 1.2), m_oak)
	box(cart, "Handle", Vector3(-1.0, 0.1, 0), Vector3(0.06, 0.9, 1.2), m_brass)
	for sx in [-0.8, 0.8]:
		for sz in [-0.5, 0.5]:
			var w := cyl(cart, "Wheel_%s_%s" % [str(sx), str(sz)], Vector3(sx, -0.62, sz), 0.2, 0.08, m_iron)
			w.rotation.x = PI / 2.0
	label(cart, "CART", Vector3(0, 0.55, 0), 0.004)
	hearth_plate("hearth_dining", "dining_salon", 2.7)
	hearth_plate("hearth_cellar", "dining_cellar", 2.3)
	_seal("seal_1_dining", "relay_seal_1", "dining_cellar", "SEAL I")

func _seal(id: String, tag: String, room: String, text: String) -> void:
	var s = marker(id, tag, room, "available")
	box(s, "Pedestal", Vector3(0, -0.6, 0), Vector3(0.9, 1.1, 0.9), m_slate, 0.0, true)
	var disc := cyl(s, "SealDisc", Vector3(0, 0.1, 0), 0.34, 0.12, m_brass)
	cyl(s, "Wax", Vector3(0, 0.18, 0), 0.22, 0.06, glow_mat(Color(0.65, 0.1, 0.1), 0.6))
	s.tint_target = s.get_path_to(disc)
	s.tint_colors = {"available": Color(0.82, 0.65, 0.3), "locked_u02": Color(0.4, 0.4, 0.42), "locked_i05": Color(0.4, 0.4, 0.42), "collected": Color(0.25, 0.25, 0.25)}
	label(s, text, Vector3(0, 0.7, 0), 0.004, Color(1, 0.9, 0.5))

# ── Archive vault + loft above ───────────────────────────────────────────────

func _archive() -> void:
	floor_rect("archive", 22, 4, 130, 28, 0.0, HT, m_walnut)
	wall("arc_n", Vector2(22, 4), Vector2(130, 4), [], 0.0, HT, m_oak)
	wall("arc_s", Vector2(22, 28), Vector2(130, 28), [], 0.0, HT, m_oak)
	wall("arc_e", Vector2(130, 4), Vector2(130, 28), [], 0.0, HT, m_oak)
	floor_rect("loft", 93, 6, 128, 26, YU, 0.0, m_walnut, 0.35)
	stair("Stair_Loft", Vector3(84.0, 0.0, 16.0), Vector3(93.0, YU, 16.0))
	railing("Rail_Loft_N", [Vector3(93.0, YU, 6.5), Vector3(93.0, YU, 14.6)])
	railing("Rail_Loft_S", [Vector3(93.0, YU, 17.4), Vector3(93.0, YU, 25.5)])
	hearth_plate("hearth_archive", "archive_vault", 2.7)
	var anchor = marker("anchor_desk_arc", "s02_anchor_desk", "archive_vault", "unanchored")
	cyl(anchor, "Coin", Vector3(0, -0.3, 0), 0.06, 0.01, m_brass)
	var code = marker("antimeme_code", "antimeme_code", "archive_vault", "visible")
	var board := box(code, "Board", Vector3.ZERO, Vector3(2.0, 1.2, 0.08), Catalog.material("slate_honed"))
	label(code, "7 - 3 - 9", Vector3(0, 0.0, 0.12), 0.006, Color(1, 1, 1))
	code.tint_target = code.get_path_to(board)
	code.tint_colors = {"visible": Color(0.2, 0.22, 0.25), "transcribed": Color(0.15, 0.3, 0.2)}
	var wallm = marker("antimeme_wall", "antimeme_door", "archive_vault", "erased")
	var slab := box(wallm, "Slab", Vector3.ZERO, Vector3(1.6, 2.4, 0.2), plain_mat(Color(0.86, 0.84, 0.78), 0.95))
	wallm.tint_target = wallm.get_path_to(slab)
	wallm.tint_colors = {"erased": Color(0.86, 0.84, 0.78), "anchored_open": Color(0.35, 0.8, 0.5)}
	label(wallm, "NO DOOR HERE", Vector3(0, 1.4, 0.15), 0.004, Color(0.6, 0.6, 0.6))
	var tele = marker("telegraph_i02", "i02_telegraph", "archive_loft", "ready")
	box(tele, "Case", Vector3(0, -0.1, 0), Vector3(1.8, 0.7, 0.9), m_walnut)
	var drum := cyl(tele, "Drum", Vector3(0, 0.45, 0), 0.3, 0.5, m_brass)
	drum.rotation.z = PI / 2.0
	var tlamp := sphere(tele, "Lamp", Vector3(0.7, 0.62, 0.3), 0.1, glow_mat(Color(0.3, 1.0, 0.4), 1.5))
	tele.tint_target = tele.get_path_to(tlamp)
	tele.tint_colors = {"ready": Color(0.3, 1.0, 0.4), "blank_dots": Color(1.0, 0.2, 0.2), "done": Color(0.4, 0.4, 0.45)}
	label(tele, "TELEGRAPH", Vector3(0, 1.1, 0), 0.004)
	_seal("seal_2_archive", "relay_seal_2", "archive_loft", "SEAL II")

# ── Waiting concourse (tall), freight-lift closet + pit, service tunnel, catwalk ──

func _concourse_and_lift() -> void:
	floor_rect("conc_nw", -72, 32, -3, 37, 0.0, HT, m_slate)
	floor_rect("conc_ne", 3, 32, 72, 37, 0.0, HT, m_slate)
	floor_rect("conc_main", -72, 37, 72, 88, 0.0, HT, m_slate)
	wall("wait_n_w", Vector2(-72, 32), Vector2(-22, 32), [], 0.0, HT, m_slate)
	wall("wait_n_e", Vector2(22, 32), Vector2(72, 32), [], 0.0, HT, m_slate)
	wall("wait_w", Vector2(-72, 32), Vector2(-72, 88), [], 0.0, HT, m_slate)
	wall("wait_e", Vector2(72, 32), Vector2(72, 88), [], 0.0, HT, m_slate)
	wall("wait_s_w", Vector2(-72, 88), Vector2(-22, 88), [], 0.0, HT, m_slate)
	wall("wait_s_e", Vector2(22, 88), Vector2(72, 88), [], 0.0, HT, m_slate)
	wall("wait_s_c", Vector2(-22, 88), Vector2(22, 88), [-14.0, 14.0, [0.0, 3.0, YU, YU + 2.9]], 0.0, HT, m_slate)
	# freight-lift closet (ground) over its pit, service tunnel below the concourse (S-05)
	wall("lift_w", Vector2(-3, 32), Vector2(-3, 37), [], 0.0, H, m_iron)
	wall("lift_e", Vector2(3, 32), Vector2(3, 37), [], 0.0, H, m_iron)
	wall("lift_s", Vector2(-3, 37), Vector2(3, 37), [], 0.0, H, m_iron)
	box(group("Props"), "LiftRoof", Vector3(0, H + 0.1, 34.5), Vector3(6.0, 0.2, 5.0), m_iron)
	floor_rect("lift_pit", -2.9, 32.1, 2.9, 36.9, YD, 0.0, m_slate)
	wall("pit_w", Vector2(-3, 32), Vector2(-3, 37), [], YD, 4.8, m_slate)
	wall("pit_e", Vector2(3, 32), Vector2(3, 37), [], YD, 4.8, m_slate)
	wall("pit_n", Vector2(-3, 32), Vector2(3, 32), [], YD, 4.8, m_slate)
	wall("pit_s", Vector2(-3, 37), Vector2(3, 37), [0.0], YD, 4.8, m_slate)
	floor_rect("tunnel", -1.8, 37, 1.8, 93.5, YD, 0.0, m_slate)
	wall("tun_w", Vector2(-1.8, 37), Vector2(-1.8, 102.5), [], YD, 4.6, m_slate)
	wall("tun_e", Vector2(1.8, 37), Vector2(1.8, 102.5), [], YD, 4.6, m_slate)
	var car := Mover.new()
	car.open_offset = Vector3(0, YD, 0)
	car.duration = 5.5
	car.plan_size = Vector2(5.8, 4.8)
	put(group("Props"), car, "FreightLift", Vector3(0, 0, 34.5))
	box(car, "CarDeck", Vector3(0, -0.12, 0), Vector3(5.8, 0.24, 4.8), m_deck, 0.0, false)
	var car_body := AnimatableBody3D.new()
	car_body.sync_to_physics = false
	car_body.collision_layer = 1
	car_body.collision_mask = 0
	put(car, car_body, "CarBody", Vector3(0, -0.12, 0))
	var car_shape := CollisionShape3D.new()
	var car_box := BoxShape3D.new()
	car_box.size = Vector3(5.8, 0.24, 4.8)
	car_shape.shape = car_box
	put(car_body, car_shape, "Shape")
	for sx in [-2.7, 2.7]:
		box(car, "Gate_%s" % str(sx), Vector3(sx, 0.9, 0), Vector3(0.1, 1.8, 4.8), m_brass)
	var lp = marker("lift_panel", "s05_lift", "freight_lift", "active")
	box(lp, "Panel", Vector3.ZERO, Vector3(0.9, 0.7, 0.12), m_brass)
	sphere(lp, "Button", Vector3(0, 0, 0.1), 0.09, glow_mat(Color(1.0, 0.7, 0.2), 1.4))
	label(lp, "FREIGHT LIFT - DOWN", Vector3(0, 0.7, 0.1), 0.0035, Color(0.8, 0.9, 1.0))
	# catwalk (y +4.8): atrium gallery -> clock-hall mezzanine, 3 m wide, over the concourse
	floor_rect("catwalk", -1.5, 30, 1.5, 88, YU, 0.0, m_deck, 0.3)
	railing("Rail_Catwalk_W", [Vector3(-1.5, YU, 33.0), Vector3(-1.5, YU, 87.0)])
	railing("Rail_Catwalk_E", [Vector3(1.5, YU, 33.0), Vector3(1.5, YU, 87.0)])
	var cr = marker("catwalk_rail", "brouwer_pin", "catwalk", "idle")
	var cr_bar := box(cr, "Lantern", Vector3(0, 0.6, 0), Vector3(0.3, 0.3, 0.3), glow_mat(Color(0.8, 0.6, 0.25), 1.0))
	cr.tint_target = cr.get_path_to(cr_bar)
	cr.tint_colors = {"idle": Color(0.8, 0.6, 0.25), "shift_active": Color(1.0, 0.25, 0.2)}
	label(cr, "HOLD THE RAIL", Vector3(0, 1.2, 0), 0.004, Color(1, 0.8, 0.6))
	for x in [-1.5, 1.5]:
		for z in [45.0, 60.0, 75.0]:
			cyl(group("Props"), "CatwalkPost_%s_%s" % [str(x), str(z)], Vector3(x, YU * 0.5, z), 0.1, YU, m_iron, true)

	# concourse props: hearth, strangers (I-04), west gas lamp (P-04), tally desks
	hearth_plate("hearth_wait_w", "waiting_concourse", 2.7)
	hung_lamp("lamp_wait_w", "gas_lamp", "waiting_concourse", 6.2, "pipe_wait_w", Vector3.ZERO)
	for spec in [["stranger_w1", "quer", PI * 0.5], ["stranger_w2", "lucian", PI * 0.5], ["stranger_e1", "demon", -PI * 0.5], ["stranger_e2", "quer", -PI * 0.5]]:
		var st = marker(spec[0], "i04_stranger", "waiting_concourse", "active")
		figure(st, "Figure", spec[1], Vector3(0, -1.4, 0), spec[2])
	for id in ["tally_station", "tally_upper"]:
		var tm = marker(id, "station_tally", "waiting_concourse" if id == "tally_station" else "clock_mezzanine", "available")
		box(tm, "Spike", Vector3(0, -0.1, 0), Vector3(0.1, 0.5, 0.1), m_iron)
		var ticket := box(tm, "Tickets", Vector3(0, -0.34, 0), Vector3(0.7, 0.06, 0.5), plain_mat(Color(0.9, 0.85, 0.65), 0.9))
		tm.tint_target = tm.get_path_to(ticket)
		tm.tint_colors = {"available": Color(0.9, 0.85, 0.65), "collected": Color(0.3, 0.3, 0.3)}
		label(tm, "TALLY", Vector3(0, 0.6, 0), 0.004)

# ── Clock hall: well stair from the tunnel, mezzanine, desk, scale, candlestick ──

func _clocktower() -> void:
	floor_rect("clk_w", -22, 88, -1.3, 118, 0.0, HT, m_slate)
	floor_rect("clk_e", 1.3, 88, 22, 118, 0.0, HT, m_slate)
	floor_rect("clk_s", -1.3, 102.5, 1.3, 118, 0.0, 0.0, m_slate)
	floor_rect("clk_cap", -1.3, 88, 1.3, 93.5, 0.0, 0.0, m_slate)
	wall("clk_w_wall", Vector2(-22, 88), Vector2(-22, 118), [], 0.0, HT, m_slate)
	wall("clk_e_wall", Vector2(22, 88), Vector2(22, 118), [], 0.0, HT, m_slate)
	wall("clk_s_wall", Vector2(-22, 118), Vector2(22, 118), [0.0], 0.0, HT, m_slate)
	stair("Stair_Tunnel_Exit", Vector3(0, YD, 93.5), Vector3(0, 0, 102.5))
	floor_rect("mezzanine", -22, 88, 22, 96, YU, 0.0, m_walnut, 0.35)
	railing("Rail_Mezz_W", [Vector3(-22.0, YU, 96.0), Vector3(-19.8, YU, 96.0)])
	railing("Rail_Mezz_E", [Vector3(-17.2, YU, 96.0), Vector3(22.0, YU, 96.0)])
	stair("Stair_Mezz", Vector3(-18.5, YU, 96.0), Vector3(-18.5, 0.0, 105.0))
	hearth_plate("hearth_desk", "clocktower_desk", 2.7)
	var bell = marker("checkout_bell", "c01_checkout", "clocktower_desk", "pending")
	var bell_dome := sphere(bell, "Dome", Vector3(0, -0.1, 0), 0.22, m_brass)
	bell.tint_target = bell.get_path_to(bell_dome)
	bell.tint_colors = {"pending": Color(0.85, 0.65, 0.3), "done": Color(0.4, 0.4, 0.4)}
	label(bell, "CHECKOUT BELL", Vector3(0, 0.6, 0), 0.004)
	var cs = marker("east_candlestick", "s06_candlestick", "clocktower_desk", "symmetric")
	var cand := Node3D.new()
	put(cs, cand, "Candelabra", Vector3(0, -0.7, 0))
	cyl(cand, "Base", Vector3(0, 0.05, 0), 0.28, 0.1, m_brass)
	cyl(cand, "Stem", Vector3(0, 0.45, 0), 0.05, 0.8, m_brass)
	for cx in [-0.22, 0.0, 0.22]:
		cyl(cand, "Candle_%s" % str(cx), Vector3(cx, 0.95, 0), 0.04, 0.25, plain_mat(Color(0.95, 0.9, 0.75), 0.8))
		sphere(cand, "Flame_%s" % str(cx), Vector3(cx, 1.12, 0), 0.04, glow_mat(Color(1.0, 0.8, 0.4), 2.0))
	cs.rotation_target = cs.get_path_to(cand)
	cs.state_rotation = {"symmetric": Vector3.ZERO, "broken": Vector3(0, 0, 35.0)}
	label(cs, "CANDLESTICK", Vector3(0, 0.8, 0), 0.004)
	var scale_m = marker("causal_scale", "b01_scale", "clocktower_desk", "balanced")
	var balance := load("res://world/props/meridian/meshes/Balance.glb") as PackedScene
	if balance != null:
		var bi := balance.instantiate() as Node3D
		bi.position = Vector3(0, -0.6, 0)
		bi.scale = Vector3.ONE * 0.5
		scale_m.add_child(bi)
		bi.owner = scene
	label(scale_m, "SCALE", Vector3(0, 0.8, 0), 0.004)
	var led = marker("catalog_ledger", "russell_ledger", "clocktower_desk", "open")
	box(led, "Book", Vector3(0, -0.15, 0), Vector3(0.9, 0.12, 0.65), m_leather)
	label(led, "MASTER CATALOGUE", Vector3(0, 0.6, 0), 0.0036, Color(1, 0.85, 0.7))
	var chime = marker("chime_desk", "t02_chime", "clocktower_desk", "quiet")
	var chime_bar := box(chime, "Plate", Vector3.ZERO, Vector3(3.0, 0.5, 0.15), glow_mat(Color(0.35, 0.4, 0.5), 0.5))
	chime.tint_target = chime.get_path_to(chime_bar)
	chime.tint_colors = {"quiet": Color(0.35, 0.4, 0.5), "imminent": Color(1.0, 0.75, 0.2)}
	label(chime, "CHIME", Vector3(0, 0.55, 0), 0.004)

# ── Platform exit ────────────────────────────────────────────────────────────

func _platform() -> void:
	floor_rect("platform", -16, 118, 16, 154, 0.0, H + 1.0, m_slate)
	wall("plt_w", Vector2(-16, 118), Vector2(-16, 154), [], 0.0, H + 1.0, m_slate)
	wall("plt_e", Vector2(16, 118), Vector2(16, 154), [], 0.0, H + 1.0, m_slate)
	wall("plt_s", Vector2(-16, 154), Vector2(16, 154), [], 0.0, H + 1.0, m_slate)
	var lg = marker("passenger_ledger", "i01_ledger", "platform_exit", "unsigned")
	var lg_book := box(lg, "Book", Vector3(0, -0.2, 0), Vector3(0.9, 0.1, 0.6), m_leather)
	lg.tint_target = lg.get_path_to(lg_book)
	lg.tint_colors = {"unsigned": Color(0.45, 0.15, 0.12), "signed": Color(0.2, 0.35, 0.2)}
	label(lg, "PASSENGER LEDGER", Vector3(0, 0.6, 0), 0.004)
	var gx = marker("gate_exit_sign", "t01_exit_gate", "platform_exit", "locked")
	var gx_panel := box(gx, "Panel", Vector3.ZERO, Vector3(4.2, 0.9, 0.18), glow_mat(Color(0.45, 0.45, 0.5), 1.0))
	gx.tint_target = gx.get_path_to(gx_panel)
	gx.tint_colors = {"open": Color(0.3, 1.0, 0.4), "double_tick": Color(1.0, 0.2, 0.2), "phase_locked": Color(1.0, 0.7, 0.2), "locked": Color(0.45, 0.45, 0.5)}
	label(gx, "PLATFORM GATE", Vector3(0, 0.7, 0), 0.004, Color(1, 1, 1))
	for sx in [-2.4, 2.4]:
		box(group("Props"), "GatePost_%s" % str(sx), Vector3(sx, 1.6, 148.0), Vector3(0.3, 3.2, 0.3), m_iron, 0.0, true)
	box(group("Props"), "GateLintel", Vector3(0, 3.2, 148.0), Vector3(5.1, 0.3, 0.3), m_iron)
	var ex = marker("exit_threshold", "exit_zone", "platform_exit", "ready")
	box(ex, "Strip", Vector3.ZERO, Vector3(4.8, 0.05, 1.2), glow_mat(Color(0.9, 0.8, 0.4), 0.7))

# ── Winding stair in 302 (S-06): 8 flights, 2 turns, +4.8 m ─────────────────

func _spiral() -> void:
	var c := Layout.SPIRAL_CENTER
	var h := Layout.SPIRAL_HALF
	var corners := [Vector2(c.x + h, c.y - h), Vector2(c.x + h, c.y + h), Vector2(c.x - h, c.y + h), Vector2(c.x - h, c.y - h)]
	cyl(group("Props"), "SpiralColumn", Vector3(c.x, HT * 0.5, c.y), 0.5, HT, m_oak, true)
	# flights run landing edge to landing edge (flush at both ends: the player has no step-up)
	for i in Layout.SPIRAL_FLIGHTS:
		var a: Vector2 = corners[i % 4]
		var b: Vector2 = corners[(i + 1) % 4]
		var d := (b - a).normalized()
		var a2 := a + d * 0.9
		var b2 := b - d * 0.9
		var y0 := Layout.SPIRAL_RISE * float(i)
		stair("Stair_Spiral_%d" % i, Vector3(a2.x, y0, a2.y), Vector3(b2.x, y0 + Layout.SPIRAL_RISE, b2.y), 1.7, true)
	for i in range(1, Layout.SPIRAL_FLIGHTS + 1):
		var p: Vector2 = corners[i % 4]
		var y := Layout.SPIRAL_RISE * float(i)
		floor_rect("spiral_land_%d" % i, p.x - 0.9, p.y - 0.9, p.x + 0.9, p.y + 0.9, y, 0.0, m_oak, 0.2)

# ── lights (budget: no shadows except the atrium pair) ───────────────────────

func _lighting() -> void:
	lamp("L302", Vector3(-2.0, 3.4, -165.0), "lamp", 12.0, 1.4)
	lamp("L302_hi", Vector3(5.0, 7.0, -165.0), "fill", 12.0, 0.9)
	lamp("L304", Vector3(0.0, 3.2, -184.0), "lamp", 11.0, 1.2)
	for z in [-140.0, -108.0, -64.0, -20.0]:
		lamp("LNC_%d" % int(z), Vector3(0.0, 3.4, z), "lamp", 9.0, 1.3)
	lamp("LAtrium_N", Vector3(0.0, 8.2, 8.0), "lamp", 20.0, 2.2, Color(1.0, 0.88, 0.7), true)
	lamp("LAtrium_S", Vector3(0.0, 8.2, 24.0), "lamp", 20.0, 2.0, Color(1.0, 0.88, 0.7), true)
	lamp("LGallery_W", Vector3(-18.0, 7.0, 20.0), "lamp", 10.0, 1.2)
	lamp("LGallery_E", Vector3(18.0, 7.0, 20.0), "lamp", 10.0, 1.2)
	for x in [-110.0, -85.0, -60.0, -36.0]:
		lamp("LDin_%d" % int(x), Vector3(x, 3.4, 16.0), "lamp", 14.0, 1.3)
	lamp("LCellar", Vector3(-114.0, YD + 3.2, 16.0), "lamp", 14.0, 1.4)
	for x in [40.0, 62.0, 84.0, 106.0, 122.0]:
		lamp("LArc_%d" % int(x), Vector3(x, 7.4, 16.0), "lamp", 16.0, 1.5)
	lamp("LLoft", Vector3(110.0, YU + 3.4, 16.0), "lamp", 12.0, 1.3)
	for x in [-56.0, -28.0, 28.0, 56.0]:
		for z in [46.0, 74.0]:
			lamp("LConc_%d_%d" % [int(x), int(z)], Vector3(x, 8.0, z), "lamp", 20.0, 1.4)
	lamp("LCatwalk", Vector3(0.0, YU + 2.8, 60.0), "lamp", 14.0, 1.2)
	lamp("LLift", Vector3(0.0, 3.4, 34.5), "lamp", 8.0, 1.0)
	for z in [45.0, 65.0, 85.0]:
		lamp("LTunnel_%d" % int(z), Vector3(0.0, YD + 3.6, z), "lamp", 10.0, 1.2, Color(1.0, 0.75, 0.5))
	lamp("LClock_W", Vector3(-12.0, 8.0, 104.0), "lamp", 18.0, 1.6, Color(1.0, 0.88, 0.7), true)
	lamp("LClock_E", Vector3(12.0, 8.0, 104.0), "lamp", 18.0, 1.6)
	lamp("LMezz", Vector3(0.0, YU + 3.0, 92.0), "lamp", 14.0, 1.2)
	lamp("LPlatform", Vector3(0.0, 4.6, 136.0), "lamp", 18.0, 1.8)

# ── dressing: carpets, wainscot, columns, chandeliers, windows, clock, pipes ─────
# Purely visual: nothing under "Dressing" collides except the few `solid` columns placed clear
# of every pilot route (concourse x = +-40, clock hall x = +-16). Shared materials keep the
# sub-resource count down and give Opening15mAmbience one emission to breathe per family.

var _n := 0
var _mats := {}
var m_globe: Material
var m_tunnel_glow: Material

func uid(prefix: String) -> String:
	_n += 1
	return "%s_%03d" % [prefix, _n]

func shared_mat(key: String, col: Color, rough := 0.9, metal := 0.0) -> Material:
	if not _mats.has(key):
		_mats[key] = plain_mat(col, rough, metal)
	return _mats[key]

func shared_glow(key: String, col: Color, energy := 1.3) -> Material:
	if not _mats.has(key):
		_mats[key] = glow_mat(col, energy)
	return _mats[key]

## Horizontal torus in the xz plane (the hole runs along y).
func ring(parent: Node, node_name: String, pos: Vector3, inner: float, outer: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 32
	tm.ring_segments = 8
	mi.mesh = tm
	mi.material_override = mat
	put(parent, mi, node_name, pos)
	return mi

## Horizontal cylinder along +z (pipe, rail).
func pipe_z(parent: Node, node_name: String, pos: Vector3, radius: float, length: float, mat: Material) -> MeshInstance3D:
	var mi := cyl(parent, node_name, pos, radius, length, mat)
	mi.rotation = Vector3(PI / 2.0, 0.0, 0.0)
	return mi

func no_shadow(root: Node) -> void:
	for gi in root.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Rug / runner. Top face at y + 0.032 (trim to +0.036): under the hearth plates' brass ring
## (bottom +0.035) and never sharing a plane with it; the rugs are laid clear of the plates anyway.
func carpet(node_name: String, cx: float, cz: float, w: float, d: float, col_key: String, col: Color, y := 0.0) -> void:
	var cp := group("Carpets", group("Dressing"))
	box(cp, node_name, Vector3(cx, y + 0.016, cz), Vector3(w, 0.032, d), shared_mat("rug_" + col_key, col, 0.95))
	var t := shared_mat("rug_trim", Color(0.78, 0.6, 0.28), 0.45, 0.6)
	if d >= w:
		for sx in [-1.0, 1.0]:
			box(cp, "%s_Trim%d" % [node_name, int(sx)], Vector3(cx + sx * (w * 0.5 - 0.18), y + 0.034, cz), Vector3(0.06, 0.004, d - 0.1), t)
	else:
		for sz in [-1.0, 1.0]:
			box(cp, "%s_Trim%d" % [node_name, int(sz)], Vector3(cx, y + 0.034, cz + sz * (d * 0.5 - 0.18)), Vector3(w - 0.1, 0.004, 0.06), t)

## Wainscot run along a wall. axis "x": the wall runs along x at z = fixed; "z": along z at
## x = fixed. `side` points from the wall into the room. `gaps`: a door coordinate (1.8 m half
## gap) or [coord, half_width].
func wainscot(prefix: String, axis: String, fixed: float, from: float, to: float, side: float, gaps := [], h := 1.15, mat: Material = null) -> void:
	var host := group("Wainscot", group("Dressing"))
	var m := mat if mat != null else m_walnut
	var cuts := [from]
	for g in gaps:
		var c := float(g[0]) if g is Array else float(g)
		var half := float(g[1]) if g is Array else 1.8
		cuts.append(c - half)
		cuts.append(c + half)
	cuts.append(to)
	var off := fixed + side * 0.14
	var i := 0
	while i + 1 < cuts.size():
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		if b - a > 0.2:
			var mid := (a + b) * 0.5
			var seg_len := b - a
			if axis == "x":
				box(host, uid(prefix), Vector3(mid, h * 0.5, off), Vector3(seg_len, h, 0.06), m)
				box(host, uid(prefix + "_Rail"), Vector3(mid, h + 0.03, off), Vector3(seg_len, 0.06, 0.1), m_brass)
			else:
				box(host, uid(prefix), Vector3(off, h * 0.5, mid), Vector3(0.06, h, seg_len), m)
				box(host, uid(prefix + "_Rail"), Vector3(off, h + 0.03, mid), Vector3(0.1, 0.06, seg_len), m_brass)
		i += 2

## Free-standing column. `solid` adds one cylinder collider covering the plinth.
func column(parent: Node, node_name: String, x: float, z: float, height: float, radius := 0.5, solid := true) -> void:
	var c := Node3D.new()
	put(parent, c, node_name, Vector3(x, 0.0, z))
	box(c, "Plinth", Vector3(0, 0.25, 0), Vector3(radius * 2.7, 0.5, radius * 2.7), m_slate)
	cyl(c, "Shaft", Vector3(0, height * 0.5, 0), radius, height - 1.0, m_plaster)
	box(c, "Capital", Vector3(0, height - 0.3, 0), Vector3(radius * 2.5, 0.6, radius * 2.5), m_brass)
	ring(c, "Collar", Vector3(0, 0.62, 0), radius * 0.96, radius * 1.06, m_brass)
	if solid:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		put(c, sb, "Body", Vector3(0, height * 0.5, 0))
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius * 1.35
		shape.height = height
		cs.shape = shape
		put(sb, cs, "Shape")

## Wall pilaster on a wall that runs along x (box depth along z).
func pilaster(parent: Node, node_name: String, x: float, z: float, height: float) -> void:
	var c := Node3D.new()
	put(parent, c, node_name, Vector3(x, 0.0, z))
	box(c, "Base", Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.34), m_slate)
	box(c, "Shaft", Vector3(0, height * 0.5, 0), Vector3(0.5, height - 0.9, 0.22), m_plaster)
	box(c, "Cap", Vector3(0, height - 0.3, 0), Vector3(0.7, 0.4, 0.34), m_brass)

## Ring chandelier hung from the ceiling at `ceil_y` (the chain always reaches it). No shadow
## casting: several of them hang around the shadowed atrium / clock-hall lamps.
func chandelier(node_name: String, pos: Vector3, radius: float, globes: int, ceil_y: float) -> void:
	var ch := Node3D.new()
	put(group("Chandeliers", group("Dressing")), ch, node_name, pos)
	var drop := maxf(0.2, ceil_y - pos.y - 0.1)
	ring(ch, "Ring", Vector3.ZERO, radius * 0.94, radius, m_brass)
	cyl(ch, "Chain", Vector3(0, drop * 0.5 + 0.1, 0), 0.025, drop, m_iron)
	cyl(ch, "Hub", Vector3.ZERO, 0.12, 0.3, m_brass)
	for k in globes:
		var a := TAU * float(k) / float(globes)
		sphere(ch, "Globe_%d" % k, Vector3(cos(a) * radius, -0.05, sin(a) * radius), 0.13, m_globe)
	no_shadow(ch)

## Wall sconce on a wall that runs along z; facing_x points into the room.
func sconce(node_name: String, pos: Vector3, facing_x: float) -> void:
	var s := Node3D.new()
	put(group("Sconces", group("Dressing")), s, node_name, pos)
	box(s, "Plate", Vector3(-facing_x * 0.03, 0, 0), Vector3(0.06, 0.34, 0.16), m_brass)
	box(s, "Arm", Vector3(facing_x * 0.12, 0.1, 0), Vector3(0.24, 0.04, 0.04), m_brass)
	sphere(s, "Globe", Vector3(facing_x * 0.26, 0.18, 0), 0.12, m_globe)
	no_shadow(s)

## Pane + frame set into an exterior wall; its light is a window-kind RoomLight3D (the only
## time-of-day light) authored under the window, 1.2 m inside the room (+facing).
func window(node_name: String, pos: Vector3, along_x: bool, facing: float, w := 3.0, h := 5.0, warm := false) -> void:
	var win := Node3D.new()
	put(group("Windows", group("Dressing")), win, node_name, pos)
	var n := Vector3(0, 0, facing) if along_x else Vector3(facing, 0, 0)
	var pane := shared_glow("pane_warm", Color(0.95, 0.82, 0.55), 0.9) if warm else shared_glow("pane_moon", Color(0.42, 0.58, 0.9), 0.9)
	box(win, "Frame", Vector3.ZERO, Vector3(w + 0.3, h + 0.3, 0.1) if along_x else Vector3(0.1, h + 0.3, w + 0.3), m_iron)
	box(win, "Pane", n * 0.04, Vector3(w, h, 0.05) if along_x else Vector3(0.05, h, w), pane)
	box(win, "MullionV", n * 0.07, Vector3(0.07, h, 0.04) if along_x else Vector3(0.04, h, 0.07), m_iron)
	box(win, "MullionH", n * 0.07 + Vector3(0, h * 0.18, 0), Vector3(w, 0.07, 0.04) if along_x else Vector3(0.04, 0.07, w), m_iron)
	var col := Color(1.0, 0.8, 0.55) if warm else Color(0.62, 0.74, 1.0)
	lamp("Light", n * 1.2, "window", 10.0, 1.1, col, false, win)

func _dressing() -> void:
	var dr := group("Dressing")
	m_globe = glow_mat(Color(1.0, 0.85, 0.58), 2.1)
	m_tunnel_glow = glow_mat(Color(1.0, 0.7, 0.4), 1.8)
	var green := Color(0.1, 0.3, 0.2)
	var wine := Color(0.42, 0.1, 0.16)
	var navy := Color(0.12, 0.17, 0.32)

	# carpets (all clear of the hearth plates, stair feet and catwalk posts) -------------
	carpet("Rug_302", -6.5, -168.5, 4.0, 3.0, "wine", wine)
	carpet("Rug_304", -2.5, -181.5, 3.8, 2.4, "green", green)
	carpet("Runner_NC", 0.0, -78.0, 2.2, 152.0, "wine", wine)
	carpet("Runner_Dining", -75.0, 16.0, 98.0, 2.2, "green", green)
	carpet("Runner_Archive", 53.75, 16.0, 59.5, 2.2, "wine", wine)
	carpet("Runner_Concourse", 0.0, 62.0, 2.4, 50.0, "navy", navy)
	carpet("Runner_Clock", 0.0, 110.25, 3.0, 13.5, "wine", wine)
	carpet("Runner_Platform", 0.0, 136.0, 3.0, 30.0, "navy", navy)
	carpet("Rug_Loft", 110.0, 16.0, 16.0, 7.0, "green", green, YU)
	carpet("Rug_Mezz", 0.0, 92.0, 28.0, 3.0, "wine", wine, YU)

	# atrium floor inlay: flat brass ring + 16 rays round the pendulum (inside the
	# Brouwer disc at the centre, clear of the atrium hearth at z 5.3..10.7) ------------------
	var inlay := group("Inlay", dr)
	var ring_outer := ring(inlay, "Ring_Outer", Vector3(0, 0.014, 16.0), 4.6, 4.8, m_brass)
	ring_outer.scale = Vector3(1.0, 0.12, 1.0)
	for k in 8:
		box(inlay, "Spoke_%d" % k, Vector3(0, 0.02, 16.0), Vector3(9.0, 0.012, 0.09), m_brass, TAU * float(k) / 16.0)

	# wainscot ---------------------------------------------------------------------------
	wainscot("Wn_NC_W", "z", -4.5, -155.6, -0.4, 1.0, [-119.0, -31.0])
	wainscot("Wn_NC_E", "z", 4.5, -155.6, -0.4, -1.0, [-75.0])
	wainscot("Wn_302_W", "z", -10.0, -173.6, -156.4, 1.0)
	wainscot("Wn_302_E", "z", 10.0, -173.6, -156.4, -1.0, [[-164.0, 3.4]])  # the winding stair hugs this wall
	wainscot("Wn_304_W", "z", -10.0, -191.6, -174.4, 1.0)
	wainscot("Wn_304_E", "z", 10.0, -191.6, -174.4, -1.0)
	wainscot("Wn_304_N", "x", -192.0, -9.6, 9.6, 1.0)
	wainscot("Wn_Din_N", "x", 4.0, -129.6, -22.4, 1.0)
	wainscot("Wn_Din_S", "x", 28.0, -129.6, -22.4, -1.0)
	wainscot("Wn_Arc_N", "x", 4.0, 22.4, 129.6, 1.0, [[76.0, 1.0]])  # "NO DOOR HERE" slab
	wainscot("Wn_Arc_S", "x", 28.0, 22.4, 129.6, -1.0)
	wainscot("Wn_Clk_W", "z", -22.0, 88.4, 117.6, 1.0, [], 1.4, m_oak)
	wainscot("Wn_Clk_E", "z", 22.0, 88.4, 117.6, -1.0, [], 1.4, m_oak)
	wainscot("Wn_Plt_W", "z", -16.0, 118.4, 153.6, 1.0, [], 1.0, m_slate)
	wainscot("Wn_Plt_E", "z", 16.0, 118.4, 153.6, -1.0, [], 1.0, m_slate)

	# columns and pilasters -----------------------------------------------------------------
	# atrium: decorative only (z 24.6 keeps the gallery_s walkway at z 26..30 clear)
	var cols := group("Columns", dr)
	for x in [-12.0, 12.0]:
		for z in [4.0, 24.6]:
			column(cols, uid("Col_Atrium"), x, z, HT - 0.2, 0.5, false)
	for x in [-40.0, 40.0]:
		for z in [46.0, 66.0, 84.0]:
			column(cols, uid("Col_Conc"), x, z, HT - 0.2, 0.45, true)
	for x in [-16.0, 16.0]:
		column(cols, uid("Col_Clock"), x, 112.0, HT - 0.2, 0.45, true)
	for x in range(-120, -26, 12):
		pilaster(cols, uid("Pil_Din_N"), float(x), 4.25, H)
		pilaster(cols, uid("Pil_Din_S"), float(x), 27.75, H)
	for x in range(34, 128, 12):
		pilaster(cols, uid("Pil_Arc_N"), float(x), 4.25, HT - 0.2)
		pilaster(cols, uid("Pil_Arc_S"), float(x), 27.75, HT - 0.2)

	# overhead iron trusses (concourse, atrium, clock hall) ---------------------------------
	var truss := group("Trusses", dr)
	for z in [40.0, 54.0, 68.0, 82.0]:
		box(truss, uid("Truss"), Vector3(0, HT - 0.55, z), Vector3(143.0, 0.3, 0.36), m_iron)
		for x in range(-60, 61, 20):
			box(truss, uid("Hanger"), Vector3(float(x), HT - 0.2, z), Vector3(0.08, 0.4, 0.08), m_iron)
	for z in [8.0, 24.0]:
		box(truss, uid("TrussAtr"), Vector3(0, HT - 0.4, z), Vector3(43.5, 0.3, 0.34), m_iron)
	box(truss, "Beam_Clock", Vector3(0, HT - 0.4, 104.0), Vector3(43.5, 0.3, 0.34), m_iron)

	# chandeliers + sconces -------------------------------------------------------------------
	chandelier("Chand_Atrium_N", Vector3(0, 7.6, 8.0), 1.5, 8, HT)
	chandelier("Chand_Atrium_S", Vector3(0, 7.6, 24.0), 1.5, 8, HT)
	chandelier("Chand_Clock_W", Vector3(-12.0, 7.4, 104.0), 1.1, 6, HT)
	chandelier("Chand_Clock_E", Vector3(12.0, 7.4, 104.0), 1.1, 6, HT)
	for x in [-56.0, -28.0, 28.0, 56.0]:
		for z in [46.0, 74.0]:
			chandelier(uid("Chand_Conc"), Vector3(x, 7.2, z), 0.8, 5, HT)
	for x in [-110.0, -85.0, -60.0, -36.0]:
		chandelier(uid("Chand_Din"), Vector3(x, 3.5, 16.0), 0.7, 5, H)
	# archive: high enough for the loft (+4.8, heads ~6.5)
	for x in [40.0, 62.0, 84.0, 106.0, 122.0]:
		chandelier(uid("Chand_Arc"), Vector3(x, 7.7, 16.0), 0.8, 5, HT)
	# corridor: the west wall carries the wallpaper strips (y 0.35..2.75), so its sconces sit above
	for z in range(-148, -8, 24):
		sconce(uid("Sc_NC_W"), Vector3(-4.3, 2.9, float(z)), 1.0)
		sconce(uid("Sc_NC_E"), Vector3(4.3, 2.3, float(z) + 12.0), -1.0)
	for z in [-170.0, -160.0]:
		sconce(uid("Sc_302"), Vector3(-9.8, 2.3, z), 1.0)
	sconce(uid("Sc_304"), Vector3(-9.8, 2.3, -184.0), 1.0)
	sconce(uid("Sc_Plat_W"), Vector3(-15.8, 2.6, 130.0), 1.0)
	sconce(uid("Sc_Plat_E"), Vector3(15.8, 2.6, 130.0), -1.0)

	# windows: exterior walls only (cool moonlight; warm station lamps behind the platform) ---
	for z in [40.0, 54.0, 68.0, 82.0]:
		window(uid("Win_ConcW"), Vector3(-71.85, 4.6, z), false, 1.0)
		window(uid("Win_ConcE"), Vector3(71.85, 4.6, z), false, -1.0)
	for z in [100.0, 112.0]:
		window(uid("Win_ClockW"), Vector3(-21.85, 4.6, z), false, 1.0, 3.0, 4.6)
		window(uid("Win_ClockE"), Vector3(21.85, 4.6, z), false, -1.0, 3.0, 4.6)
	for x in [-9.0, 9.0]:
		window(uid("Win_AtrN"), Vector3(x, 5.2, 0.15), true, 1.0, 2.6, 5.6)
	for x in [-8.0, 8.0]:
		window(uid("Win_Plat"), Vector3(x, 3.2, 153.85), true, -1.0, 3.0, 3.4, true)

	# clock face on the clock hall's south wall (faces -z; Opening15mAmbience turns the hands) --
	var clk := Node3D.new()
	put(group("Clock", dr), clk, "ClockFace", Vector3(-9.0, 6.6, 117.84))
	var face := cyl(clk, "Dial", Vector3.ZERO, 1.5, 0.08, plain_mat(Color(0.94, 0.92, 0.82), 0.6))
	face.rotation = Vector3(PI / 2.0, 0.0, 0.0)
	var rim := ring(clk, "Rim", Vector3.ZERO, 1.46, 1.58, m_brass)
	rim.rotation = Vector3(PI / 2.0, 0.0, 0.0)
	for k in 12:
		var a := TAU * float(k) / 12.0
		var tick := box(clk, "Tick_%d" % k, Vector3(sin(a) * 1.28, cos(a) * 1.28, -0.06), Vector3(0.07, 0.22 if k % 3 == 0 else 0.12, 0.03), m_iron)
		tick.rotation.z = -a
	var hm := Node3D.new()
	put(clk, hm, "HandMin", Vector3(0, 0, -0.08))
	box(hm, "Blade", Vector3(0, 0.55, 0), Vector3(0.06, 1.1, 0.03), m_iron)
	var hh := Node3D.new()
	put(clk, hh, "HandHour", Vector3(0, 0, -0.1))
	box(hh, "Blade", Vector3(0, 0.38, 0), Vector3(0.09, 0.76, 0.03), m_iron)
	sphere(clk, "Boss", Vector3(0, 0, -0.12), 0.08, m_brass)
	box(clk, "Plaque", Vector3(0, -1.9, -0.02), Vector3(2.4, 0.4, 0.04), m_brass)
	var plaque := label(clk, "GRAND CLOCK HALL", Vector3(0, -1.9, -0.06), 0.0035, Color(0.2, 0.12, 0.05), PI)
	plaque.billboard = BaseMaterial3D.BILLBOARD_DISABLED

	# departures board over the platform gate -----------------------------------------------
	var board := Node3D.new()
	put(group("Board", dr), board, "Departures", Vector3(0, 4.3, 153.7))
	box(board, "Panel", Vector3.ZERO, Vector3(7.0, 1.6, 0.12), plain_mat(Color(0.04, 0.05, 0.06), 0.4))
	box(board, "Trim", Vector3(0, 0.0, 0.02), Vector3(7.2, 1.76, 0.05), m_brass)
	for spec in [["DEPARTURES   00:00  NIGHT EXPRESS   GATE 1", 0.35, 0.0042, Color(1.0, 0.78, 0.3)], ["ON TIME   -   ONE TICK ONLY", -0.25, 0.0036, Color(0.5, 1.0, 0.6)]]:
		var bl := label(board, spec[0], Vector3(0, spec[1], -0.08), spec[2], spec[3], PI)
		bl.billboard = BaseMaterial3D.BILLBOARD_DISABLED

	# service tunnel: pipes, brackets, cage lamps, cable rails (all above head height) ---------
	var tun := group("Tunnel", dr)
	var copper := shared_mat("copper", Color(0.72, 0.4, 0.2), 0.35, 0.85)
	for sx in [-1.25, 1.25]:
		pipe_z(tun, uid("TunPipe"), Vector3(sx, YD + 3.9, 65.25), 0.09, 55.9, copper)
		pipe_z(tun, uid("TunPipeB"), Vector3(sx * 0.78, YD + 3.62, 65.25), 0.05, 55.9, m_iron)
		box(tun, uid("TunRail"), Vector3(sx * 1.32, YD + 0.6, 65.25), Vector3(0.08, 0.1, 55.9), m_iron)
	for z in range(42, 88, 8):
		box(tun, uid("TunBracket"), Vector3(0, YD + 3.95, float(z)), Vector3(2.9, 0.06, 0.08), m_iron)
		sphere(tun, uid("TunLamp"), Vector3(0.0, YD + 3.45, float(z) + 4.0), 0.1, m_tunnel_glow)

	# freight-lift closet: header over the atrium opening + stencil ---------------------------
	var lg := group("LiftShaft", dr)
	box(lg, "Header", Vector3(0, 3.05, 32.3), Vector3(5.9, 0.16, 0.2), m_brass)
	label(lg, "FREIGHT ONLY", Vector3(0, 3.5, 32.45), 0.005, Color(1.0, 0.85, 0.4))

	# exit arch trim round the platform gate posts --------------------------------------------
	var arch := group("ExitArch", dr)
	for sx in [-2.4, 2.4]:
		box(arch, uid("ArchFoot"), Vector3(sx, 0.3, 148.0), Vector3(0.7, 0.6, 0.7), m_slate)
	box(arch, "Keystone", Vector3(0, 3.55, 148.0), Vector3(0.7, 0.5, 0.45), m_brass)

## The ambience driver: authored as a scene node, paths filled from the nodes built above.
func _ambience() -> void:
	var amb = Ambience.new()
	put(scene, amb, "Ambience")
	var bob := scene.get_node("Markers/VM_pendulum_bob")
	amb.pendulum_precession = amb.get_path_to(bob.get_node("Precession"))
	amb.pendulum_pivot = amb.get_path_to(bob.get_node("Precession/Pivot"))
	var clk := scene.get_node("Dressing/Clock/ClockFace")
	amb.clock_minute_hand = amb.get_path_to(clk.get_node("HandMin"))
	amb.clock_hour_hand = amb.get_path_to(clk.get_node("HandHour"))
	amb.lamps_root = amb.get_path_to(group("Lamps"))
	var glows: Array[Material] = [m_globe, m_tunnel_glow]
	amb.glow_materials = glows
