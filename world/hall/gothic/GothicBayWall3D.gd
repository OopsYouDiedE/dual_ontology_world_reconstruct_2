@tool
class_name GothicBayWall3D
extends GothicHallPiece3D
## Wall of one nave / wing bay: walnut dado with panel ribs, plinth, dado rail, the stone
## wall up to the cornice and the cornice itself. The lancet window in front of it is a
## separate piece (GothicLancetBay3D). Local origin = wall line on the floor at the bay's
## start; the bay runs along +Z for `length`.

const DADO_H := 1.38

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the interior is toward +X, -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Height of the cornice (top of the stone wall).
@export var top := LEGACY_SPRING + 0.15:
	set(v): top = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array: return _rect_outline(Rect2(-0.15, 0, 0.3, length))

func _build() -> void:
	var cz := length * 0.5
	var ix := inward
	_box(self, Vector3(0, DADO_H * 0.5, cz), Vector3(0.18, DADO_H, length), mat("wood"))
	_box(self, Vector3(ix * 0.06, 0.14, cz), Vector3(0.14, 0.28, length), mat("plinth"))
	_box(self, Vector3(ix * 0.08, DADO_H, cz), Vector3(0.24, 0.12, length), mat("rib"))
	var panel_ribs := SurfaceTool.new(); panel_ribs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var pz := (i + 0.5) * length / 5.0
		var px := ix * 0.125
		var profile := PackedVector3Array([Vector3(px, 0.24, pz - 0.31), Vector3(px, 0.94, pz - 0.31), Vector3(px, 1.09, pz - 0.21), Vector3(px, 1.25, pz), Vector3(px, 1.09, pz + 0.21), Vector3(px, 0.94, pz + 0.31), Vector3(px, 0.24, pz + 0.31)])
		_sweep_rib(panel_ribs, profile, 0.037)
	panel_ribs.generate_normals(); _commit_mesh(panel_ribs, mat("wood"), "WalnutArcade")
	_box(self, Vector3(-ix * 0.06, (DADO_H + top) * 0.5, cz), Vector3(0.12, top - DADO_H, length), mat("wall"))
	_box(self, Vector3(ix * 0.06, top, cz), Vector3(0.22, 0.16, length), mat("rib"))
