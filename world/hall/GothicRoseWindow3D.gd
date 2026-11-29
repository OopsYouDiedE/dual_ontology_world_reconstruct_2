@tool
class_name GothicRoseWindow3D
extends GothicHallPiece3D
## Stained-glass rose window of a nave end wall: glass disc, tracery, halo, rose spot,
## window light, Tyndall beam and floor caustic. Local origin = rose centre on the wall
## line; faces `inward` (±1) along local Z.

@export var radius := 1.95:
	set(v): radius = v; changed()
@export var inward := 1.0:
	set(v): inward = v; changed()
## North palette (cool) and naming; false = south palette (warm).
@export var north := true:
	set(v): north = v; changed()
@export var rose_texture: Texture2D:
	set(v): rose_texture = v; changed()

func plan_outline() -> PackedVector2Array: return _rect_outline(Rect2(-radius, -0.1, radius * 2.0, 0.3))

## Local Y of the structure floor (scope y = 0) below the rose.
func _floor_y() -> float:
	var xf := to_scope()
	return (xf.affine_inverse() * Vector3(xf.origin.x, 0.0, xf.origin.z)).y

func _build() -> void:
	var rose_tex := rose_texture if rose_texture else load_texture(ROSE_NORTH_TEX if north else ROSE_SOUTH_TEX)
	var inward_z := inward
	var is_north := north
	var tag := "North" if is_north else "South"
	var normal := Vector3(0.0, 0.0, inward_z)
	var rose_root := Node3D.new()
	rose_root.name = "HallRose_" + tag
	rose_root.position = Vector3(0.0, 0.0, inward_z * 0.10)
	add_child(rose_root)
	var r := radius
	var disc_segs := 36
	var glass_mat := _make_stained_glass_mat(rose_tex, Color("6c92c9"), 0.72)
	var dst := SurfaceTool.new()
	dst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in disc_segs:
		var a0 := TAU * float(i) / float(disc_segs)
		var a1 := TAU * float(i + 1) / float(disc_segs)
		var p0 := Vector3(cos(a0) * r, sin(a0) * r, 0.0)
		var p1 := Vector3(cos(a1) * r, sin(a1) * r, 0.0)
		var uv0 := Vector2(0.5 + 0.5 * cos(a0), 0.5 - 0.5 * sin(a0))
		var uv1 := Vector2(0.5 + 0.5 * cos(a1), 0.5 - 0.5 * sin(a1))
		if inward_z > 0.0:
			_add_uv_tri(dst, Vector3.ZERO, p1, p0, Vector2(0.5, 0.5), uv1, uv0, normal)
		else:
			_add_uv_tri(dst, Vector3.ZERO, p0, p1, Vector2(0.5, 0.5), uv0, uv1, normal)
	_commit_mesh(dst, glass_mat, "RoseGlass", rose_root)
	var tst := SurfaceTool.new()
	tst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_off := inward_z * 0.05
	for ring_r in [r, r * 0.58, r * 0.20]:
		var rpts := PackedVector3Array()
		for i in range(disc_segs + 1):
			var a := TAU * float(i) / float(disc_segs)
			rpts.append(Vector3(cos(a) * ring_r, sin(a) * ring_r, z_off))
		_sweep_rib(tst, rpts, 0.055 if ring_r == r else 0.028)
	for k in 12:
		var a := (float(k) + 0.5) * TAU / 12.0
		_sweep_rib(tst, PackedVector3Array([Vector3(cos(a) * r * 0.20, sin(a) * r * 0.20, z_off), Vector3(cos(a) * r, sin(a) * r, z_off)]), 0.022)
	tst.generate_normals()
	_commit_mesh(tst, mat("rib"), "RoseTracery", rose_root)
	var tint := Color("b8d8ff") if is_north else Color("ffe0b2")
	var rlight := OmniLight3D.new()
	rlight.position = Vector3(0.0, -0.1, inward_z * 0.9)
	rlight.light_color = Color("9abce8") if is_north else Color("d8b896")
	rlight.light_energy = 0.55
	rlight.light_specular = 0.0
	rlight.omni_range = 13.0
	rlight.shadow_enabled = false
	rose_root.add_child(rlight)
	_window_lights.append({"light": rlight, "night": 0.0, "day": 3.4, "tint": tint})
	var rose_dir := Vector3(0.0, -0.46, inward_z).normalized()
	_build_tyndall_beam(rose_root, Vector3(0.0, -0.06, inward_z * 0.16), rose_dir,
		1.42, 2.55, 12.2, rose_tex, Color("7fa6de") if is_north else Color("d8b088"),
		Vector4(0.0, 0.0, 1.0, 1.0), 0.38, "RoseBeam_" + tag)
	var rose_spot := _aimed_spot(rose_root, Vector3(0.0, 0.0, inward_z * 0.45), rose_dir)
	rose_spot.spot_range = 24.0
	rose_spot.spot_angle = 48.0
	rose_spot.spot_attenuation = 0.95
	rose_spot.light_specular = 0.0
	rose_spot.shadow_enabled = false
	if rose_tex != null:
		rose_spot.light_projector = rose_tex
	_window_lights.append({"light": rose_spot, "night": 0.0, "day": 7.2, "tint": tint})
	var rose_halo_s := r * 2.55
	_build_glass_glow_quad(rose_root, Vector3(0.0, 0.0, inward_z * 0.14), Vector3(1.0, 0.0, 0.0) * rose_halo_s, Vector3(0.0, 1.0, 0.0) * rose_halo_s,
		Vector3(0.0, 0.0, inward_z), rose_tex, Color("74a8f0") if is_north else Color("f2be84"),
		Vector4(0.0, 0.0, 1.0, 1.0), 0.36, 1.0, "RoseHalo_" + tag)
	_build_glass_glow_quad(self, Vector3(0.0, _floor_y() + 0.035, inward_z * 6.8), Vector3(1.0, 0.0, 0.0) * 5.2, Vector3(0.0, 0.0, 1.0) * 5.6,
		Vector3.UP, rose_tex, Color("84b6ff") if is_north else Color("f4c48e"),
		Vector4(0.0, 0.0, 1.0, 1.0), 0.32, 1.0, "RoseFloorCaustic_" + tag)
