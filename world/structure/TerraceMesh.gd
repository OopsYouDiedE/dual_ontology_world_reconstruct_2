@tool
extends RefCounted
## One indexed surface for a neighbourhood of static terraces. Per-face UVs
## are measured in window bays/storeys; UV2 holds the finish and house seed.
const WALL_COLORS := [Color("ac654d"), Color("dbb987"), Color("8c6660"), Color("aec2b7")]
const TILE_COLORS := [Color("355d65"), Color("3b455c"), Color("65435a"), Color("346063")]
var surface := SurfaceTool.new()
var houses := 0

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, finish: int, tint: Color) -> void:
	var cross := (d - a).cross(b - a)
	if cross.length_squared() < 1e-8:
		return
	var n := cross.normalized()
	var bays := maxf(1, roundf(a.distance_to(b) / 2.15))
	var rows := maxf(1, roundf(a.distance_to(d) / 3.1))
	var uv0 := Vector2.ZERO
	var uv1 := Vector2(bays, 0)
	var uv2 := Vector2(bays, rows)
	var uv3 := Vector2(0, rows)
	surface.set_normal(n); surface.set_color(tint); surface.set_uv2(Vector2(finish, houses))
	surface.set_uv(uv0); surface.add_vertex(a)
	surface.set_uv(uv1); surface.add_vertex(b)
	surface.set_uv(uv2); surface.add_vertex(c)
	surface.set_uv(uv0); surface.add_vertex(a)
	surface.set_uv(uv2); surface.add_vertex(c)
	surface.set_uv(uv3); surface.add_vertex(d)


func _ring(center: Vector3, size: Vector2) -> PackedVector3Array:
	var x := Vector3.RIGHT * size.x * 0.5
	var z := Vector3.BACK * size.y * 0.5
	return PackedVector3Array([center-x-z,center+x-z,center+x+z,center-x+z])


func volume(base: Vector3, size: Vector2, height: float, finish: int, tint: Color, taper := Vector2.ONE) -> void:
	if size.x <= 0.0 or size.y <= 0.0 or height <= 0.0:
		return
	var low := _ring(base,size)
	var high := _ring(base + Vector3.UP * height,size * taper)
	for i in 4:
		var j := (i+1)%4
		_quad(low[i],low[j],high[j],high[i],finish,tint)
	_quad(high[0],high[1],high[2],high[3],2,tint)


func house(base: Vector3, footprint: Vector2, floors: int, style: int) -> void:
	if footprint.x <= 0.0 or footprint.y <= 0.0:
		return
	houses += 1
	floors = maxi(1, floors)
	style = clampi(style, 0, 3)
	var wall: Color = WALL_COLORS[style]
	var tile: Color = TILE_COLORS[style]
	var eave := base + Vector3.UP * (floors * 3.1)
	volume(base, footprint, floors * 3.1, 1, wall)
	volume(eave, footprint + Vector2.ONE*0.75, 0.28, 2, Color("d7be96"))
	var roof := eave + Vector3.UP*0.28
	var pitch := Vector2(0.72,0.08) if footprint.x > footprint.y else Vector2(0.08,0.72)
	if style == 0:
		pitch = Vector2(0.76,0.72)
	volume(roof, footprint + Vector2.ONE*0.96, 1.95, 2, tile, pitch)
	if style == 0 or style == 2:
		volume(roof + Vector3(footprint.x * 0.22,0,0),Vector2(0.85,1.16),3.2,0,wall)
	if floors >= 5:
		volume(eave - Vector3.UP*6.35, footprint + Vector2.ONE*0.42, 0.21, 2, tile)


func mesh() -> ArrayMesh:
	surface.index()
	return surface.commit()
