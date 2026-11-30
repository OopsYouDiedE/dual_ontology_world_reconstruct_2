@tool
class_name GothicLancetBay3D
extends GothicHallPiece3D
## A pair of pointed stained-glass lancets with their mullion, frames and leads (plus Tyndall
## beams, halo, window spot and floor caustic). The wall behind it is a separate piece
## (GothicBayWall3D). Local origin = the sill (top of the dado rail) at the centre of the
## bay, on the wall line; the window spans `length` along Z and rises `height`.

const DADO_H := 1.38

## Width of the bay the window fills (the lancets keep 0.36 m of wall at each side).
@export var length := 4.0:
	set(v): length = v; shape_changed()
## +1 = the interior is toward +X, -1 = toward -X.
@export var inward := 1.0:
	set(v): inward = v; changed()
## Which quarter of the lancet glass sheet this bay shows (0..3).
@export_range(0, 3) var variant := 0:
	set(v): variant = v; changed()
## Sill to cornice.
@export var height := LEGACY_SPRING + 0.15 - DADO_H:
	set(v): height = v; changed()
@export var glass_texture: Texture2D:
	set(v): glass_texture = v; changed()

func shape_key() -> Array: return [length]
func plan_outline() -> PackedVector2Array:
	var half := (length - 0.72) * 0.5 + 0.08
	return _rect_outline(Rect2(-0.1, -half, 0.2, half * 2.0))

## Head of one light at light-local z (same curve the glass and frame follow).
static func light_head(lz: float, lhw: float, h: float) -> float:
	var spring_y := h * 0.62
	var peak_y := h - 0.18
	var denom := sqrt(1.0 - pow(0.35 / 1.35, 2.0))
	var u := (clampf(absf(lz), 0.0, lhw) / lhw + 0.35) / 1.35
	return spring_y + (peak_y - spring_y) * sqrt(maxf(0.0, 1.0 - u * u)) / denom

## The two lights as holes for GothicHallPiece3D.holed_face(): z about the bay centre, y
## above the sill, for a window of this `length` and `height`.
static func light_holes(bay_length: float, h: float) -> Array:
	var l_span := (bay_length - 0.72) * 0.5
	var lhw := l_span * 0.44
	var out: Array = []
	for k in 2:
		var lcz := (-0.5 if k == 0 else 0.5) * (l_span + 0.16)
		out.append({"z0": lcz - lhw, "z1": lcz + lhw, "bottom": 0.04,
			"top": func(z: float) -> float: return light_head(z - lcz, lhw, h)})
	return out

func _build() -> void:
	var tex := glass_texture if glass_texture else load_texture(LANCET_TEX)
	var ix := inward
	var bay_w := length
	var h := height
	var long_window := DADO_H + h >= LEGACY_SPRING
	_box(self, Vector3(ix * 0.04, h * 0.5, 0), Vector3(0.16, h, 0.16), mat("rib"))
	var l_span := (bay_w - 0.72) * 0.5
	var lhw := l_span * 0.44
	var spring_y := h * 0.62
	var peak_y := h - 0.18
	var denom := sqrt(1.0 - pow(0.35 / 1.35, 2.0))
	var glass_mat := _make_stained_glass_mat(tex, Color("6c98c4"), 0.52)
	var frame_st := SurfaceTool.new()
	frame_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var lcz := (-0.5 if k == 0 else 0.5) * (l_span + 0.16)
		var curve := PackedVector3Array()
		var steps := 12
		for i in range(steps + 1):
			var lz := -lhw + 2.0 * lhw * float(i) / float(steps)
			var u := (absf(lz) / lhw + 0.35) / 1.35
			var ly := spring_y + (peak_y - spring_y) * sqrt(maxf(0.0, 1.0 - u * u)) / denom
			curve.append(Vector3(ix * 0.09, ly, lcz + lz))
		var gst := SurfaceTool.new()
		gst.begin(Mesh.PRIMITIVE_TRIANGLES)
		var normal := Vector3(ix, 0.0, 0.0)
		for i in steps:
			var a := curve[i]
			var b := curve[i + 1]
			var u0 := (float(variant) + (float(k) + float(i) / float(steps)) * 0.5) / 4.0
			var u1 := (float(variant) + (float(k) + float(i + 1) / float(steps)) * 0.5) / 4.0
			var v_a := a.y / peak_y
			var v_b := b.y / peak_y
			var p0 := Vector3(ix * 0.03, 0.05, a.z)
			var p1 := Vector3(ix * 0.03, 0.05, b.z)
			var p2 := Vector3(ix * 0.03, b.y, b.z)
			var p3 := Vector3(ix * 0.03, a.y, a.z)
			if ix > 0.0:
				_add_uv_quad(gst, p0, p1, p2, p3, Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 1.0 - v_b), Vector2(u0, 1.0 - v_a), normal)
			else:
				_add_uv_quad(gst, p1, p0, p3, p2, Vector2(u1, 1.0), Vector2(u0, 1.0), Vector2(u0, 1.0 - v_a), Vector2(u1, 1.0 - v_b), normal)
		_commit_mesh(gst, glass_mat, "LancetGlass_%d_%d" % [variant, k])
		var fpath := PackedVector3Array([Vector3(ix * 0.09, 0.04, lcz - lhw)])
		fpath.append_array(curve)
		fpath.append(Vector3(ix * 0.09, 0.04, lcz + lhw))
		_sweep_rib(frame_st, fpath, 0.05)
		for frac in [0.36, 0.68]:
			_box(self, Vector3(ix * 0.05, spring_y * frac, lcz), Vector3(0.03, 0.025, lhw * 2.0), mat("lead"))
		var u_slice_0 := (float(variant) + float(k) * 0.5) / 4.0
		var u_slice_1 := (float(variant) + (float(k) + 1.0) * 0.5) / 4.0
		var beam_dir := Vector3(ix, -0.46, 0.14).normalized()
		_build_tyndall_beam(self, Vector3(ix * 0.08, spring_y * 0.58, lcz), beam_dir,
			0.36, 0.80, 7.2 if long_window else 4.4, tex, Color("6c98c4"), Vector4(u_slice_0, 0.08, u_slice_1, 0.92), 0.27,
			"LancetBeam_%d_%d" % [variant, k])
	frame_st.generate_normals()
	_commit_mesh(frame_st, mat("rib"), "LancetFrames_%d" % variant)
	var bay_spot := _aimed_spot(self, Vector3(ix * 0.36, spring_y, 0), Vector3(ix, -0.46, 0.14))
	bay_spot.spot_range = 16.5 if long_window else 10.5
	bay_spot.spot_angle = 52.0
	bay_spot.spot_attenuation = 1.0
	bay_spot.light_specular = 0.0
	bay_spot.shadow_enabled = false
	if tex != null:
		bay_spot.light_projector = tex
	_window_lights.append({"light": bay_spot, "night": 0.0, "day": 5.6})
	var bay_u0 := float(variant) / 4.0
	var bay_u1 := float(variant + 1) / 4.0
	_build_glass_glow_quad(self, Vector3(ix * 0.14, h * 0.5, 0), Vector3(0.0, 0.0, 1.0) * bay_w * 0.92,
		Vector3(0.0, 1.0, 0.0) * h * 1.06, Vector3(ix, 0.0, 0.0),
		tex, Color("5a92e0"), Vector4(bay_u0, 0.04, bay_u1, 0.96), 0.30, 0.0, "LancetHalo_%d" % variant)
	if long_window:
		_build_glass_glow_quad(self, Vector3(ix * 3.15, _floor_y() + 0.032, 0.55), Vector3(ix, 0.0, 0.12).normalized() * 3.8,
			Vector3(0.0, 0.0, 1.0) * (bay_w * 0.88), Vector3.UP,
			tex, Color("6ca4ee"), Vector4(bay_u0, 0.08, bay_u1, 0.92), 0.36, 0.0, "LancetFloorCaustic_%d" % variant)
