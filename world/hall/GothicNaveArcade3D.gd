@tool
class_name GothicNaveArcade3D
extends GothicHallPiece3D
## Lower tier of the nave elevation, one bay: a pointed arcade arch between two jambs, with
## its spandrel wall up to the triforium sill, soffit, imposts, archivolt and hood mould.
## The arch is open: in front of a side wing it is the passage, in front of a bay wall it
## frames the aisle window. Local origin = wall line on the floor at the bay start; the bay
## runs along +Z for `length`, the arcade wall stands `inward` of the wall line.

## Arcade wall: from the wall line, its back and front faces.
const BACK := 0.10
const FRONT := 0.40

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the nave is toward +X, -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Half the clear span of the arch.
@export var half_span := 1.55:
	set(v): half_span = v; changed()
@export var spring := ARCADE_SPRING:
	set(v): spring = v; changed()
@export var rise := 1.65:
	set(v): rise = v; changed()
## Top of the spandrel wall (the triforium sill).
@export var top := 4.80:
	set(v): top = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	var x0 := minf(inward * BACK, inward * FRONT)
	return _rect_outline(Rect2(x0, 0, FRONT - BACK, length))

func _build() -> void:
	var ix := inward
	var cz := length * 0.5
	var half := minf(half_span, cz - 0.05)
	var x0 := ix * BACK
	var x1 := ix * FRONT
	var xm := (x0 + x1) * 0.5
	var depth := FRONT - BACK
	var jamb := cz - half
	for s: float in [-1, 1]:
		var jz := cz + s * (half + jamb * 0.5)
		_box(self, Vector3(xm, top * 0.5, jz), Vector3(depth, top, jamb), mat("wall"))
		_box(self, Vector3(xm + ix * 0.02, 0.15, jz), Vector3(depth + 0.06, 0.30, jamb + 0.04), mat("plinth"))
		var edge := cz + s * half
		_box(self, Vector3(xm + ix * 0.03, spring - 0.07, edge + s * 0.06), Vector3(depth + 0.08, 0.14, 0.26), mat("rib"))
		_box(self, Vector3(xm + ix * 0.02, spring - 0.17, edge + s * 0.05), Vector3(depth + 0.03, 0.07, 0.20), mat("rib"))
		_reserve_station(Vector3(xm, 0, jz), Vector2(depth, jamb), top)
	var curve := arch_curve(0.0, cz, half, spring, rise, 24)
	var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	pierced_face(stone, curve, top, x0, x1)
	stone.generate_normals(); _commit_mesh(stone, mat("wall"), "ArcadeSpandrel")
	var trim := SurfaceTool.new(); trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Array in [[x1, 0.0, 0.10], [x0 + ix * 0.04, 0.0, 0.06], [x1 + ix * 0.04, 0.13, 0.055]]:
		var path := PackedVector3Array()
		for p in curve:
			var outward := Vector3(0, p.y - spring, p.z - cz).normalized() if k[1] > 0.0 else Vector3.ZERO
			path.append(Vector3(k[0], p.y, p.z) + outward * float(k[1]))
		_sweep_rib(trim, path, k[2])
	# Hood-mould stops above the imposts.
	for s: float in [-1, 1]:
		_box(self, Vector3(x1 + ix * 0.04, spring + 0.05, cz + s * (half + 0.13)), Vector3(0.10, 0.12, 0.10), mat("rib"))
	trim.generate_normals(); _commit_mesh(trim, mat("rib"), "Archivolt")
