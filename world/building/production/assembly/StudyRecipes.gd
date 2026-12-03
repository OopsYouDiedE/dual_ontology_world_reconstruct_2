@tool
extends RefCounted
## Study furniture and desk dressing for the Gothic reading rooms (desk calibration room first):
## a Victorian twin-pedestal writing desk, a high-backed chair, a stack of hardbacks, an inkwell
## with its quill and a few loose sheets. Native ArchBuilder recipes in RecipeGeometry Z-up space
## (x = width, y = depth with the front toward -Y, z = up); AcademyFurnitureCatalog refines the
## parts by name (wood / knob = brass / book / paper / glass), so no part is called "panel".

const Geo = preload("res://world/building/recipes/Shared/RecipeGeometry.gd")

static func _root(label: String, kind: String, dims: Dictionary, parent) -> Dictionary:
	var r = Geo.gen_group(label, [0, 0, 0], 0, parent)
	r["asset_type"] = kind
	r["front_axis"] = "-Y"
	for k in dims:
		r[k] = dims[k]
	return r

## Raised field on a face looking toward -Y: a bevelled board with a proud centre.
static func _field(label: String, x: float, y: float, z: float, w: float, h: float, mats: Dictionary, root) -> void:
	Geo.gen_box(label + "_Rail", [x, y - 0.004, z], [w, 0.012, h], mats.wood_dark, 0.004, root)
	Geo.gen_box(label + "_Raise", [x, y - 0.011, z], [w - 0.05, 0.012, h - 0.05], mats.wood, 0.006, root)

## Twin-pedestal writing desk: thick moulded top, two pedestals of three drawers with fielded
## fronts and brass pulls, a centre drawer over the kneehole, a plinth, fielded sides and a
## modesty back. `width` × `depth` footprint, top at `height`.
static func gen_pedestal_desk(label: String, mats: Dictionary, width: float = 1.5, depth: float = 0.8, height: float = 0.77, parent = null):
	var root = _root(label, "pedestal_desk", {"width": width, "depth": depth, "height": height}, parent)
	var top_t := 0.042
	Geo.gen_box(label + "_Top", [0, 0, height - top_t * 0.5], [width, depth, top_t], mats.wood, 0.01, root)
	Geo.gen_box(label + "_TopMould", [0, 0, height - top_t - 0.012], [width - 0.03, depth - 0.03, 0.024], mats.wood_dark, 0.008, root)
	var ped_w := 0.44
	var ped_d := depth - 0.07
	var body_h := height - top_t - 0.024
	var plinth := 0.075
	var front := -ped_d * 0.5
	for side in [-1.0, 1.0]:
		var cx: float = side * (width * 0.5 - ped_w * 0.5 - 0.02)
		var tag := "L" if side < 0.0 else "R"
		Geo.gen_box("%s_Plinth%s" % [label, tag], [cx, 0, plinth * 0.5], [ped_w + 0.03, ped_d + 0.03, plinth], mats.wood_dark, 0.01, root)
		Geo.gen_box("%s_Pedestal%s" % [label, tag], [cx, 0, plinth + (body_h - plinth) * 0.5], [ped_w, ped_d, body_h - plinth], mats.wood, 0.006, root)
		# Three graduated drawers (short, middle, deep) with fielded fronts and brass pulls.
		var hs := [0.16, 0.19, 0.24]
		var z := body_h - 0.015
		for i in hs.size():
			var h: float = hs[i]
			var zc := z - h * 0.5
			_field("%s_Drawer%s%d" % [label, tag, i], cx, front, zc, ped_w - 0.05, h - 0.02, mats, root)
			Geo.gen_cylinder("%s_Knob%s%d" % [label, tag, i], [cx, front - 0.03, zc], 0.014, 0.02, mats.gold, 10, root)
			Geo.gen_box("%s_KnobPlate%s%d" % [label, tag, i], [cx, front - 0.019, zc], [0.07, 0.004, 0.03], mats.gold, 0.002, root)
			z -= h + 0.008
		# Fielded outer side.
		var sx: float = cx + side * ped_w * 0.5
		var side_rec = Geo.gen_box("%s_SideRail%s" % [label, tag], [sx + side * 0.004, 0, plinth + (body_h - plinth) * 0.5], [0.012, ped_d - 0.06, body_h - plinth - 0.06], mats.wood_dark, 0.004, root)
		Geo.gen_box("%s_SideRaise%s" % [label, tag], [sx + side * 0.011, 0, plinth + (body_h - plinth) * 0.5], [0.012, ped_d - 0.11, body_h - plinth - 0.11], mats.wood, 0.006, root)
	# Kneehole: centre drawer under the top, modesty back.
	var knee_w := width - 2.0 * (ped_w + 0.02)
	_field(label + "_CentreDrawer", 0, front, body_h - 0.065, knee_w - 0.02, 0.1, mats, root)
	Geo.gen_box(label + "_CentreCase", [0, 0, body_h - 0.065], [knee_w, ped_d, 0.12], mats.wood, 0.004, root)
	Geo.gen_cylinder(label + "_KnobCentre", [0, front - 0.03, body_h - 0.065], 0.013, 0.02, mats.gold, 10, root)
	Geo.gen_box(label + "_Modesty", [0, ped_d * 0.5 - 0.03, plinth + (body_h - 0.125 - plinth) * 0.5], [knee_w, 0.018, body_h - 0.125 - plinth], mats.wood_dark, 0.004, root)
	return root

## High-backed study chair: turned front legs, back stiles rising to a pointed crest rail, a
## fielded back with a pointed-arch cut, stretchers and a leather seat pad.
static func gen_high_back_chair(label: String, mats: Dictionary, width: float = 0.5, depth: float = 0.5, seat_height: float = 0.47, back_height: float = 1.18, parent = null):
	var root = _root(label, "high_back_chair", {"width": width, "depth": depth, "height": back_height}, parent)
	var hw := width * 0.5 - 0.03
	var hd := depth * 0.5 - 0.03
	for sx in [-1.0, 1.0]:
		var x: float = sx * hw
		Geo.gen_lathe("%s_FrontLeg%d" % [label, int(sx)], [[0.022, 0.0], [0.026, 0.03], [0.018, 0.12], [0.024, 0.22], [0.017, 0.3], [0.02, seat_height - 0.03], [0.0, seat_height - 0.03]], 10, mats.wood, root, [x, -hd, 0])
		Geo.gen_beam("%s_Stile%d" % [label, int(sx)], [x, hd, 0.0], [x, hd + 0.05, back_height - 0.06], 0.042, 0.04, mats.wood, root, 0.006)
		Geo.gen_box("%s_SideStretcher%d" % [label, int(sx)], [x, 0, 0.16], [0.022, depth - 0.06, 0.03], mats.wood_dark, 0.004, root)
		Geo.gen_ico("%s_Finial%d" % [label, int(sx)], [x, hd + 0.05, back_height - 0.03], 0.028, mats.wood, 1, root)
	Geo.gen_box(label + "_FrontStretcher", [0, -hd, 0.2], [width - 0.06, 0.022, 0.028], mats.wood_dark, 0.004, root)
	Geo.gen_box(label + "_SeatFrame", [0, 0, seat_height - 0.03], [width, depth, 0.05], mats.wood, 0.008, root)
	Geo.gen_box(label + "_SeatLeather", [0, -0.01, seat_height + 0.008], [width - 0.05, depth - 0.07, 0.035], mats.book_red, 0.012, root)
	# Back: lower rail, fielded back with a pointed arch, crest rail with a pointed gable.
	var by := hd + 0.035
	Geo.gen_box(label + "_BackRail", [0, by, seat_height + 0.1], [width - 0.04, 0.03, 0.05], mats.wood, 0.004, root)
	var back_bot := seat_height + 0.13
	var back_top := back_height - 0.14
	var arch: Array = []
	var aw := width * 0.5 - 0.08
	for i in 13:
		var t := -1.0 + 2.0 * float(i) / 12.0
		arch.append([t * aw, back_top - 0.02 - 0.16 * pow(absf(t), 1.6)])
	var verts: Array = [[-aw, by + 0.012, back_bot], [aw, by + 0.012, back_bot]]
	for i in range(arch.size() - 1, -1, -1):
		verts.append([arch[i][0], by + 0.012, arch[i][1]])
	var face: Array = []
	for i in verts.size():
		face.append(i)
	var back_verts: Array = []
	for v in verts:
		back_verts.append([v[0], v[1] + 0.016, v[2]])
	var n := verts.size()
	var all := verts + back_verts
	var faces: Array = [face]
	var rev: Array = []
	for i in n:
		rev.append(n + n - 1 - i)
	faces.append(rev)
	for i in n:
		faces.append([i, n + i, n + (i + 1) % n, (i + 1) % n])
	Geo.gen_mesh(label + "_BackField", all, faces, mats.wood_dark, root)
	Geo.gen_box(label + "_BackFrame", [0, by + 0.02, (back_bot + back_top) * 0.5], [width - 0.04, 0.012, back_top - back_bot + 0.06], mats.wood, 0.004, root)
	Geo.gen_box(label + "_CrestRail", [0, by + 0.04, back_top + 0.03], [width - 0.02, 0.035, 0.07], mats.wood, 0.006, root)
	Geo.gen_polyprism(label + "_Crest", [[-0.09, by + 0.025], [0.09, by + 0.025], [0.09, by + 0.055], [-0.09, by + 0.055]], back_top + 0.06, back_top + 0.07, mats.wood, root)
	Geo.gen_beam(label + "_CrestL", [-0.12, by + 0.04, back_top + 0.06], [0.0, by + 0.04, back_top + 0.12], 0.03, 0.03, mats.wood, root, 0.004)
	Geo.gen_beam(label + "_CrestR", [0.12, by + 0.04, back_top + 0.06], [0.0, by + 0.04, back_top + 0.12], 0.03, 0.03, mats.wood, root, 0.004)
	return root

## Three near-aligned leather volumes: separate boards, a rounded banded spine and inset leaves.
static func gen_book_stack(label: String, mats: Dictionary, count: int = 3, seed: int = 3, parent = null):
	var root = _root(label, "book_stack", {"count": count}, parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var z := 0.0
	var volume_count := maxi(count, 1)
	var bindings := ["Oxblood", "Tan", "Dark"]
	var leathers := [mats.book_red, mats.wood_light, mats.wood_dark]
	for i in volume_count:
		var w := maxf(0.116, 0.238 - i * 0.012) + rng.randf_range(-0.003, 0.003)
		var d := maxf(0.108, 0.176 - i * 0.009) + rng.randf_range(-0.003, 0.003)
		var t := rng.randf_range(0.033, 0.042)
		var finish: int = i % bindings.size()
		var binding: String = "%s_Binding%s" % [label, bindings[finish]]
		var leather: Material = leathers[finish]
		var book = Geo.gen_group("%s_Volume%d" % [label, i], [rng.randf_range(-0.007, 0.007), rng.randf_range(-0.006, 0.006), z], rng.randf_range(-0.08, 0.08), root)
		var board := 0.0035
		for cover_z in [board * 0.5, t - board * 0.5]:
			Geo.gen_box(binding + "_Board", [0, 0.001, cover_z], [w, d - 0.002, board], leather, 0.0013, book)
		Geo.gen_box(label + "_PaperBlock", [0, 0.002, t * 0.5], [w - 0.008, d - 0.008, t - 2.0 * board], mats.cream, 0.001, book)
		var spine_y := -d * 0.5 + 0.002
		_book_spine(binding + "_Spine", -w * 0.5, w * 0.5, spine_y, t, 0.006, leather, book)
		for x_frac in [-0.39, -0.21, 0.28, 0.39]:
			var x: float = w * x_frac
			_book_spine(binding + "_Band", x - 0.0018, x + 0.0018, spine_y, t, 0.00725, leather, book)
		_book_spine(label + "_BindingStamp", -w * 0.135, w * 0.09, spine_y, t * 0.61, 0.0065, mats.gold, book, t * 0.195)
		_book_leaves(label + "_PaperEdges", w - 0.008, d - 0.008, board, t - board, mats, book)
		if i == volume_count - 1:
			Geo.gen_box(label + "_BindingStamp", [0, d * 0.09, t + 0.00014], [w * 0.34, d * 0.24, 0.00035], mats.gold, 0.00005, book)
		z += t
	return root

static func _book_spine(label: String, left: float, right: float, y: float, height: float,
		curve: float, mat: Material, parent: Dictionary, z := 0.0) -> void:
	var points: Array = []
	var faces: Array = []
	const STEPS := 9
	for i in STEPS:
		var t := float(i) / (STEPS - 1)
		var rounded_y := y - curve * sin(PI * t)
		points.append([left, rounded_y, z + height * t])
		points.append([right, rounded_y, z + height * t])
		if i > 0:
			var k := i * 2
			faces.append([k - 2, k - 1, k + 1, k])
	Geo.gen_mesh(label, points, faces, mat, parent)

static func _book_leaves(label: String, w: float, d: float, z_min: float, z_max: float, mats: Dictionary, parent: Dictionary) -> void:
	var points: Array = []
	var faces: Array = []
	var x := w * 0.5 + 0.00015
	var y := d * 0.5 + 0.00215
	var paper_edge: Material = Geo.gen_solid_material("StudyPageLines", mats.cream.albedo_color.darkened(0.32), 0.86)
	for i in range(1, 13):
		var bottom := lerpf(z_min + 0.001, z_max - 0.001, float(i) / 13.0)
		var top := bottom + (0.00022 if i % 4 == 0 else 0.000125)
		var k := points.size()
		points.append_array([[x, y, bottom], [-x, y, bottom], [-x, y, top], [x, y, top],
			[x, -y + 0.005, bottom], [x, -y + 0.005, top], [-x, -y + 0.005, bottom], [-x, -y + 0.005, top]])
		faces.append_array([[k, k + 1, k + 2, k + 3], [k + 4, k, k + 3, k + 5], [k + 1, k + 6, k + 7, k + 2]])
	Geo.gen_mesh(label, points, faces, paper_edge, parent)

## Beveled blue-gray glass with inset ink, a hollow lip and a visibly asymmetric goose feather.
static func gen_inkwell_quill(label: String, mats: Dictionary, parent = null):
	var root = _root(label, "inkwell_quill", {"height": 0.25}, parent)
	var glass: StandardMaterial3D = Geo.gen_solid_material("StudyBlueGrayGlass", "#88a4bd", 0.18, 0.11, 0, true)
	glass.albedo_color.a = 0.43
	glass.clearcoat_enabled = true
	glass.clearcoat = 0.65
	glass.clearcoat_roughness = 0.11
	var lip: StandardMaterial3D = glass.duplicate()
	lip.albedo_color.a = 0.82
	var ink: Material = Geo.gen_solid_material("StudyBlueBlackInk", "#1a2635", 0.23)
	var bottle := _inkwell_facets(label + "_GlassBody", [[0.033, 0.008, 0.0], [0.037, 0.008, 0.004],
		[0.034, 0.007, 0.039], [0.025, 0.007, 0.052], [0.013, 0.004, 0.056]], glass, root)
	bottle.casts_shadow = false
	_inkwell_facets(label + "_GlassInk", [[0.030, 0.007, 0.005], [0.029, 0.006, 0.032], [0.025, 0.006, 0.038]], ink, root, true)
	# Return the glass profile inside itself, leaving a real open mouth above the liquid.
	Geo.gen_lathe(label + "_GlassLip", [[0, 0.051], [0.015, 0.051], [0.016, 0.054], [0.016, 0.060],
		[0.019, 0.061], [0.019, 0.065], [0.017, 0.067], [0.012, 0.067], [0.011, 0.064],
		[0.011, 0.053], [0, 0.053]], 36, lip, root).casts_shadow = false
	var a := Vector3(0.000, 0.000, 0.047)
	var b := Vector3(0.082, 0.026, 0.248)
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3(0, 1, 0)).normalized()
	var rise := side.cross(axis).normalized()
	var feather_light: Material = Geo.gen_solid_material("StudyFeatherIvory", "#ece4d2", 0.81)
	var feather_shade: Material = Geo.gen_solid_material("StudyFeatherGray", "#bfbbb0", 0.88)
	var shaft: Material = Geo.gen_solid_material("StudyQuillKeratin", "#a69a85", 0.58)
	var rachis := func(t: float) -> Vector3: return a.lerp(b, t) - side * (0.021 * sin(PI * t))
	for i in 12:
		var t0 := float(i) / 12.0
		var t1 := float(i + 1) / 12.0
		var r := lerpf(0.0030, 0.00050, t0)
		Geo.gen_beam("%s_QuillDetailShaft%02d" % [label, i], rachis.call(t0), rachis.call(t1), r, r, shaft, root, r * 0.24)
	for wing in [-1.0, 1.0]:
		var verts: Array = []
		var faces: Array = []
		for k in 21:
			var t := float(k) / 20.0
			var center: Vector3 = rachis.call(lerpf(0.17, 1.0, t))
			var profile := pow(maxf(0.0, sin(PI * t)), 0.72)
			var cut := 0.58 if (k in [4, 8, 15] if wing < 0.0 else k in [6, 12]) else 1.0
			var spread: float = 0.022 * profile * (1.0 if wing < 0.0 else 0.64) * cut
			verts.append_array([center, center + side * (spread * wing) + axis * (spread * 0.58) + rise * (spread * 0.15)])
			if k > 0 and k < 20 and k % 2 == 1:
				var barb: Vector3 = center + (verts[-1] - center) * 0.84 + rise * 0.00021
				Geo.gen_beam("%s_QuillDetailBarb%d_%d" % [label, int(wing), k], center + rise * 0.00021, barb,
					0.00021, 0.00021, feather_shade, root, 0.00005)
			if k > 0:
				var q := k * 2
				faces.append_array([[q - 2, q, q + 1, q - 1], [q - 1, q + 1, q, q - 2]])
		Geo.gen_mesh("%s_QuillDetailVane%d" % [label, int(wing)], verts, faces, feather_light if wing < 0.0 else feather_shade, root)
	return root

static func _inkwell_facets(label: String, profile: Array, mat: Material, parent: Dictionary, seal_top := false) -> Dictionary:
	var points: Array = []
	var faces: Array = [[7, 6, 5, 4, 3, 2, 1, 0]]
	for section in profile:
		var r: float = section[0]
		var q: float = r - section[1]
		var z: float = section[2]
		var k := points.size()
		points.append_array([[q, -r, z], [r, -q, z], [r, q, z], [q, r, z],
			[-q, r, z], [-r, q, z], [-r, -q, z], [-q, -r, z]])
		if k > 0:
			for i in 8:
				var j := (i + 1) % 8
				faces.append([k - 8 + i, k - 8 + j, k + j, k + i])
	if seal_top:
		faces.append(Array(range(points.size() - 8, points.size())))
	return Geo.gen_mesh(label, points, faces, mat, parent)

## A few loose written sheets, fanned, the top one curling.
static func gen_loose_papers(label: String, mats: Dictionary, count: int = 3, seed: int = 5, parent = null):
	var root = _root(label, "loose_papers", {"count": count}, parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in maxi(1, count):
		var leaf = Geo.gen_group("%s_Leaf%d" % [label, i], [rng.randf_range(-0.05, 0.05), rng.randf_range(-0.04, 0.04), 0.0008 * i], rng.randf_range(-0.5, 0.5), root)
		Geo.gen_box("%s_PaperSheet%d" % [label, i], [0, 0, 0.0004], [0.21, 0.28, 0.0008], mats.cream, 0.0, leaf)
		for line in 7:
			Geo.gen_box("%s_PaperInk%d_%d" % [label, i, line], [rng.randf_range(-0.02, 0.0), 0.09 - 0.03 * line, 0.0009], [rng.randf_range(0.1, 0.15), 0.003, 0.0002], mats.wood_dark, 0.0, leaf)
	return root
