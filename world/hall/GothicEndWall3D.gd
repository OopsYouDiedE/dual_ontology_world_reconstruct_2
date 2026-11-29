@tool
class_name GothicEndWall3D
extends GothicHallPiece3D
## Nave end wall below the gable: plain wall up to the springing line, walnut wainscot,
## two stringcourses and optional departure portals. Local origin = west end of the wall
## line on the floor; runs along +X for `width`; `inward` (±1) is the room side along Z.

@export var width := 10.0:
	set(v): width = v; shape_changed()
@export var inward := 1.0:
	set(v): inward = v; changed()
## North (naming only); false = south.
@export var north := true:
	set(v): north = v; changed()
@export var portals := true:
	set(v): portals = v; changed()
## Distance of each portal from the wall ends.
@export var portal_inset := 1.5:
	set(v): portal_inset = v; changed()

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
	if portals:
		for gate_x in [min_x + portal_inset, max_x - portal_inset]:
			_box(self, Vector3(gate_x - 0.64, 1.25, wz + inward_z * 0.12), Vector3(0.18, 2.50, 0.24), mat("rib"))
			_box(self, Vector3(gate_x + 0.64, 1.25, wz + inward_z * 0.12), Vector3(0.18, 2.50, 0.24), mat("rib"))
			var arch := SurfaceTool.new()
			arch.begin(Mesh.PRIMITIVE_TRIANGLES)
			var profile := PackedVector3Array()
			for i in 17:
				var u := (i - 8.0) / 8.0
				profile.append(Vector3(gate_x + u * 0.64, 2.48 + 0.55 * sqrt(1.0 - absf(u)), wz + inward_z * 0.17))
			_sweep_rib(arch, profile, 0.085)
			arch.generate_normals()
			_commit_mesh(arch, mat("rib"), "PortalArchivolt")
			for i in 16:
				var height := minf(profile[i].y, profile[i + 1].y)
				var px := (profile[i].x + profile[i + 1].x) * 0.5
				_box(self, Vector3(px, height * 0.5, wz + inward_z * 0.205), Vector3(0.079, height, 0.055), mat("wood"))
			for dx: float in [-0.31, 0.31]:
				for h: float in [0.46, 1.88]:
					_box(self, Vector3(gate_x + dx, h, wz + inward_z * 0.25), Vector3(0.54, 0.072, 0.055), mat("brass"))
			_box(self, Vector3(gate_x, 1.42, wz + inward_z * 0.25), Vector3(0.045, 2.84, 0.055), mat("brass"))
