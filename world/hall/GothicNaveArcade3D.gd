@tool
class_name GothicNaveArcade3D
extends GothicHallPiece3D
## Lower tier of the nave elevation, one bay: the pointed arcade arch between two piers into
## the side aisle (clear span 3.28 m, springing 3.40 on the pier capitals, crown 5.25, arch
## ring 0.35) with its spandrel wall up to the triforium stringcourse (5.60), soffit, roll
## mouldings and hood moulds on both faces. Where the aisle vault's wall rib runs below the
## arch crown a dark web closes the gap. Local origin = pier line on the floor at the bay
## start (a pier centre); the bay runs along +Z for `length`.

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the nave is toward +X (west side), -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Pier diameter: the clear span is length − pier.
@export var pier := 0.72:
	set(v): pier = v; changed()
@export var spring := ARCADE_SPRING:
	set(v): spring = v; changed()
## Intrados rise (crown = spring + rise).
@export var rise := ARCADE_RISE:
	set(v): rise = v; changed()
## Top of the spandrel (the triforium sill).
@export var top := TRIFORIUM_H:
	set(v): top = v; changed()
## Depth of the arch ring.
@export var ring := 0.35:
	set(v): ring = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	return _rect_outline(Rect2(-NAVE_WALL_HALF, 0, NAVE_WALL_HALF * 2.0, length))

func _build() -> void:
	var ix := inward
	var cz := length * 0.5
	var half := cz - pier * 0.5
	var xn := ix * NAVE_WALL_HALF  # nave face
	var xa := -xn  # aisle face
	# Wall over the piers, from the capitals to the stringcourse.
	for z: float in [pier * 0.25, length - pier * 0.25]:
		_box(self, Vector3(0, (spring + top) * 0.5, z), Vector3(NAVE_WALL_HALF * 2.0, top - spring, pier * 0.5), mat("wall"))
	var curve := arch_curve(0.0, cz, half, spring, rise, 28)
	var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	pierced_face(stone, curve, top, xa, xn)
	stone.generate_normals(); _commit_mesh(stone, mat("wall"), "ArcadeSpandrel")
	# Mouldings: [face x, offset out from the intrados, radius].
	var trim := SurfaceTool.new(); trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for m: Array in [[xn + ix * 0.01, 0.0, 0.075], [xn + ix * 0.03, ring * 0.5, 0.06], [xn + ix * 0.05, ring, 0.05],
			[xa - ix * 0.01, 0.0, 0.06], [xa - ix * 0.04, ring, 0.045]]:
		_sweep_rib(trim, _offset_curve(curve, cz, float(m[1]), float(m[0])), float(m[2]))
	trim.generate_normals(); _commit_mesh(trim, mat("rib"), "ArcadeMouldings")
	# Hood-mould stops on the nave face.
	for s: float in [-1, 1]:
		_box(self, Vector3(xn + ix * 0.05, spring + 0.06, cz + s * (half + ring)), Vector3(0.10, 0.12, 0.10), mat("rib"))
	# Dark web behind the crown where the aisle vault's wall rib stays below the arch.
	var web := SurfaceTool.new(); web.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xw := xa - ix * 0.012
	var steps := 28
	var any := false
	for i in steps:
		var za := lerpf(-half, half, float(i) / steps)
		var zb := lerpf(-half, half, float(i + 1) / steps)
		var ia := arch_y(za, half, spring, rise); var ib := arch_y(zb, half, spring, rise)
		var la := _aisle_rib(za + cz); var lb := _aisle_rib(zb + cz)
		if ia > la + 0.005 or ib > lb + 0.005:
			_yz_quad(web, xw, za + cz, zb + cz, minf(la, ia), minf(lb, ib), ia, ib)
			any = true
	if any:
		web.generate_normals(); _commit_mesh(web, mat("vault"), "AisleWebInfill")

## Height of the aisle vault's wall rib along this arcade at bay-local z.
func _aisle_rib(z: float) -> float:
	return AISLE_SPRING + AISLE_RISE * arch_shape((z - length * 0.5) / (length * 0.5))

## The arch curve pushed out radially from the arch centre by `off`, at depth x.
func _offset_curve(curve: PackedVector3Array, cz: float, off: float, x: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in curve:
		var d := Vector2(p.z - cz, p.y - spring)
		var n := d.normalized() if d.length() > 0.001 else Vector2.UP
		out.append(Vector3(x, p.y + n.y * off, p.z + n.x * off))
	return out
