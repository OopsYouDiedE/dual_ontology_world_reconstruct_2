@tool
class_name GothicVault3D
extends GothicHallPiece3D
## Quadripartite pointed vault: shell, transverse / diagonal / wall / ridge ribs, keystone
## bosses. Used for the nave (springing 8.20, crown 12.60) and the side aisles (springing
## 3.40, crown 5.10). Local origin = inner west-north corner at the springing height.
## With `side_webs` off the walls under the wall ribs are left to the wall pieces (the
## clerestory and the aisle walls pierce them for their windows).

@export var size := Vector2(8.26, 20.0):
	set(v): size = v; shape_changed()
@export_range(1, 12) var bays := 5:
	set(v): bays = v; changed()
## Springing height (structure space) — keep the node's Y here.
@export var spring := SPRING_H:
	set(v): spring = v; changed()
@export var rise := CROWN_RISE:
	set(v): rise = v; changed()
## Wall-rib crown as a share of the rise.
@export_range(0.0, 1.0) var lunette := LUNETTE:
	set(v): lunette = v; changed()
## Fill the lunettes over the side walls (off when the wall pieces carry windows there).
@export var side_webs := false:
	set(v): side_webs = v; changed()
## Distance of the ribs' feet from the side walls (the wall shafts they land on).
@export var rib_inset := PIER_INSET:
	set(v): rib_inset = v; changed()
@export var boss_material := "brass":
	set(v): boss_material = v; changed()

func shape_key() -> Array: return [size]
func _build_height() -> float: return spring
func plan_outline() -> PackedVector2Array: return _rect_outline(Rect2(Vector2.ZERO, size))

func _h(nx: float, nz: float) -> float:
	return vault_height(nx, nz, spring, rise, lunette)

func _build() -> void:
	var min_x := 0.0
	var max_x := size.x
	var min_z := 0.0
	var max_z := size.y
	var bays_z := maxi(1, bays)
	var bay_len := size.y / float(bays_z)
	var cx := (min_x + max_x) * 0.5
	var hx := (max_x - min_x) * 0.5
	var crown := spring + rise
	var k := clampf(rise / CROWN_RISE, 0.35, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_x := 20
	var segs_z := bays_z * segs_x
	var grid: Array = []
	for iz in range(segs_z + 1):
		var row: Array = []
		var wz := lerpf(min_z, max_z, float(iz) / float(segs_z))
		var nz := fmod(wz - min_z, bay_len) / bay_len * 2.0 - 1.0
		if iz == segs_z:
			nz = 1.0
		for ix in range(segs_x + 1):
			var nx := -1.0 + 2.0 * float(ix) / float(segs_x)
			row.append(Vector3(cx + nx * hx, _h(nx, nz), wz))
		grid.append(row)
	for iz in segs_z:
		for ix in segs_x:
			_add_quad(st, grid[iz][ix], grid[iz + 1][ix], grid[iz + 1][ix + 1], grid[iz][ix + 1])
	st.generate_normals()
	_commit_mesh(st, mat("vault"), "VaultShell")
	var rib_st := SurfaceTool.new()
	rib_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset := minf(rib_inset, hx * 0.5)
	for iz in range(bays_z + 1):
		var wz := min_z + float(iz) * bay_len
		var pts := PackedVector3Array()
		for ix in range(segs_x + 1):
			var nx := -1.0 + 2.0 * float(ix) / float(segs_x)
			pts.append(Vector3(cx + nx * (hx - inset), spring + rise * arch_shape(nx) - 0.04, wz))
		_sweep_rib(rib_st, pts, 0.13 * k)
		for dz: float in [-0.12, 0.12]:
			var fillet := PackedVector3Array()
			for p in pts: fillet.append(p + Vector3(0, 0.03, dz * k))
			_sweep_rib(rib_st, fillet, 0.052 * k)
	for bi in bays_z:
		var z0 := min_z + float(bi) * bay_len
		var z1 := z0 + bay_len
		for diag in 2:
			var pts := PackedVector3Array()
			for i in range(segs_x + 1):
				var frac := float(i) / float(segs_x)
				var nx := -1.0 + 2.0 * frac
				var wz := lerpf(z0 + inset, z1 - inset, frac) if diag == 0 else lerpf(z1 - inset, z0 + inset, frac)
				pts.append(Vector3(cx + nx * (hx - inset), _h(nx, nx) - 0.09 * k, wz))
			_sweep_rib(rib_st, pts, 0.085 * k)
		for x: float in [min_x, max_x]:
			var arch := PackedVector3Array()
			var web := SurfaceTool.new(); web.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(segs_x + 1):
				var u := float(i) / segs_x
				var p := Vector3(x, _h(1, 2 * u - 1), lerpf(z0, z1, u))
				if side_webs and i > 0:
					var q := arch[i - 1]
					var lo := Vector3(x, spring - 0.06, q.z)
					var hi := Vector3(x, lo.y, p.z)
					if x == max_x: _add_quad(web, q, p, hi, lo)
					else: _add_quad(web, lo, hi, p, q)
				arch.append(p)
			if side_webs:
				web.generate_normals(); _commit_mesh(web, mat("wall"), "LunetteWeb")
			for i in arch.size(): arch[i].x += 0.10 if x == min_x else -0.10
			_sweep_rib(rib_st, arch, 0.092 * k)
		var boss := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.24 * k; bm.bottom_radius = 0.18 * k; bm.height = 0.18 * k
		boss.mesh = bm
		boss.position = Vector3(cx, crown - 0.11 * k, (z0 + z1) * 0.5)
		boss.material_override = mat(boss_material)
		add_child(boss)
	for iz in range(1, bays_z):
		var knot := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.19 * k; km.height = 0.24 * k; km.radial_segments = 8; km.rings = 4
		knot.mesh = km
		knot.position = Vector3(cx, crown - 0.08 * k, min_z + float(iz) * bay_len)
		knot.material_override = mat("rib")
		add_child(knot)
	_sweep_rib(rib_st, PackedVector3Array([Vector3(cx, crown + 0.02, min_z + 0.06), Vector3(cx, crown + 0.02, max_z - 0.06)]), 0.075 * k)
	rib_st.generate_normals()
	_commit_mesh(rib_st, mat("rib"), "VaultRibs")
