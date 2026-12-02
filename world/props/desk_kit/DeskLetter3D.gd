@tool
class_name DeskLetter3D
extends DeskPaper3D
## The letter to take: a sealed envelope 220 × 110 mm (DL) of cream laid paper, lying back up the
## way it was left — the pointed top flap closed over the body with its fold lines drawn in, the
## two side folds meeting under it, and a raised oxblood wax seal pressed over the flap's point.
## Turned over (−Y) it shows the name in dark-brown ink. Cream and red tell it apart from the warm
## sheet laid over its corner.

const R18n := preload("res://framework/ui/R18n.gd")
const SIZE := Vector3(0.220, 0.004, 0.110)
## The seal on the back holds the folded letter this far off the desk.
const LIFT := 0.0032
const PARCHMENT := Color("e2d5bb")
const FOLD_INK := Color("5a4630")

@export var address_zh := "北翼值夜人  亲启"
@export var address_en := "By hand — the Night Warden, North Wing"

func _init() -> void:
	prop_id = "letter"
	examine_distance = 0.34
	# Three layers of folded paper are stiff: no bow, a quarter of a leaf's flutter.
	held_bow = 0.0
	flex_scale = 0.25

func true_size() -> Vector3:
	return SIZE

func _build() -> void:
	var size := Vector2(SIZE.x, SIZE.z)
	# Back of the envelope (up on the desk): the body with the side folds.
	var back := paper_material(PARCHMENT, PARCHMENT.darkened(0.05))
	back.set_shader_parameter("bow", 0.0)
	back.set_shader_parameter("curl", 0.0)
	back.set_shader_parameter("fibre", 0.06)
	back.set_shader_parameter("edge_age", 0.12)
	back.set_shader_parameter("translucency", 0.1)
	sheet(size, back, Vector3(0, LIFT + 0.0008, 0))
	# Address side, face down.
	var front := paper_material(PARCHMENT.darkened(0.02), PARCHMENT.darkened(0.05))
	front.set_shader_parameter("translucency", 0.1)
	var front_mi := sheet(size, front, Vector3(0, LIFT, 0))
	front_mi.rotation_degrees = Vector3(180, 0, 0)
	front_mi.set_meta(&"rigid", true)
	set_ink(front, ink_texture(size, R18n.pick(address_zh, address_en), 7.0, Vector2(0.12, 0.30), HORIZONTAL_ALIGNMENT_CENTER))
	# Top flap: a shallow point from the top edge (−Z) down to 62 % of the height, a hair proud.
	var hw := SIZE.x * 0.5
	var top := -SIZE.z * 0.5
	var tip := Vector3(0, LIFT + 0.0014, top + SIZE.z * 0.62)
	var flap := _tri(Vector3(-hw, LIFT + 0.0011, top), Vector3(hw, LIFT + 0.0011, top), tip)
	part(flap, toon("envelope"), Vector3.ZERO, Vector3.ZERO, null, false).set_meta(&"rigid", true)
	# Fold lines: the flap's two edges, and the side folds running in from the bottom corners.
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = FOLD_INK
	for seg in [[Vector3(-hw, 0, top), tip], [Vector3(hw, 0, top), tip],
			[Vector3(-hw, 0, -top), Vector3(-hw * 0.1, 0, top + SIZE.z * 0.48)], [Vector3(hw, 0, -top), Vector3(hw * 0.1, 0, top + SIZE.z * 0.48)]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		a.y = LIFT + 0.0016
		b.y = LIFT + 0.0016
		var mid := (a + b) * 0.5
		var len := a.distance_to(b)
		var line := part(box(Vector3(0.0007, 0.0001, len)), ink, mid, Vector3(0, rad_to_deg(atan2(b.x - a.x, b.z - a.z)), 0), null, false)
		line.set_meta(&"rigid", true)
	# Raised wax seal over the flap's point: a poured disc with a thick lip and a pressed device.
	var seal_pos := Vector3(0, LIFT + 0.0016, tip.z - 0.004)
	var wax := toon("wax")
	part(cyl(0.0125, 0.0135, 0.0032, 28), wax, seal_pos + Vector3(0, 0.0016, 0))
	part(torus(0.0095, 0.0128, 28, 8), wax, seal_pos + Vector3(0, 0.0034, 0))
	part(cyl(0.0068, 0.0068, 0.0012, 6), wax, seal_pos + Vector3(0, 0.0036, 0))
	part(box(Vector3(0.0016, 0.0008, 0.009)), wax, seal_pos + Vector3(0, 0.0044, 0))
	part(box(Vector3(0.009, 0.0008, 0.0016)), wax, seal_pos + Vector3(0, 0.0044, 0))

static func _tri(a: Vector3, b: Vector3, c: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [a, c, b]:
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
	return st.commit()

func focus_point() -> Vector3:
	return global_transform * Vector3(0, LIFT + 0.001, 0)
