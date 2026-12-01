@tool
class_name GothicPortal3D
extends GothicHallPiece3D
## Departure portal set into a nave end wall: two stone jambs, a pointed archivolt, walnut
## door boards and brass straps. Local origin = centre of the doorway on the floor, on the
## wall line; the door runs along X, `inward` (±1) is the room side along Z.

@export var inward := 1.0:
	set(v): inward = v; changed()

func plan_outline() -> PackedVector2Array: return _rect_outline(Rect2(-0.74, -0.1 if inward > 0.0 else -0.2, 1.48, 0.3))

func _build() -> void:
	var iz := inward
	_box(self, Vector3(-0.64, 1.25, iz * 0.12), Vector3(0.18, 2.50, 0.24), mat("rib"))
	_box(self, Vector3(0.64, 1.25, iz * 0.12), Vector3(0.18, 2.50, 0.24), mat("rib"))
	var arch := SurfaceTool.new()
	arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := PackedVector3Array()
	for i in 17:
		var u := (i - 8.0) / 8.0
		profile.append(Vector3(u * 0.64, 2.48 + 0.55 * sqrt(1.0 - absf(u)), iz * 0.17))
	_sweep_rib(arch, profile, 0.085)
	arch.generate_normals()
	_commit_mesh(arch, mat("rib"), "PortalArchivolt")
	for i in 16:
		var board_h := minf(profile[i].y, profile[i + 1].y)
		var px := (profile[i].x + profile[i + 1].x) * 0.5
		_box(self, Vector3(px, board_h * 0.5, iz * 0.205), Vector3(0.079, board_h, 0.055), mat("wood"))
	for dx: float in [-0.31, 0.31]:
		for y: float in [0.46, 1.88]:
			_box(self, Vector3(dx, y, iz * 0.25), Vector3(0.54, 0.072, 0.055), mat("brass"))
	_box(self, Vector3(0, 1.42, iz * 0.25), Vector3(0.045, 2.84, 0.055), mat("brass"))
