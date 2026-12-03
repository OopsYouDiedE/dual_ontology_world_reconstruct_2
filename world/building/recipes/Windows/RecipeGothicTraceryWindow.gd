@tool
extends "res://world/structure/StructurePiece3D.gd"
## A stone-splayed twin lancet. Local +Z faces the room, and Y=0 is the sill.
## Fit width and height to the host SmartWall opening. Only the glazing stops movement;
## the stone and mullions cast their own silhouette onto the floor.

const Geo := preload("res://world/building/recipes/Shared/RecipeGeometry.gd")

@export var width := 2.12:
	set(v): width = maxf(v, 1.0); shape_changed()
@export var height := 2.62:
	set(v): height = maxf(v, 1.4); mesh_changed()
@export var stone: Material:
	set(v): stone = v; mesh_changed()
@export var moulding: Material:
	set(v): moulding = v; mesh_changed()
@export var shadow_stone: Material:
	set(v): shadow_stone = v; mesh_changed()
@export var glazing: Material:
	set(v): glazing = v; mesh_changed()

func plan_kind() -> String:
	return "window"

func shape_key() -> Array:
	return [width, height]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([to_plan(Vector3(-width * 0.5, 0, 0.16)), to_plan(Vector3(width * 0.5, 0, 0.16)),
		to_plan(Vector3(width * 0.5, 0, -0.28)), to_plan(Vector3(-width * 0.5, 0, -0.28))])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()
	var group := Geo.gen_group("Tracery") as Dictionary
	var frame_hw := width * 0.49
	var frame_spring := height * 0.51
	var frame_crown := height * 0.96
	# Closure of the rectangular wall opening outside the pointed silhouette. Each cell is
	# a slice of one deep reveal, so the exterior beam passes through a true pointed hole.
	var outer := _head(0.0, frame_hw, frame_spring, frame_crown)
	var wall_top := height + 0.025
	for i in outer.size() - 1:
		var a := outer[i]
		var b := outer[i + 1]
		_prism("Spandrel%d" % i, PackedVector2Array([a, b, Vector2(b.x, wall_top), Vector2(a.x, wall_top)]),
			-0.28, 0.104, stone, group)
	# The inside face splays toward the room. Three mouldings, separated physically in Z,
	# give a bright arris, a recessed fillet and the deep blue outer jamb.
	var ring_specs := [[frame_hw, frame_spring, frame_crown, 0.19, -0.28, 0.117, stone],
		[frame_hw - 0.135, frame_spring, frame_crown - 0.09, 0.094, -0.14, 0.146, moulding],
		[frame_hw - 0.205, frame_spring, frame_crown - 0.162, 0.047, -0.25, 0.11, shadow_stone]]
	for i in ring_specs.size():
		var spec: Array = ring_specs[i]
		var path := _pointed_loop(0.0, spec[0], 0.04, spec[1], spec[2])
		_band("Reveal%d" % i, path, spec[3], spec[4], spec[5], spec[6], group)
	Geo.gen_box("SplayedSill", [0, -0.018, 0.019], [width + 0.23, 0.61, 0.14], moulding, 0.015, group)
	Geo.gen_box("SillDrip", [0, -0.201, -0.057], [width + 0.27, 0.22, 0.045], shadow_stone, 0.008, group)
	# The glass sits just outside the mullions and does not occlude the exterior light.
	var glass_shape := _pointed_loop(0.0, frame_hw - 0.085, 0.02, frame_spring, frame_crown - 0.07)
	_prism("NightGlass", glass_shape, -0.265, -0.257, glazing, group, false)
	var leaf_hw := (frame_hw - 0.252) / 2.0
	for side: float in [-1.0, 1.0]:
		var x := side * (leaf_hw + 0.024)
		var leaf := _pointed_loop(x, leaf_hw, 0.086, height * 0.486, height * 0.704)
		_band("Lancet%d" % int(side), leaf, 0.077, -0.255, -0.115, shadow_stone, group)
		_band("LancetSlip%d" % int(side), leaf, 0.023, -0.117, -0.083, moulding, group)
	var rose_center := Vector2(0, height * 0.759)
	var rose_r := minf(width * 0.145, height * 0.105)
	var rose := PackedVector2Array()
	var quatrefoil := PackedVector2Array()
	# Envelope of four overlapping circles, giving true concave cusps between lobes.
	for i in 64:
		var unit := Vector2.from_angle(TAU * i / 64.0)
		var lobe := 0.0
		for j in 4:
			var offset := Vector2.from_angle(j * PI * 0.5) * rose_r * 0.44
			var along := unit.dot(offset)
			lobe = maxf(lobe, along + sqrt(maxf(0.0, pow(rose_r * 0.48, 2) - offset.length_squared() + along * along)))
		quatrefoil.append(rose_center + unit * lobe)
		rose.append(rose_center + unit * rose_r * 1.12)
	_band("OculusMould", rose, 0.039, -0.229, -0.081, moulding, group)
	_band("Quatrefoil", quatrefoil, 0.052, -0.253, -0.101, shadow_stone, group)
	_band("QuatrefoilBead", quatrefoil, 0.018, -0.106, -0.070, moulding, group)
	add_child(Geo.finish(group))
	var body := StaticBody3D.new()
	var barrier := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, 0.14)
	barrier.shape = shape
	barrier.position = Vector3(0, height * 0.5, -0.25)
	if not Engine.is_editor_hint():
		body.add_child(barrier)
		add_child(body)
	else:
		barrier.free()
		body.free()

func _head(x: float, half: float, spring: float, crown: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 25:
		var u := -1.0 + i / 12.0
		points.append(Vector2(x + half * u, spring + (crown - spring) * sqrt(maxf(0.0, (4.0 - pow(absf(u) + 1.0, 2)) / 3.0))))
	return points

func _pointed_loop(x: float, half: float, bottom: float, spring: float, crown: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(x - half, bottom)])
	points.append_array(_head(x, half, spring, crown))
	points.append(Vector2(x + half, bottom))
	return points

func _band(label: String, points: PackedVector2Array, breadth: float, back: float, front: float,
		mat: Material, parent: Dictionary) -> void:
	# Joined ring, batched by profile: the same two arrises are shared by adjoining stones.
	var verts: Array = []
	var faces: Array = []
	for i in points.size():
		var prev := points[posmod(i - 1, points.size())]
		var next := points[(i + 1) % points.size()]
		var a := (points[i] - prev).normalized().orthogonal()
		var b := (next - points[i]).normalized().orthogonal()
		var offset := (a + b).normalized() * breadth * 0.5 / maxf(0.48, a.dot((a + b).normalized()))
		for z in [back, front]:
			for p in [points[i] - offset, points[i] + offset]:
				verts.append([p.x, -z, p.y])
	for i in points.size():
		var a := i * 4
		var b := ((i + 1) % points.size()) * 4
		faces.append_array([[a, b, b + 1, a + 1], [a + 3, b + 3, b + 2, a + 2],
			[a + 2, b + 2, b, a], [a + 1, b + 1, b + 3, a + 3]])
	Geo.gen_mesh(label, verts, faces, mat, parent)

func _prism(label: String, points: PackedVector2Array, back: float, front: float,
		mat: Material, parent: Dictionary, casts_shadow := true) -> void:
	var vertices: Array = []
	var n := points.size()
	for z in [back, front]:
		for p in points:
			vertices.append([p.x, -z, p.y])
	# RecipeGeometry builds faces with outdoor CCW facing; loop may run in either direction.
	var faces: Array = [[], []]
	var clockwise := Geometry2D.is_polygon_clockwise(points)
	for i in n:
		faces[0].append(i if clockwise else n - 1 - i)
		faces[1].append(n + (n - 1 - i if clockwise else i))
		var next := (i + 1) % n
		faces.append([i, next, n + next, n + i] if not clockwise else [next, i, n + i, n + next])
	var result := Geo.gen_mesh(label, vertices, faces, mat, parent) as Dictionary
	result.casts_shadow = casts_shadow
