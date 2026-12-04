@tool
class_name Chapter1ArchitecturalShell3D
extends Node3D
## Parameterized thick architectural exterior shell, roof slabs, parapets, and foundation plinths
## for Chapter 1 scenes (Wake Room & North Wing). Ensures solid, leak-free exterior silhouettes
## from any external camera angle without floating floors or single-sided gaps.

const GENERATED_NAME := "_GeneratedShell"

@export var auto_rebuild: bool = true:
	set(v):
		auto_rebuild = v
		if auto_rebuild:
			_schedule_rebuild()

@export_range(0.15, 2.0, 0.02) var shell_thickness: float = 0.42:
	set(v):
		shell_thickness = maxf(0.15, v)
		_schedule_rebuild()

@export_range(0.15, 1.5, 0.02) var roof_thickness: float = 0.36:
	set(v):
		roof_thickness = maxf(0.15, v)
		_schedule_rebuild()

@export_range(0.0, 1.5, 0.05) var parapet_height: float = 0.48:
	set(v):
		parapet_height = maxf(0.0, v)
		_schedule_rebuild()

@export_range(0.4, 6.0, 0.1) var plinth_depth: float = 1.6:
	set(v):
		plinth_depth = maxf(0.4, v)
		_schedule_rebuild()

@export_range(0.0, 1.0, 0.05) var plinth_outset: float = 0.35:
	set(v):
		plinth_outset = maxf(0.0, v)
		_schedule_rebuild()

@export var include_corner_buttresses: bool = true:
	set(v):
		include_corner_buttresses = v
		_schedule_rebuild()

@export var wall_color: Color = Color(0.20, 0.22, 0.26, 1.0):
	set(v):
		wall_color = v
		_schedule_rebuild()

@export var roof_color: Color = Color(0.15, 0.16, 0.19, 1.0):
	set(v):
		roof_color = v
		_schedule_rebuild()

@export var plinth_color: Color = Color(0.12, 0.13, 0.15, 1.0):
	set(v):
		plinth_color = v
		_schedule_rebuild()

## Each zone dictionary supports:
##   "name": String
##   "min": Vector3 (x_min, base_y, z_min)
##   "max": Vector3 (x_max, roof_y, z_max)
##   "plinth_bottom": float (optional absolute Y for plinth bottom; defaults to min.y - plinth_depth)
##   "faces": Array[String] (subset of ["north", "south", "west", "east"]; north=-Z, south=+Z, west=-X, east=+X)
##   "cutouts": Array[Dictionary] (optional: {"face": "west", "u0": float, "u1": float, "y0": float, "y1": float})
##     where u is world Z for west/east faces, and world X for north/south faces.
@export var shell_zones: Array[Dictionary] = []:
	set(v):
		shell_zones = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_btn := rebuild

var _rebuild_queued: bool = false
var _wall_mat: StandardMaterial3D
var _roof_mat: StandardMaterial3D
var _plinth_mat: StandardMaterial3D


func _ready() -> void:
	if auto_rebuild:
		rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_do_queued_rebuild")


func _do_queued_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		rebuild()


func rebuild() -> void:
	var old := get_node_or_null(GENERATED_NAME)
	if old != null:
		remove_child(old)
		old.queue_free()

	var container := Node3D.new()
	container.name = GENERATED_NAME
	add_child(container)

	_wall_mat = _make_mat(wall_color, 0.90)
	_roof_mat = _make_mat(roof_color, 0.92)
	_plinth_mat = _make_mat(plinth_color, 0.94)

	for i in shell_zones.size():
		var z: Dictionary = shell_zones[i]
		_build_zone(container, z, i)


func _make_mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.02
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


func _add_box(parent: Node3D, label: String, center: Vector3, size: Vector3, mat: Material) -> void:
	if size.x <= 0.005 or size.y <= 0.005 or size.z <= 0.005:
		return
	var mi := MeshInstance3D.new()
	mi.name = label
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _build_zone(parent: Node3D, z: Dictionary, idx: int) -> void:
	var zname: String = str(z.get("name", "Zone_%d" % idx))
	var pmin: Vector3 = z.get("min", Vector3.ZERO)
	var pmax: Vector3 = z.get("max", Vector3(4.0, 3.6, 4.0))
	var t: float = float(z.get("shell_thickness", shell_thickness))
	var rt: float = float(z.get("roof_thickness", roof_thickness))
	var ph: float = float(z.get("parapet_height", parapet_height))
	var p_bot: float = float(z.get("plinth_bottom", pmin.y - plinth_depth))
	var faces: Array = z.get("faces", ["north", "south", "west", "east"])
	var cutouts: Array = z.get("cutouts", [])
	var has_roof: bool = bool(z.get("roof_enabled", true))
	var has_plinth: bool = bool(z.get("plinth_enabled", true))

	var root := Node3D.new()
	root.name = zname
	parent.add_child(root)

	var sx := pmax.x - pmin.x
	var sy := pmax.y - pmin.y
	var sz := pmax.z - pmin.z
	var cx := (pmin.x + pmax.x) * 0.5
	var cz := (pmin.z + pmax.z) * 0.5

	# 1. Foundation plinth beneath floor (solid grounded base, eliminates floating floors)
	if has_plinth and pmin.y > p_bot + 0.02:
		var h_plinth := (pmin.y - 0.01) - p_bot
		var ox := plinth_outset + t
		var oz := plinth_outset + t
		_add_box(
			root,
			"Plinth",
			Vector3(cx, p_bot + h_plinth * 0.5, cz),
			Vector3(sx + ox * 2.0, h_plinth, sz + oz * 2.0),
			_plinth_mat
		)

	# 2. Thick roof slab sealing top of volume
	if has_roof:
		var roof_extra_x := t * 2.0
		var roof_extra_z := t * 2.0
		_add_box(
			root,
			"RoofSlab",
			Vector3(cx, pmax.y + rt * 0.5, cz),
			Vector3(sx + roof_extra_x, rt, sz + roof_extra_z),
			_roof_mat
		)

	# 3. Exterior cladding walls (with optional cutouts so exterior windows/doors stay open)
	var wall_top := pmax.y + (rt if has_roof else 0.0) + ph
	var wall_bot := pmin.y - 0.02
	var wall_h := wall_top - wall_bot

	for f in faces:
		var face := str(f)
		var face_cuts := _filter_cutouts(cutouts, face)
		if face == "west":
			_build_cladding_face_x(root, "ShellWest", pmin.x - t * 0.5, t, pmin.z - t, pmax.z + t, wall_bot, wall_top, face_cuts)
		elif face == "east":
			_build_cladding_face_x(root, "ShellEast", pmax.x + t * 0.5, t, pmin.z - t, pmax.z + t, wall_bot, wall_top, face_cuts)
		elif face == "north":
			_build_cladding_face_z(root, "ShellNorth", pmin.z - t * 0.5, t, pmin.x - t, pmax.x + t, wall_bot, wall_top, face_cuts)
		elif face == "south":
			_build_cladding_face_z(root, "ShellSouth", pmax.z + t * 0.5, t, pmin.x - t, pmax.x + t, wall_bot, wall_top, face_cuts)

	# 4. Corner stone buttresses on exposed corners
	if include_corner_buttresses and faces.size() >= 2:
		var bw := t * 1.15
		var bh := wall_h
		var by := wall_bot + bh * 0.5
		var corners := [
			["NW", "north", "west", Vector3(pmin.x - t * 0.65, by, pmin.z - t * 0.65)],
			["NE", "north", "east", Vector3(pmax.x + t * 0.65, by, pmin.z - t * 0.65)],
			["SW", "south", "west", Vector3(pmin.x - t * 0.65, by, pmax.z + t * 0.65)],
			["SE", "south", "east", Vector3(pmax.x + t * 0.65, by, pmax.z + t * 0.65)],
		]
		for c in corners:
			if c[1] in faces and c[2] in faces:
				_add_box(root, "Buttress_%s" % c[0], c[3], Vector3(bw, bh, bw), _plinth_mat)


func _filter_cutouts(cutouts: Array, face: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in cutouts:
		if str(c.get("face", "")) == face:
			out.append(c)
	out.sort_custom(func(a, b): return float(a.get("u0", 0.0)) < float(b.get("u0", 0.0)))
	return out


func _build_cladding_face_x(parent: Node3D, label: String, x_center: float, thickness: float, z0: float, z1: float, y0: float, y1: float, cuts: Array[Dictionary]) -> void:
	if cuts.is_empty():
		_add_box(parent, label, Vector3(x_center, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(thickness, y1 - y0, z1 - z0), _wall_mat)
		return
	var cursor := z0
	var seg := 0
	for c in cuts:
		var u0 := clampf(float(c.get("u0", z0)), z0, z1)
		var u1 := clampf(float(c.get("u1", z0)), u0, z1)
		var cy0 := clampf(float(c.get("y0", y0)), y0, y1)
		var cy1 := clampf(float(c.get("y1", y1)), cy0, y1)
		if u0 > cursor + 0.01:
			_add_box(parent, "%s_S%d" % [label, seg], Vector3(x_center, (y0 + y1) * 0.5, (cursor + u0) * 0.5), Vector3(thickness, y1 - y0, u0 - cursor), _wall_mat)
			seg += 1
		if cy0 > y0 + 0.01:
			_add_box(parent, "%s_B%d" % [label, seg], Vector3(x_center, (y0 + cy0) * 0.5, (u0 + u1) * 0.5), Vector3(thickness, cy0 - y0, u1 - u0), _wall_mat)
		if y1 > cy1 + 0.01:
			_add_box(parent, "%s_T%d" % [label, seg], Vector3(x_center, (cy1 + y1) * 0.5, (u0 + u1) * 0.5), Vector3(thickness, y1 - cy1, u1 - u0), _wall_mat)
		cursor = u1
		seg += 1
	if z1 > cursor + 0.01:
		_add_box(parent, "%s_End" % label, Vector3(x_center, (y0 + y1) * 0.5, (cursor + z1) * 0.5), Vector3(thickness, y1 - y0, z1 - cursor), _wall_mat)


func _build_cladding_face_z(parent: Node3D, label: String, z_center: float, thickness: float, x0: float, x1: float, y0: float, y1: float, cuts: Array[Dictionary]) -> void:
	if cuts.is_empty():
		_add_box(parent, label, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z_center), Vector3(x1 - x0, y1 - y0, thickness), _wall_mat)
		return
	var cursor := x0
	var seg := 0
	for c in cuts:
		var u0 := clampf(float(c.get("u0", x0)), x0, x1)
		var u1 := clampf(float(c.get("u1", x0)), u0, x1)
		var cy0 := clampf(float(c.get("y0", y0)), y0, y1)
		var cy1 := clampf(float(c.get("y1", y1)), cy0, y1)
		if u0 > cursor + 0.01:
			_add_box(parent, "%s_S%d" % [label, seg], Vector3((cursor + u0) * 0.5, (y0 + y1) * 0.5, z_center), Vector3(u0 - cursor, y1 - y0, thickness), _wall_mat)
			seg += 1
		if cy0 > y0 + 0.01:
			_add_box(parent, "%s_B%d" % [label, seg], Vector3((u0 + u1) * 0.5, (y0 + cy0) * 0.5, z_center), Vector3(u1 - u0, cy0 - y0, thickness), _wall_mat)
		if y1 > cy1 + 0.01:
			_add_box(parent, "%s_T%d" % [label, seg], Vector3((u0 + u1) * 0.5, (cy1 + y1) * 0.5, z_center), Vector3(u1 - u0, y1 - cy1, thickness), _wall_mat)
		cursor = u1
		seg += 1
	if x1 > cursor + 0.01:
		_add_box(parent, "%s_End" % label, Vector3((cursor + x1) * 0.5, (y0 + y1) * 0.5, z_center), Vector3(x1 - cursor, y1 - y0, thickness), _wall_mat)
