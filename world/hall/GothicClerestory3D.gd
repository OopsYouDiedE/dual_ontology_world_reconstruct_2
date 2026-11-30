@tool
class_name GothicClerestory3D
extends GothicHallPiece3D
## Upper tier of the nave elevation, one bay: a triple lancet clerestory in the vault's
## lunette — a tall centre light between two shorter ones, with frames, leads, shafts, the
## sill ledge over the triforium, a Tyndall beam and halo. Local origin = wall line at the
## sill height, at the centre of the bay; the bay spans `length` along Z.

@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the nave is toward +X, -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Sill to the crown of the centre light (side lights scale with it).
@export var height := 2.10:
	set(v): height = v; changed()
## Which quarter of the lancet glass sheet this bay shows (0..3).
@export_range(0, 3) var variant := 0:
	set(v): variant = v; changed()
@export var glass_texture: Texture2D:
	set(v): glass_texture = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	var x0 := minf(inward * -0.05, inward * 0.35)
	return _rect_outline(Rect2(x0, -length * 0.5, 0.40, length))

func _build() -> void:
	var tex := glass_texture if glass_texture else load_texture(LANCET_TEX)
	var ix := inward
	var k := height / 2.10
	# [centre z, half width, springing, crown]
	var lights: Array = [[-0.82, 0.25, 0.90 * k, 1.55 * k], [0.0, 0.30, 1.05 * k, height], [0.82, 0.25, 0.90 * k, 1.55 * k]]
	_box(self, Vector3(ix * 0.15, -0.02, 0), Vector3(0.40, 0.08, length), mat("rib"))
	var glass_mat := _make_stained_glass_mat(tex, Color("6c98c4"), 0.55)
	var frames := SurfaceTool.new(); frames.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gst := SurfaceTool.new(); gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := Vector3(ix, 0, 0)
	var xg := ix * 0.01
	for li in lights.size():
		var l: Array = lights[li]
		var cz: float = l[0]; var hw: float = l[1]; var sp: float = l[2]; var top: float = l[3]
		var curve := arch_curve(xg, cz, hw, sp, top - sp, 12)
		for i in range(1, curve.size()):
			var a := curve[i - 1]; var b := curve[i]
			var u0 := (float(variant) + (float(li) + (a.z - cz + hw) / (2.0 * hw)) / 3.0) / 4.0
			var u1 := (float(variant) + (float(li) + (b.z - cz + hw) / (2.0 * hw)) / 3.0) / 4.0
			var p0 := Vector3(xg, 0.04, a.z); var p1 := Vector3(xg, 0.04, b.z)
			var uva := Vector2(u0, 1.0 - a.y / height); var uvb := Vector2(u1, 1.0 - b.y / height)
			if ix > 0.0:
				_add_uv_quad(gst, p0, p1, b, a, Vector2(u0, 1.0), Vector2(u1, 1.0), uvb, uva, normal)
			else:
				_add_uv_quad(gst, p1, p0, a, b, Vector2(u1, 1.0), Vector2(u0, 1.0), uva, uvb, normal)
		var fpath := PackedVector3Array([Vector3(ix * 0.06, 0.02, cz - hw)])
		for p in curve:
			fpath.append(Vector3(ix * 0.06, p.y, p.z))
		fpath.append(Vector3(ix * 0.06, 0.02, cz + hw))
		_sweep_rib(frames, fpath, 0.045)
		for frac in [0.34, 0.66]:
			_box(self, Vector3(ix * 0.03, sp * frac, cz), Vector3(0.03, 0.025, hw * 2.0), mat("lead"))
	_commit_mesh(gst, glass_mat, "ClerestoryGlass_%d" % variant)
	frames.generate_normals(); _commit_mesh(frames, mat("rib"), "ClerestoryFrames")
	# Shafts between and beside the lights.
	for z: float in [-1.12, -0.435, 0.435, 1.12]:
		var shaft := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04; cm.bottom_radius = 0.04; cm.height = 0.90 * k; cm.radial_segments = 8
		shaft.mesh = cm
		shaft.position = Vector3(ix * 0.08, 0.45 * k, z)
		shaft.material_override = mat("rib")
		add_child(shaft)
		_box(self, Vector3(ix * 0.08, 0.90 * k, z), Vector3(0.12, 0.06, 0.12), mat("rib"))
	var bay_u0 := float(variant) / 4.0
	var bay_u1 := float(variant + 1) / 4.0
	_build_tyndall_beam(self, Vector3(ix * 0.08, 1.0 * k, 0), Vector3(ix, -0.55, 0.08).normalized(),
		0.34, 0.80, 6.5, tex, Color("6c98c4"), Vector4(bay_u0, 0.08, bay_u1, 0.92), 0.22, "ClerestoryBeam_%d" % variant)
	_build_glass_glow_quad(self, Vector3(ix * 0.12, height * 0.5, 0), Vector3(0, 0, 1) * 2.6,
		Vector3(0, 1, 0) * height * 1.1, Vector3(ix, 0, 0),
		tex, Color("5a92e0"), Vector4(bay_u0, 0.04, bay_u1, 0.96), 0.26, 0.0, "ClerestoryHalo_%d" % variant)
