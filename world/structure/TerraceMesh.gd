@tool
extends RefCounted
## One indexed surface for a neighbourhood of static terraces. Per-face UVs
## are measured in window bays/storeys; UV2 holds the finish and house seed.
const WALL_COLORS := [Color("ac654d"), Color("dbb987"), Color("8c6660"), Color("aec2b7")]
const TILE_COLORS := [Color("355d65"), Color("3b455c"), Color("65435a"), Color("346063")]
const SLATE_RIDGE := Color("222730")
const TIMBER_DARK := Color("4a3326")
const PLASTER_FIRE := Color("c9baa2")
const BRICK_IND := Color("7d4436")
const BRICK_SOOT := Color("2e2a2c")
const STEEL_RIVET := Color("4d545d")
const STEEL_TANK := Color("5a626b")

var surface := SurfaceTool.new()
var houses := 0


func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, finish: int, tint: Color) -> void:
	var cross := (d - a).cross(b - a)
	if cross.length_squared() < 1e-8:
		return
	var n := cross.normalized()
	var bays := maxf(1.0, roundf(a.distance_to(b) / 2.15))
	var rows := maxf(1.0, roundf(a.distance_to(d) / 3.1))
	var uv0 := Vector2.ZERO
	var uv1 := Vector2(bays, 0.0)
	var uv2 := Vector2(bays, rows)
	var uv3 := Vector2(0.0, rows)
	surface.set_normal(n); surface.set_color(tint); surface.set_uv2(Vector2(finish, houses))
	surface.set_uv(uv0); surface.add_vertex(a)
	surface.set_uv(uv1); surface.add_vertex(b)
	surface.set_uv(uv2); surface.add_vertex(c)
	surface.set_uv(uv0); surface.add_vertex(a)
	surface.set_uv(uv2); surface.add_vertex(c)
	surface.set_uv(uv3); surface.add_vertex(d)


func _tri(a: Vector3, b: Vector3, c: Vector3, finish: int, tint: Color) -> void:
	var cross := (c - a).cross(b - a)
	if cross.length_squared() < 1e-8:
		return
	var n := cross.normalized()
	var base_bays := maxf(1.0, roundf(a.distance_to(b) / 2.15))
	var height_rows := maxf(1.0, roundf(c.distance_to((a + b) * 0.5) / 3.1))
	surface.set_normal(n); surface.set_color(tint); surface.set_uv2(Vector2(finish, houses))
	surface.set_uv(Vector2(0.0, 0.0)); surface.add_vertex(a)
	surface.set_uv(Vector2(base_bays, 0.0)); surface.add_vertex(b)
	surface.set_uv(Vector2(base_bays * 0.5, height_rows)); surface.add_vertex(c)


func _ring(center: Vector3, size: Vector2) -> PackedVector3Array:
	var x := Vector3.RIGHT * size.x * 0.5
	var z := Vector3.BACK * size.y * 0.5
	return PackedVector3Array([center - x - z, center + x - z, center + x + z, center - x + z])


func _prism_ring(center: Vector3, radius: float, sides: int, angle_offset := 0.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	ring.resize(sides)
	for i in sides:
		var a := angle_offset + TAU * float(i) / float(sides)
		ring[i] = center + Vector3(cos(a) * radius, 0.0, sin(a) * radius)
	return ring


func _prism(
	base: Vector3,
	base_r: float,
	top_r: float,
	height: float,
	sides: int,
	finish: int,
	tint: Color,
	cap_top := false,
	angle_offset := 0.0
) -> void:
	if base_r <= 0.0 or height <= 0.0 or sides < 3:
		return
	var low := _prism_ring(base, base_r, sides, angle_offset)
	if top_r <= 0.001:
		var apex := base + Vector3.UP * height
		for i in sides:
			var j := (i + 1) % sides
			_tri(apex, low[i], low[j], finish, tint)
		return
	var high := _prism_ring(base + Vector3.UP * height, top_r, sides, angle_offset)
	for i in sides:
		var j := (i + 1) % sides
		_quad(low[i], low[j], high[j], high[i], finish, tint)
	if cap_top:
		var center_top := base + Vector3.UP * height
		for i in sides:
			var j := (i + 1) % sides
			_tri(center_top, high[i], high[j], 2, tint)


func volume(base: Vector3, size: Vector2, height: float, finish: int, tint: Color, taper := Vector2.ONE) -> void:
	if size.x <= 0.0 or size.y <= 0.0 or height <= 0.0:
		return
	var low := _ring(base, size)
	var high := _ring(base + Vector3.UP * height, size * taper)
	for i in 4:
		var j := (i + 1) % 4
		_quad(low[i], low[j], high[j], high[i], finish, tint)
	_quad(high[0], high[1], high[2], high[3], 2, tint)


## Structural rectangular beam connecting any two 3D points (for steel bracing & timber knee braces).
func beam(p0: Vector3, p1: Vector3, thickness: float, finish: int, tint: Color) -> void:
	var dir := p1 - p0
	if dir.length_squared() < 1e-6 or thickness <= 0.0:
		return
	var fwd := dir.normalized()
	var ref := Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT
	var side := fwd.cross(ref).normalized() * (thickness * 0.5)
	var up_n := side.cross(fwd).normalized() * (thickness * 0.5)
	var r0 := PackedVector3Array([p0 - side - up_n, p0 + side - up_n, p0 + side + up_n, p0 - side + up_n])
	var r1 := PackedVector3Array([p1 - side - up_n, p1 + side - up_n, p1 + side + up_n, p1 - side + up_n])
	for i in 4:
		var j := (i + 1) % 4
		_quad(r0[i], r0[j], r1[j], r1[i], finish, tint)


func _ridge_beam(center: Vector3, length: float, along_x: bool, wing_lift := 0.30) -> void:
	var ext := length + wing_lift * 2.0
	var ridge_size := Vector2(ext, 0.28) if along_x else Vector2(0.28, ext)
	volume(center, ridge_size, 0.24, 2, SLATE_RIDGE)
	# Upturned qiao-jiao ridge horn finials
	var axis := Vector3.RIGHT if along_x else Vector3.BACK
	var end_off := axis * (length * 0.5)
	var tip_off := axis * (length * 0.5 + wing_lift)
	var finial_s := Vector2(0.32, 0.24) if along_x else Vector2(0.24, 0.32)
	for sgn: float in [-1.0, 1.0]:
		beam(
			center + end_off * sgn + Vector3.UP * 0.14,
			center + tip_off * sgn + Vector3.UP * (0.14 + wing_lift),
			0.24,
			2,
			SLATE_RIDGE
		)
		volume(center + tip_off * sgn + Vector3.UP * (0.16 + wing_lift * 0.7), finial_s, 0.22, 2, SLATE_RIDGE)


func _matouqiang_gable(
	eave_center: Vector3,
	fp: Vector2,
	ridge_h: float,
	along_x: bool,
	tiers: int
) -> void:
	var n_tiers := clampi(tiers, 2, 3)
	var wall_thick := 0.30
	var half_len := (fp.x if along_x else fp.y) * 0.5
	var span := fp.y if along_x else fp.x
	var axis := Vector3.RIGHT if along_x else Vector3.BACK
	for sgn: float in [-1.0, 1.0]:
		var wall_c := eave_center + axis * (sgn * (half_len + wall_thick * 0.25))
		for t in n_tiers:
			var frac := float(t + 1) / float(n_tiers)
			var w_span := span * (1.0 - float(t) * 0.26)
			if w_span < 1.2:
				continue
			var h_step := ridge_h * (0.36 + 0.64 * frac) + 0.55
			var s_vec := Vector2(wall_thick, w_span) if along_x else Vector2(w_span, wall_thick)
			volume(wall_c, s_vec, h_step, 0, PLASTER_FIRE)
			# Projecting dark-tile coping slab (finish = 2)
			var cope_s := Vector2(wall_thick + 0.28, w_span + 0.30) if along_x else Vector2(w_span + 0.30, wall_thick + 0.28)
			volume(wall_c + Vector3.UP * h_step, cope_s, 0.16, 2, SLATE_RIDGE)


func _pitched_roof_gable(
	eave_center: Vector3,
	fp: Vector2,
	ridge_h: float,
	along_x: bool,
	tile: Color,
	wall: Color,
	firewall_tiers := 0
) -> void:
	var ov_along := 0.50
	var ov_across := 0.52
	var flare := 0.30 # upturned flying eave tip lift & ridge overhang
	var hx := fp.x * 0.5 + (ov_along if along_x else ov_across)
	var hz := fp.y * 0.5 + (ov_across if along_x else ov_along)
	var ghx := fp.x * 0.5
	var ghz := fp.y * 0.5

	if along_x:
		var nw := eave_center + Vector3(-hx, 0.0, -hz)
		var ne := eave_center + Vector3(hx, 0.0, -hz)
		var se := eave_center + Vector3(hx, 0.0, hz)
		var sw := eave_center + Vector3(-hx, 0.0, hz)
		var rw := eave_center + Vector3(-hx, ridge_h, 0.0)
		var re := eave_center + Vector3(hx, ridge_h, 0.0)
		# Main double-slope xiaoqingwa tiles (finish = 2)
		_quad(nw, ne, re, rw, 2, tile)
		_quad(se, sw, rw, re, 2, tile)
		# Upturned flying eave perimeter flare skirts (+0.30m lift at tips)
		var f_nw := nw + Vector3(-flare * 0.5, flare * 0.85, -flare * 0.85)
		var f_ne := ne + Vector3(flare * 0.5, flare * 0.85, -flare * 0.85)
		var f_se := se + Vector3(flare * 0.5, flare * 0.85, flare * 0.85)
		var f_sw := sw + Vector3(-flare * 0.5, flare * 0.85, flare * 0.85)
		_quad(f_nw, f_ne, ne, nw, 2, SLATE_RIDGE)
		_quad(f_se, f_sw, sw, se, 2, SLATE_RIDGE)
		# Gable tympanum end walls sealing both ends
		var g_nw := eave_center + Vector3(-ghx, 0.0, -ghz)
		var g_sw := eave_center + Vector3(-ghx, 0.0, ghz)
		var g_rw := eave_center + Vector3(-ghx, ridge_h, 0.0)
		var g_ne := eave_center + Vector3(ghx, 0.0, -ghz)
		var g_se := eave_center + Vector3(ghx, 0.0, ghz)
		var g_re := eave_center + Vector3(ghx, ridge_h, 0.0)
		_tri(g_sw, g_nw, g_rw, 1, wall)
		_tri(g_ne, g_se, g_re, 1, wall)
		_ridge_beam(eave_center + Vector3.UP * (ridge_h - 0.04), hx * 2.0, true, flare)
	else:
		var nw := eave_center + Vector3(-hx, 0.0, -hz)
		var ne := eave_center + Vector3(hx, 0.0, -hz)
		var se := eave_center + Vector3(hx, 0.0, hz)
		var sw := eave_center + Vector3(-hx, 0.0, hz)
		var rn := eave_center + Vector3(0.0, ridge_h, -hz)
		var rs := eave_center + Vector3(0.0, ridge_h, hz)
		_quad(sw, nw, rn, rs, 2, tile)
		_quad(ne, se, rs, rn, 2, tile)
		var f_nw := nw + Vector3(-flare * 0.85, flare * 0.85, -flare * 0.5)
		var f_ne := ne + Vector3(flare * 0.85, flare * 0.85, -flare * 0.5)
		var f_se := se + Vector3(flare * 0.85, flare * 0.85, flare * 0.5)
		var f_sw := sw + Vector3(-flare * 0.85, flare * 0.85, flare * 0.5)
		_quad(f_sw, f_nw, nw, sw, 2, SLATE_RIDGE)
		_quad(f_ne, f_se, se, ne, 2, SLATE_RIDGE)
		var g_nw := eave_center + Vector3(-ghx, 0.0, -ghz)
		var g_ne := eave_center + Vector3(ghx, 0.0, -ghz)
		var g_rn := eave_center + Vector3(0.0, ridge_h, -ghz)
		var g_sw := eave_center + Vector3(-ghx, 0.0, ghz)
		var g_se := eave_center + Vector3(ghx, 0.0, ghz)
		var g_rs := eave_center + Vector3(0.0, ridge_h, ghz)
		_tri(g_nw, g_ne, g_rn, 1, wall)
		_tri(g_se, g_sw, g_rs, 1, wall)
		_ridge_beam(eave_center + Vector3.UP * (ridge_h - 0.04), hz * 2.0, false, flare)

	if firewall_tiers >= 2:
		_matouqiang_gable(eave_center, fp, ridge_h, along_x, firewall_tiers)


func _pitched_roof_hipped(eave_center: Vector3, fp: Vector2, ridge_h: float, tile: Color) -> void:
	var ov := 0.52
	var flare := 0.30
	var hx := fp.x * 0.5 + ov
	var hz := fp.y * 0.5 + ov
	var nw := eave_center + Vector3(-hx, 0.0, -hz)
	var ne := eave_center + Vector3(hx, 0.0, -hz)
	var se := eave_center + Vector3(hx, 0.0, hz)
	var sw := eave_center + Vector3(-hx, 0.0, hz)
	var along_x := fp.x >= fp.y
	var ridge_half := maxf(0.25, absf(fp.x - fp.y) * 0.5)

	if along_x:
		var rw := eave_center + Vector3(-ridge_half, ridge_h, 0.0)
		var re := eave_center + Vector3(ridge_half, ridge_h, 0.0)
		_quad(nw, ne, re, rw, 2, tile)
		_quad(se, sw, rw, re, 2, tile)
		_tri(sw, nw, rw, 2, tile)
		_tri(ne, se, re, 2, tile)
		_ridge_beam(eave_center + Vector3.UP * (ridge_h - 0.04), ridge_half * 2.0, true, flare)
	else:
		var rn := eave_center + Vector3(0.0, ridge_h, -ridge_half)
		var rs := eave_center + Vector3(0.0, ridge_h, ridge_half)
		_quad(sw, nw, rn, rs, 2, tile)
		_quad(ne, se, rs, rn, 2, tile)
		_tri(nw, ne, rn, 2, tile)
		_tri(se, sw, rs, 2, tile)
		_ridge_beam(eave_center + Vector3.UP * (ridge_h - 0.04), ridge_half * 2.0, false, flare)

	# Upturned flying eave corner flares (+0.30m)
	for corner: Vector3 in [nw, ne, se, sw]:
		var out_dir := Vector3(corner.x - eave_center.x, 0.0, corner.z - eave_center.z).normalized()
		beam(corner, corner + out_dir * (flare * 0.85) + Vector3.UP * flare, 0.22, 2, SLATE_RIDGE)


func _house_bay(base: Vector3, footprint: Vector2, floors: int, style: int) -> void:
	floors = maxi(1, floors)
	style = clampi(style, 0, 3)
	var wall: Color = WALL_COLORS[style]
	var tile: Color = TILE_COLORS[style]
	var wall_h := floors * 3.1
	var eave := base + Vector3.UP * wall_h
	volume(base, footprint, wall_h, 1, wall)
	volume(eave, footprint + Vector2.ONE * 0.62, 0.26, 2, TIMBER_DARK)
	var roof_base := eave + Vector3.UP * 0.26
	var ridge_h := clampf(minf(footprint.x, footprint.y) * 0.28, 1.6, 2.85)
	var along_x := footprint.x >= footprint.y

	match style:
		0:
			_pitched_roof_hipped(roof_base, footprint, ridge_h, tile)
		1:
			_pitched_roof_gable(roof_base, footprint, ridge_h, along_x, tile, wall, 3)
		2:
			_pitched_roof_gable(roof_base, footprint, ridge_h, along_x, tile, wall, 2)
		_:
			_pitched_roof_gable(roof_base, footprint, ridge_h, along_x, tile, wall, 0)

	if floors >= 4:
		volume(eave - Vector3.UP * 6.2, footprint + Vector2.ONE * 0.34, 0.20, 2, tile)


func house(base: Vector3, footprint: Vector2, floors: int, style: int) -> void:
	if footprint.x <= 0.0 or footprint.y <= 0.0:
		return
	houses += 1
	floors = maxi(1, floors)
	style = clampi(style, 0, 3)
	# Break wide footprints (> 11.0m) into coupled main + lower-wing pitched bays
	if maxf(footprint.x, footprint.y) > 11.0:
		var split_x := footprint.x >= footprint.y
		var main_len := (footprint.x if split_x else footprint.y) * 0.62
		var wing_len := (footprint.x if split_x else footprint.y) - main_len
		var cross_dim := footprint.y if split_x else footprint.x
		var wing_cross := maxf(2.4, cross_dim * 0.84)
		var main_fp := Vector2(main_len, cross_dim) if split_x else Vector2(cross_dim, main_len)
		var wing_fp := Vector2(wing_len, wing_cross) if split_x else Vector2(wing_cross, wing_len)
		var axis := Vector3.RIGHT if split_x else Vector3.BACK
		var main_c := base - axis * (wing_len * 0.5)
		var wing_c := base + axis * (main_len * 0.5)
		_house_bay(main_c, main_fp, floors, style)
		_house_bay(wing_c, wing_fp, maxi(1, floors - 1), (style + 1) % 4)
		return
	_house_bay(base, footprint, floors, style)


## 1900 industrial tapered octagonal or square brick smokestack with plinth, corbeled crown & soot cap.
func smokestack(base: Vector3, height: float, base_width := 2.2, octagonal := true) -> void:
	if height <= 0.0 or base_width <= 0.0:
		return
	var plinth_h := clampf(height * 0.22, 2.2, 4.4)
	var plinth_w := base_width * 1.18
	volume(base, Vector2(plinth_w, plinth_w), plinth_h, 0, BRICK_IND)
	volume(base + Vector3.UP * plinth_h, Vector2(plinth_w * 0.96, plinth_w * 0.96), 0.36, 0, BRICK_SOOT)

	var shaft_y := plinth_h + 0.36
	var crown_h := 1.05
	var shaft_h := maxf(2.0, height - shaft_y - crown_h)
	var base_r := base_width * 0.46
	var top_r := base_width * 0.27

	if octagonal:
		_prism(base + Vector3.UP * shaft_y, base_r, top_r, shaft_h, 8, 0, BRICK_IND, false, PI / 8.0)
		var crown_base := base + Vector3.UP * (shaft_y + shaft_h)
		_prism(crown_base, top_r * 1.04, top_r * 1.32, 0.42, 8, 0, BRICK_IND, false, PI / 8.0)
		_prism(crown_base + Vector3.UP * 0.42, top_r * 1.36, top_r * 1.36, 0.36, 8, 0, BRICK_SOOT, true, PI / 8.0)
		_prism(crown_base + Vector3.UP * 0.78, top_r * 0.96, top_r * 0.92, 0.27, 8, 2, BRICK_SOOT, true, PI / 8.0)
	else:
		var taper := Vector2(0.60, 0.60)
		volume(base + Vector3.UP * shaft_y, Vector2(base_width * 0.88, base_width * 0.88), shaft_h, 0, BRICK_IND, taper)
		var crown_w := base_width * 0.88 * 0.60
		var crown_base := base + Vector3.UP * (shaft_y + shaft_h)
		volume(crown_base, Vector2(crown_w * 1.05, crown_w * 1.05), 0.42, 0, BRICK_IND, Vector2(1.24, 1.24))
		volume(crown_base + Vector3.UP * 0.42, Vector2(crown_w * 1.34, crown_w * 1.34), 0.36, 0, BRICK_SOOT)
		volume(crown_base + Vector3.UP * 0.78, Vector2(crown_w * 0.92, crown_w * 0.92), 0.27, 2, BRICK_SOOT)


## 1900 riveted steel water tower: 4 battered lattice legs, X-bracing, octagonal tank & conical cap.
func water_tower(base: Vector3, height: float, tank_radius := 1.65) -> void:
	if height <= 0.0 or tank_radius <= 0.0:
		return
	var tank_h := clampf(height * 0.24, 2.6, 4.2)
	var cap_h := tank_radius * 0.78
	var leg_h := maxf(3.0, height - tank_h - cap_h)
	var bot_half := tank_radius * 1.12
	var top_half := tank_radius * 0.78
	var leg_dirs := [
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0),
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
	]

	var tiers := 3
	for i in 4:
		var d: Vector2 = leg_dirs[i]
		var p_bot := base + Vector3(d.x * bot_half, 0.0, d.y * bot_half)
		var p_top := base + Vector3(d.x * top_half, leg_h, d.y * top_half)
		volume(p_bot, Vector2(0.46, 0.46), 0.40, 0, STEEL_RIVET)
		beam(p_bot + Vector3.UP * 0.35, p_top, 0.20, 0, STEEL_RIVET)

	for t in tiers:
		var f0 := float(t) / float(tiers)
		var f1 := float(t + 1) / float(tiers)
		var h0 := lerpf(0.35, leg_h, f0)
		var h1 := lerpf(0.35, leg_h, f1)
		var s0 := lerpf(bot_half, top_half, f0)
		var s1 := lerpf(bot_half, top_half, f1)
		for i in 4:
			var j := (i + 1) % 4
			var a0 := base + Vector3(leg_dirs[i].x * s0, h0, leg_dirs[i].y * s0)
			var b0 := base + Vector3(leg_dirs[j].x * s0, h0, leg_dirs[j].y * s0)
			var a1 := base + Vector3(leg_dirs[i].x * s1, h1, leg_dirs[i].y * s1)
			var b1 := base + Vector3(leg_dirs[j].x * s1, h1, leg_dirs[j].y * s1)
			beam(a1, b1, 0.13, 0, STEEL_RIVET)
			beam(a0, b1, 0.09, 0, STEEL_RIVET)
			beam(b0, a1, 0.09, 0, STEEL_RIVET)

	var deck_c := base + Vector3.UP * leg_h
	_prism(deck_c, tank_radius * 1.14, tank_radius * 1.14, 0.24, 8, 0, STEEL_RIVET, true, PI / 8.0)
	_prism(deck_c + Vector3.UP * 0.24, tank_radius, tank_radius, tank_h, 8, 0, STEEL_TANK, true, PI / 8.0)
	var cap_c := deck_c + Vector3.UP * (0.24 + tank_h)
	_prism(cap_c, tank_radius * 1.08, 0.0, cap_h, 8, 2, SLATE_RIDGE, false, PI / 8.0)
	volume(cap_c + Vector3.UP * (cap_h - 0.05), Vector2(0.24, 0.24), 0.42, 0, STEEL_RIVET)


func mesh() -> ArrayMesh:
	surface.index()
	return surface.commit()
