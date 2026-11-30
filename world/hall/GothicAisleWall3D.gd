@tool
class_name GothicAisleWall3D
extends GothicHallPiece3D
## Outer wall of a side aisle, one bay: 0.85 m thick, walnut wainscot to 1.40 m, wall rising past
## the aisle vault's wall rib. Per bay `opening` is
##   0 a window — a deep splayed embrasure; at the outer face a 0.20 m skin pierced for the two
##     lights (the glass and tracery are the GothicLancetBay3D placed there, sill 1.50 → 4.30);
##   1 an arched door (1.8 m) to the gallery beyond;
##   2 plain wall.
## Wall responds carry the aisle vault's ribs at the bay ends. Local origin = the wall's inner
## face on the floor at the bay start; the bay runs along +Z, the aisle is `inward` (±X).

enum Opening { WINDOW, DOOR, BLIND }

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the aisle is toward +X (west wall), -1 = toward -X (east wall).
@export var inward := 1.0:
	set(v): inward = v; changed()
@export var opening: Opening = Opening.WINDOW:
	set(v): opening = v; changed()
@export var thickness := AISLE_WALL:
	set(v): thickness = v; changed()
@export var top := 5.30:
	set(v): top = v; changed()
@export var wainscot := 1.40:
	set(v): wainscot = v; changed()
@export_group("Window")
## Must match the GothicLancetBay3D in the opening (its length / height, sill above floor).
@export var window_length := 2.25:
	set(v): window_length = v; changed()
@export var window_height := 2.80:
	set(v): window_height = v; changed()
@export var window_sill := 1.50:
	set(v): window_sill = v; changed()
## Outer skin that holds the glass.
@export var skin := 0.20:
	set(v): skin = v; changed()
@export_group("Door")
@export var door_width := 1.80:
	set(v): door_width = v; changed()
@export var door_spring := 2.40:
	set(v): door_spring = v; changed()
@export_group("")
## Also put a respond at the far end (the last bay of a run).
@export var end_respond := false:
	set(v): end_respond = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	return _rect_outline(Rect2(minf(0.0, -inward * thickness), 0, thickness, length))

func _build() -> void:
	var ix := inward
	var cz := length * 0.5
	var xi := 0.0
	var xo := -ix * thickness
	var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim := SurfaceTool.new(); trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gap := Vector2(INF, -INF)  # wainscot gap (door)
	match opening:
		Opening.WINDOW:
			var xs := -ix * (thickness - skin)
			var e_sill := window_sill - 0.08
			var e_spring := window_sill + window_height * 0.64
			var e_crown := window_sill + window_height + 0.50
			var o_half := window_length * 0.40
			var i_half := o_half + 0.20
			var inner := arch_outline(cz, i_half, e_sill, e_spring, e_crown + 0.15 - e_spring, 18)
			var outer := arch_outline(cz, o_half, window_sill, e_spring, e_crown - e_spring, 18)
			holed_face(stone, xi, 0.0, length, 0.0, top, [arch_hole(cz, i_half, e_sill, e_spring, e_crown + 0.15 - e_spring)])
			reveal(stone, inner, xi, outer, xs)
			var lights := _shifted_lights(cz, window_sill)
			holed_face(stone, xs, cz - o_half, cz + o_half, window_sill, e_crown + 0.2, lights)
			holed_face(stone, xo, 0.0, length, 0.0, top, lights)
			_sweep_rib(trim, _at(inner, xi + ix * 0.03), 0.05)
		Opening.DOOR:
			var half := door_width * 0.5
			var rise := half * 1.05
			var hole := arch_hole(cz, half, 0.0, door_spring, rise)
			holed_face(stone, xi, 0.0, length, 0.0, top, [hole])
			holed_face(stone, xo, 0.0, length, 0.0, top, [hole])
			var outline := arch_outline(cz, half, 0.0, door_spring, rise, 18)
			reveal(stone, outline, xi, outline, xo, false)
			for x: float in [xi + ix * 0.03, xo - ix * 0.03]:
				_sweep_rib(trim, _at(outline, x), 0.055)
			gap = Vector2(cz - half - 0.02, cz + half + 0.02)
			_box(self, Vector3((xi + xo) * 0.5, 0.01, cz), Vector3(thickness, 0.02, door_width), mat("plinth"))
		_:
			holed_face(stone, xi, 0.0, length, 0.0, top, [])
			holed_face(stone, xo, 0.0, length, 0.0, top, [])
	stone.generate_normals(); _commit_mesh(stone, mat("wall"), "AisleWall")
	# Wainscot with panel ribs, plinth and dado rail (split around a door).
	var wood_ribs := SurfaceTool.new(); wood_ribs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for run: Vector2 in _runs(gap):
		var l := run.y - run.x
		if l < 0.05:
			continue
		var mz := (run.x + run.y) * 0.5
		_box(self, Vector3(ix * 0.05, wainscot * 0.5, mz), Vector3(0.10, wainscot, l), mat("wood"))
		_box(self, Vector3(ix * 0.07, 0.14, mz), Vector3(0.14, 0.28, l), mat("plinth"))
		_box(self, Vector3(ix * 0.08, wainscot, mz), Vector3(0.18, 0.10, l), mat("rib"))
		var n := maxi(1, roundi(l / 0.8))
		for i in n:
			var pz := run.x + (i + 0.5) * l / n
			var w := minf(0.31, l / n * 0.38)
			var px := ix * 0.105
			_sweep_rib(wood_ribs, PackedVector3Array([Vector3(px, 0.32, pz - w), Vector3(px, wainscot - 0.40, pz - w), Vector3(px, wainscot - 0.27, pz - w * 0.68),
				Vector3(px, wainscot - 0.14, pz), Vector3(px, wainscot - 0.27, pz + w * 0.68), Vector3(px, wainscot - 0.40, pz + w), Vector3(px, 0.32, pz + w)]), 0.03)
	wood_ribs.generate_normals(); _commit_mesh(wood_ribs, mat("wood"), "WainscotPanels")
	# Responds for the aisle vault's ribs.
	var ends: Array[float] = [0.0]
	if end_respond:
		ends.append(length)
	for z in ends:
		var r := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.11; cm.bottom_radius = 0.11; cm.height = AISLE_SPRING - wainscot; cm.radial_segments = 10
		r.mesh = cm
		r.position = Vector3(ix * 0.08, (wainscot + AISLE_SPRING) * 0.5, z)
		r.material_override = mat("rib")
		add_child(r)
		_box(self, Vector3(ix * 0.10, AISLE_SPRING - 0.08, z), Vector3(0.24, 0.16, 0.34), mat("rib"))
	trim.generate_normals(); _commit_mesh(trim, mat("rib"), "OpeningMouldings")

## Lancet lights of the window as holes, in bay space.
func _shifted_lights(cz: float, sill: float) -> Array:
	var out: Array = []
	for h: Dictionary in GothicLancetBay3D.light_holes(window_length, window_height):
		var f: Callable = h.top
		out.append({"z0": cz + float(h.z0), "z1": cz + float(h.z1), "bottom": sill + float(h.bottom),
			"top": func(z: float) -> float: return sill + float(f.call(z - cz))})
	return out

## Wainscot runs along the bay, leaving out `gap`.
func _runs(gap: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if gap.x > gap.y:
		out.append(Vector2(0, length))
	else:
		out.append(Vector2(0, gap.x)); out.append(Vector2(gap.y, length))
	return out

## Outline (z, y) as a 3D path at depth x.
func _at(outline: PackedVector2Array, x: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in outline:
		out.append(Vector3(x, p.y, p.x))
	return out
