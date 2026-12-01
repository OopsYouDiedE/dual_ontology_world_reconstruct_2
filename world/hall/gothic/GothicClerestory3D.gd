@tool
class_name GothicClerestory3D
extends GothicHallPiece3D
## Upper tier of the nave elevation, one bay (7.70 → 10.60): the clerestory wall with a triple
## lancet — centre light 0.68 × 2.90 m between two 0.56 × 2.20 m lights. The glass and its
## tracery sit at the outer face of the 0.56 m wall; inside, each light opens in a splayed
## embrasure, with shafts on the piers between them. The wall rises past the vault's wall
## rib (the vault leaves these lunettes to this piece). Also the Tyndall beam and halo.
## Local origin = pier line at the sill (top of the triforium), at the centre of the bay.

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the nave is toward +X (west side), -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Centre light: width and height (sill to crown).
@export var centre_size := Vector2(0.68, 2.90):
	set(v): centre_size = v; changed()
## Side lights: width and height.
@export var side_size := Vector2(0.56, 2.20):
	set(v): side_size = v; changed()
## Solid wall between neighbouring lights (at the glass).
@export var mullion := 0.18:
	set(v): mullion = v; changed()
## Inner splay of the embrasures (each side and over the head).
@export var splay := 0.06:
	set(v): splay = v; changed()
## Top of the wall piece (above the vault's wall rib).
@export var top := 3.45:
	set(v): top = v; changed()
## Which quarter of the lancet glass sheet this bay shows (0..3).
@export_range(0, 3) var variant := 0:
	set(v): variant = v; changed()
@export var glass_texture: Texture2D:
	set(v): glass_texture = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	return _rect_outline(Rect2(-NAVE_WALL_HALF, -length * 0.5, NAVE_WALL_HALF * 2.0 + 0.06, length))

## [centre z, half width, springing, rise] of each light at the glass.
func _lights() -> Array:
	var c := centre_size * Vector2(0.5, 1.0)
	var s := side_size * Vector2(0.5, 1.0)
	var off := c.x + mullion + s.x
	var c_rise := c.x * 1.7
	var s_rise := s.x * 1.7
	return [[-off, s.x, s.y - s_rise, s_rise], [0.0, c.x, c.y - c_rise, c_rise], [off, s.x, s.y - s_rise, s_rise]]

func _build() -> void:
	var tex := glass_texture if glass_texture else load_texture(LANCET_TEX)
	var ix := inward
	var xn := ix * NAVE_WALL_HALF
	var xa := -xn
	var xg := xa + ix * 0.08
	var hl := length * 0.5
	var lights := _lights()
	# Wall: inner face with splayed openings, embrasure reveals, outer face at the glass.
	var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_holes: Array = []
	var outer_holes: Array = []
	for l: Array in lights:
		var cz: float = l[0]; var hw: float = l[1]; var sp: float = l[2]; var ri: float = l[3]
		inner_holes.append(arch_hole(cz, hw + splay, 0.0, sp, ri + splay * 1.4))
		outer_holes.append(arch_hole(cz, hw, 0.0, sp, ri))
		reveal(stone, arch_outline(cz, hw + splay, 0.0, sp, ri + splay * 1.4, 14), xn, arch_outline(cz, hw, 0.0, sp, ri, 14), xg)
	holed_face(stone, xn, -hl, hl, 0.0, top, inner_holes)
	holed_face(stone, xa, -hl, hl, 0.0, top, outer_holes)
	stone.generate_normals(); _commit_mesh(stone, mat("wall"), "ClerestoryWall")
	# Glass, frames and leads at the outer face.
	var glass_mat := _make_stained_glass_mat(tex, Color("6c98c4"), 0.55)
	var gst := SurfaceTool.new(); gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var frames := SurfaceTool.new(); frames.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := Vector3(ix, 0, 0)
	var crown := centre_size.y
	var xgl := xg - ix * 0.01
	for li in lights.size():
		var l: Array = lights[li]
		var cz: float = l[0]; var hw: float = l[1]; var sp: float = l[2]; var ri: float = l[3]
		var curve := arch_curve(xgl, cz, hw, sp, ri, 12)
		for i in range(1, curve.size()):
			var a := curve[i - 1]; var b := curve[i]
			var u0 := (float(variant) + (float(li) + (a.z - cz + hw) / (2.0 * hw)) / 3.0) / 4.0
			var u1 := (float(variant) + (float(li) + (b.z - cz + hw) / (2.0 * hw)) / 3.0) / 4.0
			var p0 := Vector3(xgl, 0.0, a.z); var p1 := Vector3(xgl, 0.0, b.z)
			var uva := Vector2(u0, 1.0 - a.y / crown); var uvb := Vector2(u1, 1.0 - b.y / crown)
			if ix > 0.0:
				_add_uv_quad(gst, p0, p1, b, a, Vector2(u0, 1.0), Vector2(u1, 1.0), uvb, uva, normal)
			else:
				_add_uv_quad(gst, p1, p0, a, b, Vector2(u1, 1.0), Vector2(u0, 1.0), uva, uvb, normal)
		var fpath := PackedVector3Array()
		for p in arch_outline(cz, hw, 0.0, sp, ri, 12):
			fpath.append(Vector3(xg + ix * 0.02, p.y, p.x))
		_sweep_rib(frames, fpath, 0.035)
		for frac in [0.3, 0.6]:
			_box(self, Vector3(xg + ix * 0.01, sp * frac, cz), Vector3(0.02, 0.022, hw * 2.0), mat("lead"))
	_commit_mesh(gst, glass_mat, "ClerestoryGlass_%d" % variant)
	frames.generate_normals(); _commit_mesh(frames, mat("rib"), "ClerestoryFrames")
	# Shafts on the inner face between and beside the lights.
	var side: Array = lights[0]
	var shaft_h: float = float(side[2]) + 0.05
	var cen_edge := centre_size.x * 0.5 + splay
	var side_in := absf(float(side[0])) - float(side[1]) - splay
	for z: float in [-(cen_edge + side_in) * 0.5, (cen_edge + side_in) * 0.5, -(absf(float(side[0])) + float(side[1]) + splay + 0.05), absf(float(side[0])) + float(side[1]) + splay + 0.05]:
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.045; cm.bottom_radius = 0.045; cm.height = shaft_h; cm.radial_segments = 8
		shaft.mesh = cm
		shaft.position = Vector3(xn + ix * 0.03, shaft_h * 0.5, z)
		shaft.material_override = mat("rib")
		add_child(shaft)
		_box(self, Vector3(xn + ix * 0.03, shaft_h, z), Vector3(0.12, 0.06, 0.12), mat("rib"))
	var bay_u0 := float(variant) / 4.0
	var bay_u1 := float(variant + 1) / 4.0
	_build_tyndall_beam(self, Vector3(xg + ix * 0.1, crown * 0.45, 0), Vector3(ix, -0.62, 0.08).normalized(),
		0.34, 0.85, 8.0, tex, Color("6c98c4"), Vector4(bay_u0, 0.08, bay_u1, 0.92), 0.22, "ClerestoryBeam_%d" % variant)
	_build_glass_glow_quad(self, Vector3(xg + ix * 0.07, crown * 0.5, 0), Vector3(0, 0, 1) * 2.4,
		Vector3(0, 1, 0) * crown * 1.1, Vector3(ix, 0, 0),
		tex, Color("5a92e0"), Vector4(bay_u0, 0.04, bay_u1, 0.96), 0.26, 0.0, "ClerestoryHalo_%d" % variant)
