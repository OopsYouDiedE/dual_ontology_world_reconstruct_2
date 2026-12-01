@tool
class_name GothicPier3D
extends GothicHallPiece3D
## Clustered nave pier, 0.72 m across (base 0.86 m): base 0 → 0.45, dark marble core with four
## engaged colonnettes 0.45 → 3.10, capital 3.10 → 3.40 carrying the arcade arches and the
## aisle vault. On the nave side three wall shafts rise from the capital to the vault
## springing (8.20), banded at the triforium and clerestory stringcourses, where the
## quadripartite ribs branch. Local origin = pier centre on the floor.

## +1 = the nave is toward +X (west row), -1 = toward -X (east row).
@export var inward := 1.0:
	set(v): inward = v; changed()

const CORE_R := 0.27
const COL_R := 0.09
const BASE_H := 0.45
const CAP_H := 0.30

func plan_outline() -> PackedVector2Array: return _rect_outline(Rect2(-0.43, -0.43, 0.86, 0.86))

func _cyl(p: Vector3, r_top: float, r_bottom: float, h: float, m: String, sides := 12) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top; cm.bottom_radius = r_bottom; cm.height = h; cm.radial_segments = sides; cm.rings = 1
	mi.mesh = cm
	mi.position = p
	mi.material_override = mat(m)
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	add_child(mi)

func _build() -> void:
	var ix := inward
	var shaft_h := ARCADE_SPRING - CAP_H - BASE_H
	# Base: octagonal plinth and a moulded torus.
	_cyl(Vector3(0, 0.15, 0), 0.43, 0.43, 0.30, "plinth", 8)
	_cyl(Vector3(0, 0.375, 0), 0.38, 0.41, 0.15, "rib", 16)
	# Shaft: core and four colonnettes.
	_cyl(Vector3(0, BASE_H + shaft_h * 0.5, 0), CORE_R, CORE_R, shaft_h, "marble", 16)
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var c := Vector3(d.x, 0, d.y) * CORE_R
		_cyl(c + Vector3(0, BASE_H + shaft_h * 0.5, 0), COL_R, COL_R, shaft_h, "marble", 10)
		_cyl(c + Vector3(0, BASE_H + 0.04, 0), COL_R + 0.03, COL_R + 0.035, 0.08, "rib", 10)
	# Capital: bell and octagonal abacus.
	var cap0 := ARCADE_SPRING - CAP_H
	_cyl(Vector3(0, cap0 + 0.04, 0), 0.40, 0.38, 0.08, "rib", 16)
	_cyl(Vector3(0, cap0 + 0.14, 0), 0.45, 0.37, 0.12, "rib", 16)
	_cyl(Vector3(0, ARCADE_SPRING - 0.05, 0), 0.48, 0.48, 0.10, "rib", 8)
	# Wall shafts on the nave face, up to the vault springing.
	var x_main := ix * (NAVE_WALL_HALF + 0.08)
	var up_h := SPRING_H - ARCADE_SPRING
	var shafts := [[Vector3(x_main, 0, 0), 0.08], [Vector3(ix * (NAVE_WALL_HALF + 0.04), 0, -0.15), 0.05], [Vector3(ix * (NAVE_WALL_HALF + 0.04), 0, 0.15), 0.05]]
	for s: Array in shafts:
		var c: Vector3 = s[0]
		var r: float = s[1]
		_cyl(c + Vector3(0, ARCADE_SPRING + up_h * 0.5, 0), r, r, up_h, "rib", 10)
		for band_y: float in [TRIFORIUM_H, CLERESTORY_H]:
			_cyl(c + Vector3(0, band_y + 0.03, 0), r + 0.03, r + 0.03, 0.07, "rib", 10)
		_cyl(c + Vector3(0, SPRING_H - 0.10, 0), r + 0.07, r + 0.01, 0.14, "rib", 10)
	_box(self, Vector3(ix * (NAVE_WALL_HALF + 0.06), SPRING_H - 0.01, 0), Vector3(0.24, 0.06, 0.52), mat("rib"))
	_reserve_station(Vector3.ZERO, Vector2(0.86, 0.86), ARCADE_SPRING)
