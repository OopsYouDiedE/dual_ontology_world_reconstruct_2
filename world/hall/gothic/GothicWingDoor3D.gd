@tool
class_name GothicWingDoor3D
extends GothicHallPiece3D
## The North Wing door at the head of the nave: a door that reads as a door from across the
## hall — a deep stone case standing proud of the wainscot, a pointed head, walnut boards with
## iron straps, a wrought ring knocker, and a dark 4 cm gap under the leaf where the mist comes
## through. Local origin = centre of the doorway on the floor, on the wall line; the leaf runs
## along X, `inward` (±1) is the room side along Z.

## Depth of the leaf into the room (m from the wall line): in front of the wainscot and the
## stringcourses, recessed inside the 0.42 m case.
const LEAF_Z := 0.26

@export var inward := 1.0:
	set(v): inward = v; changed()
@export var leaf_width := 1.36:
	set(v): leaf_width = v; changed()
@export var leaf_height := 2.55:
	set(v): leaf_height = v; changed()
## Gap under the leaf (m): the mist's way in.
@export var sill_gap := 0.04:
	set(v): sill_gap = v; changed()

func plan_outline() -> PackedVector2Array:
	return _rect_outline(Rect2(-leaf_width * 0.5 - 0.36, 0.0 if inward > 0.0 else -0.5, leaf_width + 0.72, 0.5))

func _build() -> void:
	var iz := inward
	var hw := leaf_width * 0.5
	var depth := 0.42
	# Deep case: jamb returns stand out of the wall past the wainscot so the opening reads.
	for sx: float in [-1.0, 1.0]:
		_box(self, Vector3(sx * (hw + 0.13), leaf_height * 0.5, iz * depth * 0.5), Vector3(0.26, leaf_height, depth), mat("rib"))
		_box(self, Vector3(sx * (hw + 0.30), leaf_height * 0.47, iz * (depth - 0.06)), Vector3(0.10, leaf_height * 0.94, 0.12), mat("rib"))
		_box(self, Vector3(sx * (hw + 0.13), 0.09, iz * depth * 0.5), Vector3(0.34, 0.18, depth + 0.06), mat("plinth"))
	# Pointed head over the case.
	var arch := SurfaceTool.new()
	arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := PackedVector3Array()
	var rise := 0.62
	for i in 21:
		var u := (i - 10.0) / 10.0
		profile.append(Vector3(u * (hw + 0.13), leaf_height + rise * pointed_arch_y(u) / CROWN_RISE, iz * depth))
	_sweep_rib(arch, profile, 0.13)
	arch.generate_normals()
	_commit_mesh(arch, mat("rib"), "WingDoorArchivolt")
	# Tympanum: the leaf sits recessed under a dark head panel. Leaf, straps and ring stand in
	# front of the end wall's wainscot and stringcourses (which reach z = 0.20), inside the case.
	_box(self, Vector3(0, leaf_height + rise * 0.42, iz * LEAF_Z), Vector3(leaf_width, rise * 0.84, 0.06), mat("wall"))
	# Leaf: vertical boards stopping sill_gap above the threshold.
	var boards := 9
	var bw := leaf_width / boards
	for i in boards:
		var px := -hw + bw * (i + 0.5)
		_box(self, Vector3(px, sill_gap + (leaf_height - sill_gap) * 0.5, iz * LEAF_Z), Vector3(bw - 0.006, leaf_height - sill_gap, 0.06), mat("wood"))
	# Iron straps and studs.
	for y: float in [0.42, 1.30, 2.18]:
		_box(self, Vector3(0, y, iz * (LEAF_Z + 0.038)), Vector3(leaf_width - 0.08, 0.07, 0.016), mat("lead"))
		for sx: float in [-0.5, -0.17, 0.17, 0.5]:
			_box(self, Vector3(sx * (leaf_width - 0.16), y, iz * (LEAF_Z + 0.05)), Vector3(0.03, 0.03, 0.02), mat("brass"))
	# Ring knocker on a back plate, right of centre at hand height.
	var ring_c := Vector3(hw * 0.42, 1.12, iz * (LEAF_Z + 0.07))
	_box(self, ring_c + Vector3(0, 0.06, -iz * 0.01), Vector3(0.12, 0.12, 0.02), mat("lead"))
	var ring := SurfaceTool.new()
	ring.begin(Mesh.PRIMITIVE_TRIANGLES)
	var loop := PackedVector3Array()
	for i in 25:
		var a := TAU * i / 24.0
		loop.append(ring_c + Vector3(cos(a) * 0.075, -0.02 + sin(a) * 0.075, iz * 0.015))
	_sweep_rib(ring, loop, 0.014)
	ring.generate_normals()
	_commit_mesh(ring, mat("lead"), "WingDoorRing")
	# Threshold stone, its lip proud of the gap so the dark line under the leaf shows.
	_box(self, Vector3(0, 0.012, iz * (LEAF_Z + 0.08)), Vector3(leaf_width + 0.3, 0.024, 0.34), mat("plinth"))
	# The gap itself: an unlit dark strip behind the leaf.
	_box(self, Vector3(0, sill_gap * 0.5 + 0.012, iz * (LEAF_Z - 0.05)), Vector3(leaf_width, sill_gap, 0.04), mat("lead"))
