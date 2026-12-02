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

## A short stack of cloth- and leather-bound hardbacks, one lying across the others.
static func gen_book_stack(label: String, mats: Dictionary, count: int = 3, seed: int = 3, parent = null):
	var root = _root(label, "book_stack", {"count": count}, parent)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var z := 0.0
	for i in maxi(1, count):
		var w := rng.randf_range(0.17, 0.24)
		var d := rng.randf_range(0.12, 0.16)
		var t := rng.randf_range(0.028, 0.045)
		var yaw := rng.randf_range(-0.25, 0.25) + (0.0 if i < count - 1 else rng.randf_range(0.5, 0.9))
		var book = Geo.gen_group("%s_Volume%d" % [label, i], [rng.randf_range(-0.01, 0.01), rng.randf_range(-0.01, 0.01), z], yaw, root)
		Geo.gen_box("%s_BookCover%d" % [label, i], [0, 0, t * 0.5], [w, d, t], mats.book_red if i % 3 == 0 else mats.book_blue if i % 3 == 1 else mats.wood_dark, 0.004, book)
		Geo.gen_box("%s_PaperBlock%d" % [label, i], [0.006, -0.004, t * 0.5], [w - 0.008, d - 0.006, t - 0.006], mats.cream, 0.001, book)
		z += t
	return root

## A stoneware inkwell with a brass collar and a goose quill standing in it.
static func gen_inkwell_quill(label: String, mats: Dictionary, parent = null):
	var root = _root(label, "inkwell_quill", {"height": 0.24}, parent)
	Geo.gen_lathe(label + "_Inkwell", [[0.0, 0.0], [0.034, 0.0], [0.038, 0.012], [0.036, 0.034], [0.024, 0.046], [0.0, 0.046]], 14, mats.wood_dark, root, [0, 0, 0])
	Geo.gen_lathe(label + "_BrassCollar", [[0.0, 0.044], [0.016, 0.044], [0.016, 0.056], [0.0, 0.056]], 12, mats.gold, root, [0, 0, 0])
	# The quill leans back out of the well: a thin shaft and a tapered vane on both sides.
	var a := Vector3(0.0, 0.0, 0.03)
	var b := Vector3(0.05, 0.07, 0.25)
	Geo.gen_beam(label + "_QuillShaftLinen", [a.x, a.y, a.z], [b.x, b.y, b.z], 0.004, 0.004, mats.cream, root, 0.001)
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3(0, 0, 1)).normalized()
	var verts: Array = []
	var steps := 8
	for i in steps + 1:
		var t := float(i) / float(steps)
		var p := a.lerp(b, 0.28 + 0.72 * t)
		var w := 0.022 * sin(PI * clampf(t * 1.1, 0.0, 1.0)) + 0.002
		verts.append([p.x - side.x * w, p.y - side.y * w, p.z - side.z * w])
		verts.append([p.x + side.x * w * 0.6, p.y + side.y * w * 0.6, p.z + side.z * w * 0.6])
	var faces: Array = []
	for i in steps:
		var k := i * 2
		faces.append([k, k + 2, k + 3, k + 1])
		faces.append([k + 1, k + 3, k + 2, k])
	Geo.gen_mesh(label + "_QuillVaneLinen", verts, faces, mats.cream, root)
	return root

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
