@tool
extends RefCounted
## Declarative ArchBuilder scene assembler for calibrated 10-zone whitebox levels
## (Leyndell Royal Capital & Stormveil Castle).
## Converts architectural IR records into editable LevelStructure3D .tscn scenes built
## entirely from Godot StructurePiece3D nodes (SmartFloorZone3D, SmartWall3D, SmartStair3D,
## StructureParapet3D, StructureRamp3D, StructureColumn3D, StructureArch3D, StructureMass3D,
## and LevelAnchor3D).

const LevelStructureScript := preload("res://world/structure/LevelStructure3D.gd")
const SmartFloorScript := preload("res://world/building/recipes/Floors/SmartFloorZone3D.gd")
const SmartWallScript := preload("res://world/building/recipes/Walls/SmartWall3D.gd")
const SmartStairScript := preload("res://world/building/recipes/Stairs/SmartStair3D.gd")
const ParapetScript := preload("res://world/structure/StructureParapet3D.gd")
const RampScript := preload("res://world/structure/StructureRamp3D.gd")
const ColumnScript := preload("res://world/structure/StructureColumn3D.gd")
const ArchScript := preload("res://world/structure/StructureArch3D.gd")
const MassScript := preload("res://world/structure/StructureMass3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")

const MAT_DIR := "res://world/structure/materials"


static func er_to_gd(v: Array) -> Vector3:
	if v.size() < 3:
		return Vector3.ZERO
	return Vector3(float(v[0]), float(v[1]), -float(v[2]))


static func ensure_shared_materials() -> Dictionary:
	var abs_dir := ProjectSettings.globalize_path(MAT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var mats := {}
	for key in MassScript.WHITEBOX_PALETTE.keys():
		var path := "%s/wb_%s.tres" % [MAT_DIR, key]
		if ResourceLoader.exists(path):
			mats[key] = ResourceLoader.load(path)
		else:
			var mat: StandardMaterial3D = MassScript.whitebox_material(key).duplicate()
			var err := ResourceSaver.save(mat, path)
			if err == OK:
				mats[key] = ResourceLoader.load(path)
			else:
				mats[key] = mat
	return mats


static func _group(root: Node3D, group_name: String) -> Node3D:
	var g := root.get_node_or_null(group_name) as Node3D
	if g == null:
		g = Node3D.new()
		g.name = group_name
		root.add_child(g)
		g.owner = root
	return g


static func _unique_name(parent: Node, raw_name: String) -> String:
	var base := raw_name.validate_node_name()
	if base.is_empty():
		base = "Piece"
	if parent.get_node_or_null(base) == null:
		return base
	var idx := 2
	while parent.get_node_or_null("%s_%d" % [base, idx]) != null:
		idx += 1
	return "%s_%d" % [base, idx]


static func _attach(root: Node3D, parent: Node3D, node: Node3D, raw_name: String) -> void:
	node.name = _unique_name(parent, raw_name)
	parent.add_child(node)
	node.owner = root


static func _mat_for(mats: Dictionary, key: String) -> Material:
	if mats.has(key):
		return mats[key] as Material
	return mats.get("wall", null) as Material


static func build_zone_structure(ir: Dictionary, series_label: String, spec_graces: Dictionary = {}, spec_portals: Dictionary = {}) -> Node3D:
	var mats := ensure_shared_materials()
	var series := str(ir.get("series", "whitebox"))
	var zid := str(ir.get("zone_id", "zone_01"))

	var root := LevelStructureScript.new() as Node3D
	root.name = ("%s_%s" % [series, zid]).to_pascal_case()
	root.set("template_id", "%s_%s" % [series, zid])
	root.set("room_label", "%s · %s" % [series_label, zid])
	root.set("lot_size", 128)
	root.set("editor_grid", 0.25)

	var g_floors := _group(root, "Floors")
	var g_walls := _group(root, "Walls")
	var g_stairs := _group(root, "Stairs")
	var g_parapets := _group(root, "Parapets")
	var g_ramps := _group(root, "Ramps")
	var g_columns := _group(root, "Columns")
	var g_arches := _group(root, "Arches")
	var g_masses := _group(root, "Masses")
	var g_anchors := _group(root, "Anchors")

	for item in ir.get("items", []):
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var kind := str(d.get("kind", ""))
		var item_name := str(d.get("name", kind))
		var mat_key := str(d.get("mat_key", "wall"))
		var mat := _mat_for(mats, mat_key)

		match kind:
			"floor":
				_add_floor(root, g_floors, d, item_name, mat)
			"wall":
				_add_wall(root, g_walls, g_masses, d, item_name, mat_key, mat)
			"stair":
				_add_stair(root, g_stairs, g_ramps, d, item_name, mat, mats)
			"parapet":
				_add_parapet(root, g_parapets, d, item_name, mat_key, mat)
			"ramp":
				_add_ramp(root, g_ramps, d, item_name, mat_key, mat)
			"cylinder":
				_add_cylinder(root, g_columns, g_masses, d, item_name, mat_key, mat)
			"box":
				_add_box(root, g_masses, d, item_name, mat_key, mat)
			"pitched_roof":
				_add_pitched_roof(root, g_masses, d, item_name, mat_key, mat)
			"ladder":
				_add_ladder(root, g_masses, d, item_name, mats)
			"grace":
				_add_grace(root, g_anchors, g_masses, d, item_name, mats, spec_graces)
			"hollow_cylinder":
				_add_hollow_cylinder(root, g_masses, d, item_name, mat_key, mat)
			"hollow_pipe":
				_add_hollow_pipe(root, g_masses, d, item_name, mat_key, mat)
			"dome":
				_add_dome(root, g_masses, d, item_name, mat_key, mat)
			"polygon_prism":
				_add_polygon_prism(root, g_masses, d, item_name, mat_key, mat)
			"spire":
				_add_spire(root, g_masses, d, item_name, mat_key, mat)
			"arch_vault":
				_add_arch_vault(root, g_masses, d, item_name, mat_key, mat)
			"arch_portal":
				_add_arch_portal(root, g_arches, d, item_name, mat)
			"arch_span":
				_add_arch_span(root, g_arches, d, item_name, mat)
			"custom_mesh":
				_add_custom_mesh(root, g_masses, d, item_name, mat_key, mat)

	# Add zone-relevant shared Portal anchors under Anchors/ for 2D/3D ArchBuilder visibility.
	for pid in spec_portals:
		var pe: Dictionary = spec_portals[pid]
		var between: Array = pe.get("between", [])
		if zid in between:
			var a := AnchorScript.new() as Node3D
			a.set("anchor_id", str(pid))
			a.set("role", "portal")
			a.set("label", str(pid))
			a.position = er_to_gd(pe.get("pos", [0, 0, 0]))
			_attach(root, g_anchors, a, "Portal_%s" % str(pid))

	# Prune empty groups for clean scene hierarchy.
	for grp in [g_floors, g_walls, g_stairs, g_parapets, g_ramps, g_columns, g_arches, g_masses, g_anchors]:
		if grp.get_child_count() == 0:
			root.remove_child(grp)
			grp.queue_free()

	return root


static func _add_floor(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat: Material) -> void:
	var x0 := float(d["x_min"])
	var x1 := float(d["x_max"])
	var z0 := float(d["z_min"])
	var z1 := float(d["z_max"])
	var cx := 0.5 * (x0 + x1)
	var cz := 0.5 * (z0 + z1)
	var hx := maxf(0.05, 0.5 * absf(x1 - x0))
	var hz := maxf(0.05, 0.5 * absf(z1 - z0))

	var f := SmartFloorScript.new() as Node3D
	f.position = Vector3(cx, float(d["top_y"]), -cz)
	f.set("room_id", item_name)
	f.set("show_grid", false)
	f.set("floor_thickness", maxf(0.05, float(d.get("thickness", 0.6))))
	f.set("polygon", PackedVector2Array([
		Vector2(-hx, -hz),
		Vector2(hx, -hz),
		Vector2(hx, hz),
		Vector2(-hx, hz),
	]))
	f.set("floor_material", mat)
	_attach(root, parent, f, item_name)


static func _add_wall(root: Node3D, parent: Node3D, mass_parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var p1: Array = d["p1"]
	var p2: Array = d["p2"]
	var dx := float(p2[0]) - float(p1[0])
	var dz := float(p2[1]) - float(p1[1])
	var length := sqrt(dx * dx + dz * dz)
	if length < 0.05:
		return
	var h := float(d["height"])
	var thick := float(d.get("thickness", 0.8))
	var yb := float(d["y_bottom"])
	var ops_in: Array = d.get("openings", [])

	if h < 0.5 and ops_in.is_empty():
		var m := MassScript.new() as Node3D
		m.position = Vector3(0.5 * (float(p1[0]) + float(p2[0])), yb + 0.5 * h, -0.5 * (float(p1[1]) + float(p2[1])))
		m.rotation = Vector3(0.0, atan2(dz, dx), 0.0)
		m.set("profile", MassScript.Profile.BOX)
		m.set("size", Vector3(length, h, thick))
		m.set("material_key", mat_key)
		m.set("material", mat)
		_attach(root, mass_parent, m, item_name)
		return

	var w := SmartWallScript.new() as Node3D
	w.position = Vector3(float(p1[0]), yb, -float(p1[1]))
	w.set("grid_snap", 0.0)
	w.set("join_corners", false)
	w.set("skirting_enabled", false)
	w.set("start_point", Vector3.ZERO)
	w.set("end_point", Vector3(dx, 0.0, -dz))
	w.set("wall_height", h)
	w.set("wall_thickness", thick)
	var typed_ops: Array[Dictionary] = []
	for op in ops_in:
		typed_ops.append({
			"from": float(op["from"]),
			"to": float(op["to"]),
			"bottom": float(op.get("bottom", 0.0)),
			"top": float(op["top"]),
		})
	w.set("openings", typed_ops)
	w.set("wall_material", mat)
	_attach(root, parent, w, item_name)


static func _add_stair(root: Node3D, parent: Node3D, ramp_parent: Node3D, d: Dictionary, item_name: String, mat: Material, mats: Dictionary) -> void:
	var s_er: Array = d["start"]
	var e_er: Array = d["end"]
	var gd_s := er_to_gd(s_er)
	var gd_e := er_to_gd(e_er)
	var dx := gd_e.x - gd_s.x
	var dz := gd_e.z - gd_s.z
	var horiz := sqrt(dx * dx + dz * dz)
	if horiz < 0.2 or absf(gd_e.y - gd_s.y) < 0.1:
		return

	var width := float(d.get("width", 3.0))
	var st := SmartStairScript.new() as Node3D
	st.position = gd_s
	st.set("start_point", Vector3.ZERO)
	st.set("end_point", gd_e - gd_s)
	st.set("stair_width", width)
	st.set("standard_step_height", maxf(0.10, float(d.get("step_h", 0.25))))
	st.set("stair_material", mat)
	_attach(root, parent, st, item_name)

	if bool(d.get("add_rails", false)):
		var ux_er := (float(e_er[0]) - float(s_er[0])) / horiz
		var uz_er := (float(e_er[2]) - float(s_er[2])) / horiz
		var rx_er := -uz_er
		var rz_er := ux_er
		var wall_mat := _mat_for(mats, "wall")
		for pair in [[-1.0, "L"], [1.0, "R"]]:
			var sign := float(pair[0])
			var tag := str(pair[1])
			var ox := rx_er * (width * 0.5 + 0.2) * sign
			var oz := rz_er * (width * 0.5 + 0.2) * sign
			var rs := Vector3(float(s_er[0]) + ox, float(s_er[1]) + 1.0, -(float(s_er[2]) + oz))
			var re := Vector3(float(e_er[0]) + ox, float(e_er[1]) + 1.0, -(float(e_er[2]) + oz))
			var rail := RampScript.new() as Node3D
			rail.position = rs
			rail.set("start_point", Vector3.ZERO)
			rail.set("end_point", re - rs)
			rail.set("width", 0.4)
			rail.set("thickness", 1.2)
			rail.set("top_aligned", true)
			rail.set("material_key", "wall")
			rail.set("material", wall_mat)
			_attach(root, ramp_parent, rail, "%s_rail_%s" % [item_name, tag])


static func _add_parapet(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var p1: Array = d["p1"]
	var p2: Array = d["p2"]
	var fy := float(d["floor_y"])
	var s := Vector3(float(p1[0]), fy, -float(p1[1]))
	var e := Vector3(float(p2[0]), fy, -float(p2[1]))
	if s.distance_to(e) < 0.05:
		return
	var p := ParapetScript.new() as Node3D
	p.position = s
	p.set("start_point", Vector3.ZERO)
	p.set("end_point", e - s)
	p.set("wall_height", float(d.get("wall_h", 1.2)))
	p.set("merlon_height", float(d.get("merlon_h", 0.9)))
	p.set("thickness", float(d.get("thickness", 0.7)))
	p.set("material_key", mat_key)
	p.set("material", mat)
	_attach(root, parent, p, item_name)


static func _add_ramp(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var gs := er_to_gd(d["start"])
	var ge := er_to_gd(d["end"])
	if gs.distance_to(ge) < 0.05:
		return
	var r := RampScript.new() as Node3D
	r.position = gs
	r.set("start_point", Vector3.ZERO)
	r.set("end_point", ge - gs)
	r.set("width", float(d.get("width", 4.0)))
	r.set("thickness", float(d.get("thickness", 0.6)))
	r.set("top_aligned", bool(d.get("top_aligned", true)))
	r.set("material_key", mat_key)
	r.set("material", mat)
	_attach(root, parent, r, item_name)


static func _add_cylinder(root: Node3D, col_parent: Node3D, mass_parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var rad := float(d.get("radius", 1.0))
	var h := float(d.get("height", 2.0))
	var segs := int(d.get("segments", 16))
	var center := er_to_gd(d["center"])
	if rad <= 2.2 and mat_key != "grace":
		var c := ColumnScript.new() as Node3D
		c.position = center - Vector3(0.0, 0.5 * h, 0.0)
		c.set("style", ColumnScript.Style.OCTAGONAL if segs <= 8 else ColumnScript.Style.ROUND)
		c.set("radius", rad)
		c.set("height", h)
		c.set("base_height", 0.0)
		c.set("capital_height", 0.0)
		c.set("material_key", mat_key)
		c.set("material", mat)
		_attach(root, col_parent, c, item_name)
	else:
		var m := MassScript.new() as Node3D
		m.position = center
		m.set("profile", MassScript.Profile.CYLINDER)
		m.set("radius", rad)
		m.set("height", h)
		m.set("segments", segs)
		m.set("material_key", mat_key)
		m.set("material", mat)
		m.set("collision", mat_key != "fog" and mat_key != "grace")
		_attach(root, mass_parent, m, item_name)


static func _add_box(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var s: Array = d["size"]
	var m := MassScript.new() as Node3D
	m.position = er_to_gd(d["center"])
	var yaw := float(d.get("rot_y_deg", 0.0))
	if absf(yaw) > 0.001:
		m.rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	m.set("profile", MassScript.Profile.BOX)
	m.set("size", Vector3(float(s[0]), float(s[1]), float(s[2])))
	m.set("material_key", mat_key)
	m.set("material", mat)
	var passable := mat_key == "fog" or item_name.begins_with("WB_fog") or item_name.begins_with("Grace_")
	m.set("collision", not passable)
	_attach(root, parent, m, item_name)


static func _add_pitched_roof(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var m := MassScript.new() as Node3D
	m.position = er_to_gd(d["center"])
	m.set("profile", MassScript.Profile.PITCHED_ROOF)
	m.set("size", Vector3(float(d["size_x"]), float(d["ridge_h"]), float(d["size_z"])))
	m.set("ridge_axis", str(d.get("axis", "Z")))
	m.set("material_key", mat_key)
	m.set("material", mat)
	_attach(root, parent, m, item_name)


static func _add_ladder(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mats: Dictionary) -> void:
	var b := er_to_gd(d["base"])
	var h := float(d["height"])
	var w := float(d.get("width", 0.9))
	var yaw := float(d.get("facing_deg", 0.0))
	var m := MassScript.new() as Node3D
	m.position = b + Vector3(0.0, 0.5 * h, 0.0)
	if absf(yaw) > 0.001:
		m.rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	m.set("profile", MassScript.Profile.LADDER)
	m.set("size", Vector3(w, h, 0.25))
	m.set("material_key", "interactive")
	m.set("material", _mat_for(mats, "interactive"))
	_attach(root, parent, m, "%s_ladder" % item_name)


static func _add_grace(root: Node3D, anchor_parent: Node3D, mass_parent: Node3D, d: Dictionary, item_name: String, mats: Dictionary, spec_graces: Dictionary) -> void:
	var pos := er_to_gd(d["pos"])
	var g_entry: Dictionary = spec_graces.get(item_name, {})
	var label := str(g_entry.get("name", g_entry.get("name_en", item_name)))
	if g_entry.has("name_en") and g_entry.has("name_zh"):
		label = "%s (%s)" % [str(g_entry["name_en"]), str(g_entry["name_zh"])]

	var a := AnchorScript.new() as Node3D
	a.set("anchor_id", item_name)
	a.set("role", "grace")
	a.set("label", label)
	a.position = pos
	_attach(root, anchor_parent, a, "GraceAnchor_%s" % item_name)

	var m := MassScript.new() as Node3D
	m.position = pos
	m.set("profile", MassScript.Profile.GRACE_BEACON)
	m.set("material_key", "grace")
	m.set("material", _mat_for(mats, "grace"))
	m.set("collision", false)
	_attach(root, mass_parent, m, "Grace_%s" % item_name)


static func _add_hollow_cylinder(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var c_xz: Array = d["center_xz"]
	var yb := float(d["y_bot"])
	var yt := float(d["y_top"])
	var m := MassScript.new() as Node3D
	m.position = Vector3(float(c_xz[0]), yb, -float(c_xz[1]))
	m.set("profile", MassScript.Profile.HOLLOW_CYLINDER)
	m.set("inner_radius", float(d.get("r_in", 0.0)))
	m.set("radius", float(d["r_out"]))
	m.set("height", maxf(0.05, yt - yb))
	m.set("arc_start_deg", float(d.get("deg_start", 0.0)))
	m.set("arc_end_deg", float(d.get("deg_end", 360.0)))
	m.set("segments", int(d.get("segments", 24)))
	m.set("material_key", mat_key)
	m.set("material", mat)
	_attach(root, parent, m, item_name)


static func _add_hollow_pipe(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var p1 := er_to_gd(d["p1"])
	var p2 := er_to_gd(d["p2"])
	var m := MassScript.new() as Node3D
	m.position = p1
	m.set("profile", MassScript.Profile.HOLLOW_PIPE)
	m.set("size", p2 - p1)
	m.set("inner_radius", float(d["r_in"]))
	m.set("radius", float(d["r_out"]))
	m.set("segments", int(d.get("segments", 20)))
	m.set("material_key", mat_key)
	m.set("material", mat)
	_attach(root, parent, m, item_name)


static func _add_dome(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var c_xz: Array = d["center_xz"]
	var sy := float(d["spring_y"])
	var cy := float(d["crown_y"])
	var m := MassScript.new() as Node3D
	m.position = Vector3(float(c_xz[0]), sy, -float(c_xz[1]))
	m.set("profile", MassScript.Profile.DOME_SHELL)
	m.set("inner_radius", float(d["inner_r"]))
	m.set("radius", float(d["outer_r"]))
	m.set("height", maxf(1.0, cy - sy))
	m.set("oculus_radius", float(d["oculus_r"]))
	m.set("segments", int(d.get("segments", 32)))
	m.set("material_key", mat_key)
	m.set("material", mat)
	_attach(root, parent, m, item_name)


static func _add_polygon_prism(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var pts: Array = d["verts_xz"]
	if pts.size() < 3:
		return
	var cx := 0.0
	var cz := 0.0
	for p in pts:
		cx += float(p[0])
		cz += -float(p[1])
	cx /= float(pts.size())
	cz /= float(pts.size())
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2(float(p[0]) - cx, -float(p[1]) - cz))
	var yb := float(d["y_bottom"])
	var yt := float(d["y_top"])
	var m := MassScript.new() as Node3D
	m.position = Vector3(cx, yb, cz)
	m.set("profile", MassScript.Profile.POLYGON_PRISM)
	m.set("polygon", poly)
	m.set("height", maxf(0.05, yt - yb))
	m.set("material_key", mat_key)
	m.set("material", mat)
	_attach(root, parent, m, item_name)


static func _add_spire(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var pts: Array = d["verts_xz"]
	if pts.size() < 3:
		return
	var cx := float(d["cx"])
	var cz := -float(d["cz"])
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2(float(p[0]) - cx, -float(p[1]) - cz))
	var m := MassScript.new() as Node3D
	m.position = Vector3(cx, float(d["y_base"]), cz)
	m.set("profile", MassScript.Profile.SPIRE)
	m.set("polygon", poly)
	m.set("height", float(d["spire_h"]))
	m.set("material_key", mat_key)
	m.set("material", mat)
	_attach(root, parent, m, item_name)


static func _add_arch_vault(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var m := MassScript.new() as Node3D
	m.position = er_to_gd(d["center"])
	var yaw := float(d.get("yaw_deg", 0.0))
	if absf(yaw) > 0.001:
		m.rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
	m.set("profile", MassScript.Profile.ARCH_VAULT)
	m.set("size", Vector3(float(d["length"]), float(d["wall_h"]) + float(d["arch_r"]), float(d["width"])))
	m.set("spring_height", float(d["wall_h"]))
	m.set("height", float(d["arch_r"]))
	m.set("inner_radius", float(d.get("wall_t", 1.2)))
	m.set("segments", int(d.get("segments", 12)))
	m.set("material_key", mat_key)
	m.set("material", mat)
	_attach(root, parent, m, item_name)


static func _add_arch_portal(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat: Material) -> void:
	var open_w := float(d["open_w"])
	var total_w := float(d["total_w"])
	var total_h := float(d["total_h"])
	var spring_h := float(d["spring_h"])
	var arch_r := float(d["arch_r"])
	var yaw := float(d.get("yaw_deg", 0.0))
	var band := maxf(0.2, 0.5 * (total_w - open_w))
	var arch := ArchScript.new() as Node3D
	arch.position = er_to_gd(d["center"])
	arch.rotation = Vector3(0.0, deg_to_rad(yaw + 90.0), 0.0)
	arch.set("profile", ArchScript.Profile.ROUND)
	arch.set("start_point", Vector3(-0.5 * open_w, 0.0, 0.0))
	arch.set("end_point", Vector3(0.5 * open_w, 0.0, 0.0))
	arch.set("spring_height", spring_h)
	arch.set("rise", arch_r)
	arch.set("band", band)
	arch.set("depth", float(d.get("thickness", 3.0)))
	arch.set("jambs", true)
	arch.set("fill_to", total_h)
	arch.set("segments", int(d.get("segments", 10)))
	arch.set("material", mat)
	_attach(root, parent, arch, item_name)


static func _add_arch_span(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat: Material) -> void:
	var span_w := float(d["span_w"])
	var arch_h := float(d["arch_h"])
	var inner_r := span_w * 0.5
	var thick := maxf(0.8, span_w * 0.12)
	var ry_in := arch_h * 0.65 if inner_r > arch_h * 0.85 else inner_r
	var spring_off := (arch_h - ry_in) if inner_r > arch_h * 0.85 else maxf(0.5, arch_h - inner_r)
	var axis := str(d.get("axis", "X")).to_upper()

	var arch := ArchScript.new() as Node3D
	arch.position = er_to_gd(d["center"])
	if axis == "Z":
		arch.rotation = Vector3(0.0, PI * 0.5, 0.0)
	arch.set("profile", ArchScript.Profile.ROUND)
	arch.set("start_point", Vector3(-inner_r, 0.0, 0.0))
	arch.set("end_point", Vector3(inner_r, 0.0, 0.0))
	arch.set("spring_height", spring_off)
	arch.set("rise", ry_in)
	arch.set("band", thick)
	arch.set("depth", float(d["depth"]))
	arch.set("jambs", false)
	arch.set("fill_to", 0.0)
	arch.set("segments", int(d.get("segments", 8)))
	arch.set("material", mat)
	_attach(root, parent, arch, item_name)


static func _add_custom_mesh(root: Node3D, parent: Node3D, d: Dictionary, item_name: String, mat_key: String, mat: Material) -> void:
	var verts_in: Array = d.get("verts", [])
	var tris_in: Array = d.get("tris", [])
	if verts_in.is_empty() or tris_in.is_empty():
		return
	var gd_verts: Array[Vector3] = []
	var centroid := Vector3.ZERO
	for v in verts_in:
		var gv := er_to_gd(v)
		gd_verts.append(gv)
		centroid += gv
	centroid /= float(gd_verts.size())

	var faces := PackedVector3Array()
	for tri in tris_in:
		faces.append(gd_verts[int(tri[0])] - centroid)
		faces.append(gd_verts[int(tri[1])] - centroid)
		faces.append(gd_verts[int(tri[2])] - centroid)

	var m := MassScript.new() as Node3D
	m.position = centroid
	m.set("profile", MassScript.Profile.CUSTOM_MESH)
	m.set("custom_faces", faces)
	m.set("material_key", mat_key)
	m.set("material", mat)
	var passable := mat_key == "fog" or item_name.to_lower().contains("fog")
	m.set("collision", not passable)
	_attach(root, parent, m, item_name)


static func save_zone_scene(ir_json_path: String, out_tscn_path: String, series_label: String, spec: Dictionary = {}) -> Error:
	if not FileAccess.file_exists(ir_json_path):
		return ERR_FILE_NOT_FOUND
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ir_json_path))
	if not (parsed is Dictionary):
		return ERR_PARSE_ERROR
	var root := build_zone_structure(
		parsed as Dictionary,
		series_label,
		spec.get("graces", {}),
		spec.get("shared_portals", {})
	)
	var abs_out := ProjectSettings.globalize_path(out_tscn_path)
	DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, out_tscn_path)
	root.queue_free()
	return err
