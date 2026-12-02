@tool
class_name DeskLetter3D
extends DeskPaper3D
## The letter to take: no envelope — one sheet of warm laid paper folded in three to 220 × 110 mm
## and closed with an oxblood wax seal across the last fold, the way a letter went by hand around
## 1900. Front (+Y): the name in dark-brown ink. Back (−Y): the folded-in edge and the seal.
## Its parchment tone and the red seal tell it apart from the white sheet left beside it.

const R18n := preload("res://framework/ui/R18n.gd")
const SIZE := Vector3(0.220, 0.004, 0.110)
## The seal on the back holds the folded letter this far off the desk.
const LIFT := 0.0032
const PARCHMENT := Color("c39c5e")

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
	# Outer panel: a tri-fold springs open a little, so it bulges ≈ 1.5 mm along the middle.
	var front := paper_material(PARCHMENT, PARCHMENT.darkened(0.05))
	front.set_shader_parameter("bow", 0.0)
	front.set_shader_parameter("curl", 0.0012)
	front.set_shader_parameter("fibre", 0.08)
	front.set_shader_parameter("edge_age", 0.16)
	front.set_shader_parameter("translucency", 0.25)
	sheet(size, front, Vector3(0, LIFT + 0.0008, 0))
	set_ink(front, ink_texture(size, R18n.pick(address_zh, address_en), 7.0, Vector2(0.12, 0.30), HORIZONTAL_ALIGNMENT_CENTER))
	# Inner layers: the two other thirds, a hair smaller, one under the other.
	var inner := paper_material(PARCHMENT.darkened(0.04), PARCHMENT.darkened(0.08))
	inner.set_shader_parameter("translucency", 0.2)
	sheet(size - Vector2(0.002, 0.002), inner, Vector3(0, LIFT + 0.0004, 0))
	# The last third folded in from the top on the back: its free edge 72 mm down.
	var flap := paper_material(PARCHMENT.darkened(0.02), PARCHMENT.darkened(0.06))
	flap.set_shader_parameter("translucency", 0.2)
	var flap_mi := sheet(Vector2(SIZE.x - 0.003, 0.072), flap, Vector3(0, LIFT, -SIZE.z * 0.5 + 0.036))
	flap_mi.rotation_degrees = Vector3(180, 0, 0)
	# The seal pins the flap: it does not flex on its own.
	flap_mi.set_meta(&"rigid", true)
	# Wax across the flap's edge, pressed with a plain round seal.
	var seal_z := -SIZE.z * 0.5 + 0.072
	part(cyl(0.012, 0.0125, 0.003, 28), toon("wax"), Vector3(0, LIFT - 0.0016, seal_z))
	part(cyl(0.0075, 0.0075, 0.0008, 6), toon("wax"), Vector3(0, LIFT - 0.0031, seal_z))

func focus_point() -> Vector3:
	return global_transform * Vector3(0, LIFT + 0.001, 0)
