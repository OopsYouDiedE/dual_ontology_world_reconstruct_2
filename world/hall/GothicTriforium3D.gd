@tool
class_name GothicTriforium3D
extends GothicHallPiece3D
## Middle tier of the nave elevation, one bay (5.60 → 7.70): a 1.80 m blind triforium under a
## 0.30 m stringcourse. Two pointed groups per bay, each over a pair of small arches on
## slender shafts with a pierced quatrefoil in its tympanum. Behind the openings: the dark
## roof space of the aisle's lean-to roof and its purlins. Local origin = pier line at the
## sill (the arcade's stringcourse), at the centre of the bay; the bay spans `length` along Z.

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the nave is toward +X (west side), -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Pier diameter (the wall shafts stand in front of it).
@export var pier := 0.72:
	set(v): pier = v; changed()
## Clear height of the arcading.
@export var height := 1.80:
	set(v): height = v; changed()
## Stringcourse on top.
@export var cornice := 0.30:
	set(v): cornice = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	return _rect_outline(Rect2(-NAVE_WALL_HALF, -length * 0.5, NAVE_WALL_HALF * 2.0 + 0.08, length))

func _build() -> void:
	var ix := inward
	var h := height
	var k := h / 1.80
	var half := length * 0.5 - pier * 0.5
	var xn := ix * NAVE_WALL_HALF
	var xa := -xn
	var gap := 0.08  # half the solid between the two groups
	var g_half := (half - gap) * 0.5
	var g_c := gap + g_half
	var g_spring := 0.95 * k
	var g_rise := 0.75 * k
	var l_half := g_half * 0.5 - 0.02
	var l_off := g_half * 0.5
	var l_spring := 0.85 * k
	var l_rise := 0.45 * k
	var q_y := 1.45 * k
	var q_r := 0.17 * k
	# Stringcourses.
	_box(self, Vector3(ix * 0.04, 0.06, 0), Vector3(NAVE_WALL_HALF * 2.0 + 0.08, 0.12, length), mat("rib"))
	_box(self, Vector3(ix * 0.03, h + cornice * 0.5, 0), Vector3(NAVE_WALL_HALF * 2.0 + 0.06, cornice, length), mat("rib"))
	_box(self, Vector3(ix * 0.06, h + cornice - 0.05, 0), Vector3(NAVE_WALL_HALF * 2.0 + 0.12, 0.10, length), mat("rib"))
	# Roof space behind: dark back and the lean-to roof's purlins.
	_box(self, Vector3(xa + ix * 0.03, h * 0.5, 0), Vector3(0.06, h, length), mat("vault"))
	for y: float in [0.45 * k, 1.05 * k, 1.55 * k]:
		_box(self, Vector3(xa + ix * 0.09, y, 0), Vector3(0.07, 0.12, length), mat("wood"))
	# Wall: over the piers, between the groups, and above / around each group's arch.
	var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1, 1]:
		_box(self, Vector3(0, h * 0.5, s * (length * 0.5 - pier * 0.25)), Vector3(NAVE_WALL_HALF * 2.0, h, pier * 0.5), mat("wall"))
		var gc := s * g_c
		pierced_face(stone, arch_curve(0.0, gc, g_half, g_spring, g_rise, 20), h, xa + ix * 0.06, xn)
		# Tympanum plate above the two small arches, set back from the tracery.
		var xt := xn - ix * 0.06
		var steps := 24
		for i in steps:
			var za := lerpf(-g_half, g_half, float(i) / steps)
			var zb := lerpf(-g_half, g_half, float(i + 1) / steps)
			_yz_quad(stone, xt, gc + za, gc + zb, _pair_y(za, l_off, l_half, l_spring, l_rise), _pair_y(zb, l_off, l_half, l_spring, l_rise),
				arch_y(za, g_half, g_spring, g_rise), arch_y(zb, g_half, g_spring, g_rise))
	_box(self, Vector3(ix * 0.03, h * 0.5, 0), Vector3(NAVE_WALL_HALF * 2.0 - 0.06, h, gap * 2.0), mat("wall"))
	stone.generate_normals(); _commit_mesh(stone, mat("wall"), "TriforiumWall")
	# Tracery: group arches, small arches, quatrefoils; shafts under every foot.
	var xr := xn + ix * 0.02
	var tracery := SurfaceTool.new(); tracery.begin(Mesh.PRIMITIVE_TRIANGLES)
	var holes := SurfaceTool.new(); holes.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shaft_z: Array = []
	for s: float in [-1, 1]:
		var gc := s * g_c
		_sweep_rib(tracery, arch_curve(xr, gc, g_half, g_spring, g_rise, 20), 0.045 * k)
		for t: float in [-1, 1]:
			_sweep_rib(tracery, arch_curve(xr, gc + t * l_off, l_half, l_spring, l_rise, 12), 0.03 * k)
		_quatrefoil(tracery, Vector2(gc, q_y), q_r, xr)
		var disc := yz_ring(xn - ix * 0.05, Vector2(gc, q_y), q_r * 0.92)
		var c := Vector3(xn - ix * 0.05, q_y, gc)
		for i in range(1, disc.size()):
			_add_quad(holes, c, disc[i - 1], disc[i], c); _add_quad(holes, c, disc[i], disc[i - 1], c)
		shaft_z.append_array([gc - g_half + 0.03, gc, gc + g_half - 0.03])
	tracery.generate_normals(); _commit_mesh(tracery, mat("rib"), "TriforiumTracery")
	holes.generate_normals(); _commit_mesh(holes, mat("lead"), "TriforiumQuatrefoils")
	for z in shaft_z:
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var sh := l_spring - 0.14
		cm.top_radius = 0.035; cm.bottom_radius = 0.035; cm.height = sh; cm.radial_segments = 8
		shaft.mesh = cm
		shaft.position = Vector3(xr, 0.12 + sh * 0.5, z)
		shaft.material_override = mat("rib")
		add_child(shaft)
		_box(self, Vector3(xr, l_spring - 0.03, z), Vector3(0.11, 0.06, 0.11), mat("rib"))
		_box(self, Vector3(xr, 0.14, z), Vector3(0.10, 0.04, 0.10), mat("rib"))

## Top of the small-arch pair inside a group at group-local z.
func _pair_y(z: float, off: float, half: float, spring: float, rise: float) -> float:
	var c := -off if z < 0.0 else off
	return arch_y(clampf(z - c, -half, half), half, spring, rise)

## Quatrefoil: outer ring and four lobes.
func _quatrefoil(st: SurfaceTool, c: Vector2, r: float, x: float) -> void:
	_sweep_rib(st, yz_ring(x, c, r), r * 0.15)
	var lr := r * 0.46
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		_sweep_rib(st, yz_ring(x, c + Vector2(cos(a), sin(a)) * (r - lr), lr, 16), r * 0.09)
