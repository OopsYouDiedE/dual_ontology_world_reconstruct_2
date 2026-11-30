@tool
class_name GothicTriforium3D
extends GothicHallPiece3D
## Middle tier of the nave elevation, one bay: a blind triforium. Sill stringcourse and top
## cornice; between them a containing pointed arch over two sub-arches, each over two
## lancets on slender shafts, with a large foiled roundel between the sub-arches and a small
## one in each sub-arch's tympanum, all in front of a dark recess. Local origin = wall line
## at the sill height, at the centre of the bay; the bay spans `length` along Z.

const BACK := 0.10
const FRONT := 0.40

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the nave is toward +X, -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Half the clear width between the jambs (match the arcade below).
@export var half_span := 1.55:
	set(v): half_span = v; changed()
## Sill to cornice.
@export var height := 1.40:
	set(v): height = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	var x0 := minf(inward * BACK, inward * (FRONT + 0.07))
	return _rect_outline(Rect2(x0, -length * 0.5, FRONT + 0.07 - BACK, length))

func _build() -> void:
	var ix := inward
	var h := height
	var hl := length * 0.5
	var half := minf(half_span, hl - 0.05)
	var x0 := ix * BACK
	var x1 := ix * FRONT
	var xm := (x0 + x1) * 0.5
	var depth := FRONT - BACK
	var jamb := hl - half
	# Proportions scale with the height (designed at 1.40 m).
	var k := h / 1.40
	var c_spring := 0.45 * k
	var c_rise := 0.88 * k
	var s_half := half * 0.5
	var s_spring := c_spring
	var s_rise := 0.42 * k
	var l_half := s_half * 0.5
	var l_spring := 0.38 * k
	var l_rise := 0.30 * k
	# Frame: stringcourse, cornice, recess, jambs.
	_box(self, Vector3(ix * (FRONT - 0.04), 0.0, 0), Vector3(0.22, 0.12, length), mat("rib"))
	_box(self, Vector3(ix * (FRONT - 0.07), h, 0), Vector3(0.26, 0.10, length), mat("rib"))
	_box(self, Vector3(ix * (BACK + 0.03), h * 0.5, 0), Vector3(0.06, h, length), mat("vault"))
	for s: float in [-1, 1]:
		_box(self, Vector3(xm, h * 0.5, s * (half + jamb * 0.5)), Vector3(depth, h, jamb), mat("wall"))
	# Solid wall above the containing arch.
	var c_curve := arch_curve(0.0, 0.0, half, c_spring, c_rise, 24)
	var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	pierced_face(stone, c_curve, h - 0.05, x0 + ix * 0.06, x1)
	# Tympana: inside the containing arch above the sub-arches, inside each sub-arch above
	# its lancets (a thin plate set back from the tracery).
	var xt := ix * (FRONT - 0.06)
	var steps := 32
	for i in steps:
		var za := lerpf(-half, half, float(i) / steps)
		var zb := lerpf(-half, half, float(i + 1) / steps)
		for band: Array in [[_sub_y(za, half, s_spring, s_rise), arch_y(za, half, c_spring, c_rise), _sub_y(zb, half, s_spring, s_rise), arch_y(zb, half, c_spring, c_rise)],
				[_lancet_y(za, half, l_spring, l_rise), _sub_y(za, half, s_spring, s_rise), _lancet_y(zb, half, l_spring, l_rise), _sub_y(zb, half, s_spring, s_rise)]]:
			var a0 := Vector3(xt, band[0], za); var a1 := Vector3(xt, band[1], za)
			var b0 := Vector3(xt, band[2], zb); var b1 := Vector3(xt, band[3], zb)
			_add_quad(stone, a0, b0, b1, a1); _add_quad(stone, a1, b1, b0, a0)
	stone.generate_normals(); _commit_mesh(stone, mat("wall"), "TriforiumWall")
	# Tracery: containing arch, sub-arches, lancets, roundels.
	var xr := ix * (FRONT + 0.02)
	var tracery := SurfaceTool.new(); tracery.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sweep_rib(tracery, arch_curve(xr, 0.0, half, c_spring, c_rise, 24), 0.05 * k)
	for s: float in [-1, 1]:
		var sc := s * s_half
		_sweep_rib(tracery, arch_curve(xr, sc, s_half, s_spring, s_rise, 16), 0.035 * k)
		for t: float in [-1, 1]:
			_sweep_rib(tracery, arch_curve(xr, sc + t * l_half, l_half, l_spring, l_rise, 12), 0.025 * k)
		_foil(tracery, Vector2(sc, 0.70 * k), 0.085 * k, 3, xr)
	_foil(tracery, Vector2(0, 0.95 * k), 0.20 * k, 4, xr)
	tracery.generate_normals(); _commit_mesh(tracery, mat("rib"), "TriforiumTracery")
	# Roundel openings (dark discs behind the foils).
	var holes := SurfaceTool.new(); holes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for hole: Array in [[Vector2(0, 0.95 * k), 0.20 * k], [Vector2(-s_half, 0.70 * k), 0.085 * k], [Vector2(s_half, 0.70 * k), 0.085 * k]]:
		var ring := yz_ring(xt + ix * 0.01, hole[0], hole[1])
		var c := Vector3(xt + ix * 0.01, hole[0].y, hole[0].x)
		for i in range(1, ring.size()):
			_add_quad(holes, c, ring[i - 1], ring[i], c); _add_quad(holes, c, ring[i], ring[i - 1], c)
	holes.generate_normals(); _commit_mesh(holes, mat("vault"), "TriforiumRoundels")
	# Shafts with small capitals and bases under every arch foot.
	for i in 5:
		var z := -half + float(i) * l_half * 2.0
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035 * k; cm.bottom_radius = 0.035 * k; cm.height = l_spring - 0.08; cm.radial_segments = 8
		shaft.mesh = cm
		shaft.position = Vector3(xr, 0.06 + (l_spring - 0.08) * 0.5, z)
		shaft.material_override = mat("rib")
		add_child(shaft)
		_box(self, Vector3(xr, l_spring - 0.02, z), Vector3(0.10, 0.05, 0.10) * k, mat("rib"))
		_box(self, Vector3(xr, 0.08, z), Vector3(0.09, 0.04, 0.09) * k, mat("rib"))

## Top of the lancet tracery at z (the lancet that covers it).
func _lancet_y(z: float, half: float, spring: float, rise: float) -> float:
	var l_half := half * 0.25
	var c := (floorf((z + half) / (l_half * 2.0)) + 0.5) * l_half * 2.0 - half
	c = clampf(c, -half + l_half, half - l_half)
	return arch_y(z - c, l_half, spring, rise)

## Top of the sub-arch at z.
func _sub_y(z: float, half: float, spring: float, rise: float) -> float:
	var s_half := half * 0.5
	var c := -s_half if z < 0.0 else s_half
	return arch_y(z - c, s_half, spring, rise)

## Foiled roundel: an outer ring with `lobes` small rings inside it.
func _foil(st: SurfaceTool, c: Vector2, r: float, lobes: int, x: float) -> void:
	_sweep_rib(st, yz_ring(x, c, r), r * 0.16)
	var lr := r * (0.46 if lobes == 4 else 0.50)
	for i in lobes:
		var a := TAU * float(i) / float(lobes) + PI * 0.5
		_sweep_rib(st, yz_ring(x, c + Vector2(cos(a), sin(a)) * (r - lr), lr, 16), r * 0.09)
