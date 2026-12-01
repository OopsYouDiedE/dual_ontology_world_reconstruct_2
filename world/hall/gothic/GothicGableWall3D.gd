@tool
class_name GothicGableWall3D
extends GothicHallPiece3D
## Pointed gable (the wall face above the springing line) matching the vault profile.
## Local origin = west end of the wall line at springing height (SPRING_H); the gable runs
## along +X for `width` and rises to the vault crown. `inward` (±1) is the room side along Z.
## The wall below is GothicEndWall3D, the rose window GothicRoseWindow3D.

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
	var cx := width * 0.5
	var hx := width * 0.5
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	for i in segs:
		var nx0 := -1.0 + 2.0 * float(i) / float(segs)
		var nx1 := -1.0 + 2.0 * float(i + 1) / float(segs)
		var x0 := cx + nx0 * hx
		var x1 := cx + nx1 * hx
		var p0 := Vector3(x0, 0.0, 0.0)
		var p1 := Vector3(x1, 0.0, 0.0)
		var p2 := Vector3(x1, pointed_arch_y(nx1) + 0.12, 0.0)
		var p3 := Vector3(x0, pointed_arch_y(nx0) + 0.12, 0.0)
		if inward > 0.0:
			_add_quad(wst, p0, p3, p2, p1)
		else:
			_add_quad(wst, p1, p2, p3, p0)
	wst.generate_normals()
	_commit_mesh(wst, mat("wall"), "GableWall_" + ("North" if north else "South"))
