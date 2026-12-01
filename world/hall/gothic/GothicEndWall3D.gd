@tool
class_name GothicEndWall3D
extends GothicHallPiece3D
## Nave end wall below the gable: plain wall up to the springing line, walnut wainscot and
## two stringcourses. Portals (GothicPortal3D), the gable above (GothicGableWall3D) and the
## rose window (GothicRoseWindow3D) are separate pieces. Local origin = west end of the
## wall line on the floor; runs along +X for `width`; `inward` (±1) is the room side along Z.

@export var width := 10.0:
	set(v): width = v; shape_changed()
@export var inward := 1.0:
	set(v): inward = v; changed()
## North (naming only); false = south.
@export var north := true:
	set(v): north = v; changed()

func shape_key() -> Array: return [width]
func plan_outline() -> PackedVector2Array: return _rect_outline(Rect2(0, -0.1, width, 0.3))

func _build() -> void:
	var min_x := 0.0
	var max_x := width
	var wz := 0.0
	var inward_z := inward
	var cx := width * 0.5
	var span_x := width
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p0 := Vector3(min_x, 0.0, wz)
	var p1 := Vector3(max_x, 0.0, wz)
	var p2 := Vector3(max_x, SPRING_H, wz)
	var p3 := Vector3(min_x, SPRING_H, wz)
	if inward_z > 0.0:
		_add_quad(wst, p0, p3, p2, p1)
	else:
		_add_quad(wst, p1, p2, p3, p0)
	wst.generate_normals()
	_commit_mesh(wst, mat("wall"), "EndWall_" + ("North" if north else "South"))
	_box(self, Vector3(cx, 0.69, wz + inward_z * 0.06), Vector3(span_x, 1.38, 0.12), mat("wood"))
	_box(self, Vector3(cx, 1.40, wz + inward_z * 0.09), Vector3(span_x, 0.12, 0.18), mat("rib"))
	_box(self, Vector3(cx, 2.68, wz + inward_z * 0.09), Vector3(span_x, 0.14, 0.22), mat("rib"))
