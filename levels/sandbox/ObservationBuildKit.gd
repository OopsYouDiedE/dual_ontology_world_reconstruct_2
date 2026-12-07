extends RefCounted
## Shared hands of the observation-hold scene generators (build_observation_testbed.gd,
## build_room302_opening.gd): shell pieces, and the four holders authored as scene nodes —
## switchable lamps, pin sockets, relay mirrors and door/wall sectors. Generator-only: nothing
## here runs in the game.

const Wall := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const FloorZone := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const Furniture := preload("res://world/hall/props/HallFurniture3D.gd")
const RenderProfile := preload("res://framework/rendering/AcademyRenderProfile.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const Lamp := preload("res://world/observation/SwitchLamp3D.gd")
const Socket := preload("res://world/observation/PinSocket3D.gd")
const Mirror := preload("res://world/observation/RelayMirror3D.gd")
const Sector := preload("res://world/observation/ObservedSector3D.gd")

var scene: Node3D
var height := 3.0

func _init(root: Node3D, wall_height := 3.0) -> void:
	scene = root
	height = wall_height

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

static func finish(color: String, roughness := 0.85, wood := false) -> Material:
	return RenderProfile.make_hall_finish(Color(color), roughness, 0.06, wood)

static func flat(color: String, emission := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = 0.8
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color)
		m.emission_energy_multiplier = emission
	return m

static func rect(w: float, d: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-w / 2, -d / 2), Vector2(w / 2, -d / 2), Vector2(w / 2, d / 2), Vector2(-w / 2, d / 2)])

## openings: [[centre along the wall, width, bottom, top], ...]; `parent`: under its `Walls` group
## (default: the scene's).
func wall(node_name: String, a: Vector2, b: Vector2, mat: Material, openings := [], h := -1.0, parent: Node = null) -> Node3D:
	var w = Wall.new()
	w.start_point = Vector3.ZERO
	w.end_point = Vector3(b.x - a.x, 0, b.y - a.y)
	w.wall_height = height if h < 0.0 else h
	w.wall_thickness = 0.2
	w.grid_snap = 0.0
	w.skirting_enabled = true
	w.wall_material = mat
	var ops: Array[Dictionary] = []
	for o in openings:
		ops.append({"from": o[0] - o[1] / 2.0, "to": o[0] + o[1] / 2.0, "bottom": o[2], "top": o[3]})
	w.openings = ops
	return put(group("Walls", parent), w, node_name, Vector3(a.x, 0, a.y))

func floor_room(room_id: String, x0: float, z0: float, x1: float, z1: float, mat: Material, ceil_mat: Material, parent: Node = null) -> void:
	var f = FloorZone.new()
	f.room_id = room_id
	f.polygon = rect(x1 - x0, z1 - z0)
	f.floor_thickness = 0.15
	f.show_grid = false
	f.floor_material = mat
	put(group("Floors", parent), f, "Floor_" + room_id, Vector3((x0 + x1) / 2, 0, (z0 + z1) / 2))
	var c := CSGBox3D.new()
	c.size = Vector3(x1 - x0, 0.16, z1 - z0)
	c.material = ceil_mat
	c.use_collision = true
	put(group("Ceilings", parent), c, "Ceiling_" + room_id, Vector3((x0 + x1) / 2, height + 0.08, (z0 + z1) / 2))

## A floor and a flat ceiling over any plan polygon (world x, z; concave is fine).
func floor_poly(room_id: String, plan: PackedVector2Array, mat: Material, ceil_mat: Material, parent: Node = null) -> void:
	var f = FloorZone.new()
	f.room_id = room_id
	f.polygon = plan
	f.floor_thickness = 0.15
	f.show_grid = false
	f.floor_material = mat
	put(group("Floors", parent), f, "Floor_" + room_id)
	var c := CSGPolygon3D.new()
	c.polygon = plan
	c.mode = CSGPolygon3D.MODE_DEPTH
	c.depth = 0.16
	c.material = ceil_mat
	c.use_collision = true
	# The plan's y is world z: lie the polygon down; the depth then runs up from the ceiling line.
	put(group("Ceilings", parent), c, "Ceiling_" + room_id, Vector3(0, height, 0))
	c.rotation.x = PI * 0.5

func mesh_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return put(parent, mi, node_name, pos)

## A box that blocks walking and sight (layer 1).
func solid_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	put(parent, body, node_name, pos)
	mesh_box(body, "Mesh", size, Vector3.ZERO, mat)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	put(body, shape, "Shape")
	return body

func furniture(parent: Node, node_name: String, recipe: String, pos: Vector3, yaw := 0.0, params := {}, preset := "", station := Vector2.ZERO) -> Node3D:
	var f = Furniture.new()
	f.recipe = recipe
	if preset != "":
		f.preset = preset
	f.params = params
	if station != Vector2.ZERO:
		f.station_size = station
	return put(parent, f, node_name, pos, yaw)

func interactable(host: Node3D, id: String, title_zh: String, title_en: String, verb_zh: String, verb_en: String,
		action: String, anchor := Vector3(0, 0.1, 0), node_name := "Interactable", dists := Vector3(1.4, 2.0, 3.2), unlock := "") -> Node:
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
	return put(host, it, node_name)

# ── the four holders as scene nodes ──────────────────────────────────────────

## A switchable lamp: `Light` (the rendered light), `Glow` (bulb, only while lit), a body, and
## the `Switch` interactable (obs_lamp:<id>). `spot_deg` > 0 makes it a beam along its -Z.
func switch_lamp(parent: Node, id: String, pos: Vector3, title: Array, opts := {}) -> Node3D:
	var l = Lamp.new()
	l.lamp_id = id
	l.lit = bool(opts.get("lit", true))
	l.switchable = bool(opts.get("switchable", true))
	l.hold_range = float(opts.get("hold", 3.5))
	l.glow_range = float(opts.get("glow", 7.0))
	var spot_deg := float(opts.get("spot_deg", 0.0))
	l.beam_half_angle = spot_deg if spot_deg > 0.0 else 180.0
	put(parent, l, id.to_pascal_case(), pos)
	if opts.has("aim"):
		l.basis = Basis.looking_at((opts.aim as Vector3) - pos, Vector3.UP)
	var color := Color(str(opts.get("color", "ffcf8a")))
	var light: Light3D
	if spot_deg > 0.0:
		var s := SpotLight3D.new()
		s.spot_angle = spot_deg
		s.spot_range = float(opts.get("range", l.glow_range + 1.0))
		s.spot_angle_attenuation = 0.6
		light = s
	else:
		var o := OmniLight3D.new()
		o.omni_range = float(opts.get("range", l.glow_range))
		o.omni_attenuation = float(opts.get("attenuation", 1.4))
		light = o
	light.light_color = color
	light.light_energy = float(opts.get("energy", 1.6))
	light.shadow_enabled = bool(opts.get("shadow", true))
	light.shadow_bias = 0.04
	put(l, light, "Light", Vector3(0, float(opts.get("bulb_y", 0.0)), 0))
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = float(opts.get("bulb", 0.05))
	sm.height = sm.radius * 2.0
	sm.material = flat(color.to_html(false), 3.0)
	bulb.mesh = sm
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(l, bulb, "Glow", Vector3(0, float(opts.get("bulb_y", 0.0)), 0))
	if opts.has("shade"):
		var shade_size: Vector3 = opts.shade
		var shade_at := Vector3(0, float(opts.get("shade_y", 0.04)), 0)
		mesh_box(l, "Shade", shade_size, shade_at, flat(str(opts.get("shade_color", "8a7d66"))), false)
		# The lit shade sits a hair outside the cloth and goes out with the bulb.
		mesh_box(bulb, "ShadeLit", shade_size * 1.01, shade_at - bulb.position, flat(str(opts.get("shade_lit", "e8d3a6")), 0.6), false)
	if l.switchable:
		interactable(l, "lamp_" + id, title[0], title[1], "关灯" if l.lit else "开灯", "Turn it off" if l.lit else "Turn it on",
			"obs_lamp:" + id, Vector3(0, 0.05, 0), "Switch", Vector3(1.3, 1.9, 3.5))
	return l

## A socket a coin or a wedge can sit in (obs_socket:<id>); `Coin` and `Wedge` show what sits.
func pin_socket(parent: Node, id: String, pos: Vector3, pin := "", storage := false, yaw := 0.0, title := ["铜元与木楔的位置", "A place for a pin"]) -> Node3D:
	var k = Socket.new()
	k.socket_id = id
	k.storage_only = storage
	put(parent, k, id.to_pascal_case(), pos, yaw)
	var coin := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.016
	cm.bottom_radius = 0.016
	cm.height = 0.003
	cm.material = flat("b87333")
	coin.mesh = cm
	put(k, coin, "Coin", Vector3(0, 0.0015, 0))
	var wedge := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.05, 0.035, 0.12)
	pm.left_to_right = 0.0
	pm.material = finish("7a5434", 0.7, true)
	wedge.mesh = pm
	put(k, wedge, "Wedge", Vector3(0, 0.0175, 0))
	coin.visible = pin == "coin"
	wedge.visible = pin == "wedge"
	k.pin_kind = pin
	interactable(k, "socket_" + id, title[0], title[1], "看看", "Look", "obs_socket:" + id,
		Vector3(0, 0.03, 0), "Interactable", Vector3(1.1, 1.6, 2.6))
	return k

## A relay mirror standing at `pos`, glass facing local +Z turned by `yaw`; centre of the pane at `glass_y`.
func relay_mirror(parent: Node, id: String, pos: Vector3, yaw: float, glass_y: float, pane := Vector2(0.6, 1.5), behind: Array = [], turnable := true) -> Node3D:
	var m = Mirror.new()
	m.mirror_id = id
	m.size = pane
	put(parent, m, id.to_pascal_case(), pos, yaw)
	var swivel := put(m, Node3D.new(), "Swivel", Vector3(0, glass_y, 0)) as Node3D
	var glass := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = pane
	q.material = flat("9fb0bd")
	glass.mesh = q
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	put(swivel, glass, "Glass", Vector3(0, 0, 0.012))
	var frame := finish("3b2a1e", 0.6, true)
	mesh_box(swivel, "FrameBack", Vector3(pane.x + 0.08, pane.y + 0.08, 0.02), Vector3.ZERO, frame)
	mesh_box(swivel, "FrameTop", Vector3(pane.x + 0.1, 0.05, 0.04), Vector3(0, pane.y / 2 + 0.03, 0.01), frame)
	mesh_box(swivel, "FrameBottom", Vector3(pane.x + 0.1, 0.05, 0.04), Vector3(0, -pane.y / 2 - 0.03, 0.01), frame)
	var paths: Array[NodePath] = []
	for n in behind:
		paths.append(m.get_path_to(n))
	m.behind_paths = paths
	if not turnable:
		m.turn_limit_deg = 0.0
		return m
	interactable(m, "mirror_" + id + "_left", "镜子", "Mirror", "往左转一点", "Turn it left", "obs_mirror:%s:left" % id,
		Vector3(-pane.x * 0.4, glass_y, 0.1), "TurnLeft", Vector3(1.2, 1.8, 3.0))
	interactable(m, "mirror_" + id + "_right", "镜子", "Mirror", "往右转一点", "Turn it right", "obs_mirror:%s:right" % id,
		Vector3(pane.x * 0.4, glass_y, 0.1), "TurnRight", Vector3(1.2, 1.8, 3.0))
	return m

## A sector whose shapes are `variants` (names), each an empty Node3D to fill; returns
## {sector, <variant name>: Node3D}.
func sector(parent: Node, id: String, pos: Vector3, variants: PackedStringArray, opts := {}) -> Dictionary:
	var s = Sector.new()
	s.sector_id = id
	s.variant_names = variants
	s.drift_seconds = float(opts.get("drift", 24.0))
	s.closed_eyes_seconds = float(opts.get("closed", 3.0))
	s.sample_size = opts.get("sample_size", Vector3(1.0, 2.0, 0.2))
	s.sample_offset = opts.get("sample_offset", Vector3(0, 1.0, 0))
	s.clearance_size = opts.get("clearance_size", Vector3.ZERO)
	s.clearance_offset = opts.get("clearance_offset", Vector3.ZERO)
	s.nudge = opts.get("nudge", Vector3(0.05, 0, 0.03))
	s.twist_deg = float(opts.get("twist", 3.0))
	put(parent, s, id.to_pascal_case(), pos, float(opts.get("yaw", 0.0)))
	var out := {"sector": s}
	for v in variants:
		out[v] = put(s, Node3D.new(), v)
	return out

## The door that can be a wall, in a wall's opening (`width` × `door_h`); the room is on the
## sector's +Z side. Variant `Door`: frame, leaf ajar, a sill socket; variant `Wall`: plaster
## where the door was, with what the door left behind (coat hook, doormat, fallen chain).
func door_sector(parent: Node, id: String, pos: Vector3, yaw: float, width: float, door_h: float, wall_mat: Material, opts := {}) -> Dictionary:
	var s_opts := {
		"yaw": yaw, "drift": opts.get("drift", 24.0), "closed": opts.get("closed", 3.0),
		"sample_size": Vector3(width, door_h, 0.2), "sample_offset": Vector3(0, door_h * 0.5, 0.11),
		"clearance_size": Vector3(width + 0.1, door_h, 0.5), "clearance_offset": Vector3(0, door_h * 0.5, 0.0),
		"nudge": Vector3(0.0, 0.0, 0.025), "twist": 1.5,
	}
	var d := sector(parent, id, pos, PackedStringArray(["Door", "Wall"]), s_opts)
	var door: Node3D = d.Door
	var wood := finish("5a3b26", 0.6, true)
	var jamb := finish("6b4a31", 0.6, true)
	mesh_box(door, "JambL", Vector3(0.08, door_h, 0.26), Vector3(-width / 2 - 0.02, door_h / 2, 0), jamb)
	mesh_box(door, "JambR", Vector3(0.08, door_h, 0.26), Vector3(width / 2 + 0.02, door_h / 2, 0), jamb)
	mesh_box(door, "Lintel", Vector3(width + 0.12, 0.1, 0.26), Vector3(0, door_h + 0.03, 0), jamb)
	var hinge := put(door, Node3D.new(), "Hinge", Vector3(-width / 2 + 0.03, 0, 0.1)) as Node3D
	hinge.rotation.y = deg_to_rad(float(opts.get("leaf_open_deg", 70.0)))
	mesh_box(hinge, "Leaf", Vector3(width - 0.06, door_h - 0.04, 0.045), Vector3(width / 2 - 0.03, door_h / 2, 0), wood)
	mesh_box(hinge, "Knob", Vector3(0.05, 0.05, 0.07), Vector3(width - 0.14, door_h * 0.47, 0.05), flat("b08d57"))
	mesh_box(door, "Chain", Vector3(0.015, 0.18, 0.015), Vector3(width / 2 + 0.07, door_h * 0.62, 0.15), flat("8e8a82"))
	mesh_box(hinge, "LeafHook", Vector3(0.04, 0.12, 0.09), Vector3(width / 2 - 0.03, 1.72, 0.06), flat("6f675c"))
	mesh_box(door, "Doormat", Vector3(width * 0.8, 0.015, 0.45), Vector3(0, 0.008, 0.46), flat("6a4a3a"))
	var sill := pin_socket(door, id + "_sill", Vector3(width * 0.32, 0.005, 0.17), str(opts.get("sill_pin", "")), false, 0.0, ["门槛", "Threshold"])
	var wall_v: Node3D = d.Wall
	# Plaster a hair proud of the wall and wider than the hole (no crisp door-shaped seam), the
	# skirting run on across it.
	solid_box(wall_v, "Plaster", Vector3(width + 0.3, door_h + 0.16, 0.214), Vector3(0, (door_h + 0.16) / 2, 0), wall_mat)
	mesh_box(wall_v, "Skirting", Vector3(width + 0.3, 0.12, 0.236), Vector3(0, 0.06, 0), finish("3e2c20", 0.6, true))
	mesh_box(wall_v, "CoatHook", Vector3(0.04, 0.12, 0.09), Vector3(width / 2 + 0.25, 1.72, 0.14), flat("6f675c"))
	mesh_box(wall_v, "Doormat", Vector3(width * 0.8, 0.015, 0.45), Vector3(0, 0.008, 0.46), flat("6a4a3a"))
	mesh_box(wall_v, "FallenChain", Vector3(0.22, 0.012, 0.03), Vector3(width / 2 - 0.05, 0.006, 0.17), flat("8e8a82"))
	d["sill"] = sill
	return d
