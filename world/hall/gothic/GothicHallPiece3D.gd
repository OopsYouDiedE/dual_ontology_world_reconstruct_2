@tool
class_name GothicHallPiece3D
extends "res://world/structure/StructurePiece3D.gd"
## Shared base of the Public Hall's editable Gothic components (vault, piers, lancet bays,
## gables, arcades, triforium, clerestory, aisle walls, paving, lamps, furniture…). Each component builds its own
## geometry from its exported parameters, in its own local space, with the helper code
## and the locked Hall 04 palette below; move it with the gizmo, tune it in the Inspector.
##
## Time of day: every piece keeps its own glass / beam / glow materials and lights and
## answers apply_hour(); PublicHallGothic forwards set_hour() to all of them.
## Reserved stations (furniture footprints) become collision boxes and station_bounds.

const RenderProfile := preload("res://framework/rendering/AcademyRenderProfile.gd")
const StainedGlassShader := preload("res://world/hall/atmosphere/StainedGlass.gdshader")
const StainedGlassBeamShader := preload("res://world/hall/atmosphere/StainedGlassBeam.gdshader")
const StainedGlassGlowShader := preload("res://world/hall/atmosphere/StainedGlassGlow.gdshader")
const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const LANCET_TEX := "res://assets/textures/stained_glass/lancet_register.png"
const ROSE_NORTH_TEX := "res://assets/textures/stained_glass/rose_register.png"
const ROSE_SOUTH_TEX := "res://assets/textures/stained_glass/rose_botanical.png"

## Nave elevation (metres, floor = 0). Bay 4.00 m; clustered piers 0.72 m (base 0.86 m).
## Arcade 0 → 5.60 (pier capital 3.40, arch crown 5.25, ring 0.35), triforium 5.60 → 7.70,
## clerestory 7.70 → 10.60; the vault springs at 8.20 and rises 4.40 to 12.60.
const SPRING_H := 8.20
const PIER_INSET := 0.14
const CROWN_RISE := 4.40
const CROWN_H := SPRING_H + CROWN_RISE
const ARCADE_SPRING := 3.40
const ARCADE_RISE := 1.85
const TRIFORIUM_H := 5.60
const CLERESTORY_H := 7.70
## Wall ribs over the clerestory reach this share of the vault rise.
const LUNETTE := 0.65
## Nave arcade wall: half its thickness, centred on the pier line.
const NAVE_WALL_HALF := 0.28
## Side aisle: vault springing and rise (crown 5.10), outer wall thickness.
const AISLE_SPRING := 3.40
const AISLE_RISE := 1.70
const AISLE_WALL := 0.85
## Heights the older pieces (wings, gallery samples) were designed for.
const LEGACY_SPRING := 6.00
const WING_SPRING := 2.58
const WING_ROOF := 5.20

## Hour used to preview glass and lamps in the editor (the game sets its own).
static var preview_hour := 4.0
static var _materials := {}

var _glass_mats: Array[ShaderMaterial] = []
var _beam_mats: Array[ShaderMaterial] = []
var _glow_mats: Array[ShaderMaterial] = []
var _window_lights: Array[Dictionary] = []
var _daylight_fills: Array[Dictionary] = []
var _lanterns: Array[Node3D] = []
var _pools: Array[Dictionary] = []
var _stations: Array[Rect2] = []
var _active_hour := NAN
## Light effects (lights, light beams, floor caustics) live under a plain Node holder instead
## of under the piece: the editor's selection box merges every Node3D descendant's bounds,
## and a light's bounds are its whole range, so a 24 m spot would blow the box up to the
## size of the room. A non-Node3D holder stops that walk; we keep their transform and
## visibility in step with the piece ourselves.
const FX_HOLDER := &"_LightEffects"
const FX_LOCAL := &"fx_local"
const FX_WANT := &"fx_visible"
## Light beams, halos and floor caustics are big see-through meshes: clickable, they would
## catch every click on what lies behind them (the rose beam is 12 m long). The editor
## plugin leaves nodes with this meta out when it makes generated meshes clickable.
const NO_PICK := &"_editor_no_pick"
var _fx: Array[Node3D] = []
var _fx_marked: Array[Node3D] = []

func _enter_tree() -> void:
	add_to_group(&"gothic_hall_piece")
	set_notify_transform(true)

# ── build cycle ───────────────────────────────────────────────────────────────

func rebuild() -> void:
	_clear_generated()
	_build()
	_lower_generated(_build_height())
	_detach_fx()
	apply_hour(preview_hour if is_nan(_active_hour) else _active_hour)

## Subclasses build here, in local space, adding generated children to self.
func _build() -> void:
	pass

## Height of the node origin in the space _build() draws in. Pieces whose geometry sits high
## above the floor (vault, arcades…) put their origin on the geometry, so the editor's
## selection box and move gizmo stay on it instead of reaching down to the floor.
func _build_height() -> float:
	return 0.0

func _lower_generated(h: float) -> void:
	if is_zero_approx(h):
		return
	for child in get_children():
		if child is Node3D and is_generated(child):
			(child as Node3D).position.y -= h

func _clear_generated() -> void:
	for child in get_children():
		if is_generated(child):  # generated (never saved); authored children are owned by the scene
			remove_child(child)
			child.queue_free()
	_glass_mats.clear(); _beam_mats.clear(); _glow_mats.clear()
	_window_lights.clear(); _daylight_fills.clear(); _lanterns.clear(); _pools.clear()
	_stations.clear()
	_fx.clear(); _fx_marked.clear()

func reserved_stations() -> Array[Rect2]:
	return _stations

## Mesh-only parameter changed (most component parameters).
func changed() -> void:
	mesh_changed()

# ── materials (locked Hall 04 palette, shared by all pieces) ──────────────────

static func mat(key: String) -> Material:
	if _materials.has(key):
		return _materials[key]
	var m: Material
	match key:
		"wall": m = _finish("4b5868", 0.88, 0.032, false, false, 0.03, {"pale_wash": 0.09})
		"rib": m = _finish("8a96a6", 0.80, 0.025, false, false, 0.04, {"pale_wash": 0.13})
		"vault": m = _finish("3a4554", 0.92, 0.035, false, false, 0.06, {"pale_wash": 0.10})
		"plinth": m = _finish("333b46", 0.86, 0.03, false, false, 0.02)
		"marble": m = _finish("262c35", 0.34, 0.05, false, false, 0.0, {"pale_wash": 0.05})
		"wood": m = _finish("3f2b1f", 0.76, 0.06, true, false, 0.0)
		"runner": m = _finish("ca9857", 0.92, 0.05, false, true, 0.0, {"emission_gain": 0.18})
		"lead": m = _finish("1f242b", 0.70, 0.03, false, false, 0.0)
		"brass": m = RenderProfile.make_hall_finish(Color("cfa04c"), 0.28, 0.045)
		"canvas": m = RenderProfile.make_hall_finish(Color("74765b"), 0.95, 0.09, false, false, 0.0)
		"embers":
			var e := StandardMaterial3D.new()
			e.albedo_color = Color("ff862d"); e.emission_enabled = true
			e.emission = Color("ff7022"); e.emission_energy_multiplier = 3.4
			m = e
		_:
			push_warning("GothicHallPiece3D: unknown material '%s'" % key)
			m = _finish("4b5868", 0.88, 0.032, false, false, 0.03)
	_materials[key] = m
	return m

static func _finish(hex: String, roughness: float, grain: float, is_wood: bool, is_runner: bool, vault_fill: float, params := {}) -> ShaderMaterial:
	var m := RenderProfile.make_hall_finish(Color(hex), roughness, grain, is_wood, is_runner, vault_fill)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static func load_texture(path: String) -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null

# ── time of day ───────────────────────────────────────────────────────────────

func apply_hour(hour: float) -> void:
	_active_hour = hour
	var daylight := smoothstep(0.0, 1.0, maxf(0.0, cos((fposmod(hour, 24.0) - 12.0) * PI / 12.0)))
	var night_mix := 1.0 - daylight
	var sky_tint := Color("1f3154").lerp(Color("fff4d6"), daylight)
	for m in _glass_mats:
		m.set_shader_parameter("daylight", daylight)
		m.set_shader_parameter("exterior_tint", sky_tint)
	var beam_scale := lerpf(0.0, 1.05, pow(daylight, 0.85))
	var beam_tint := Color("7fa8de").lerp(Color("fff1cc"), daylight)
	for m in _beam_mats:
		m.set_shader_parameter("beam_tint", beam_tint)
		m.set_shader_parameter("beam_intensity", float(m.get_meta("base_intensity", 0.35)) * beam_scale)
	var glow_scale := pow(daylight, 0.85)
	for m in _glow_mats:
		m.set_shader_parameter("glow_tint", beam_tint)
		m.set_shader_parameter("glow_strength", float(m.get_meta("base_strength", 0.30)) * glow_scale)
	for entry in _window_lights:
		var light := entry.get("light") as Light3D
		if not is_instance_valid(light):
			continue
		var tint: Color = entry.get("tint", beam_tint)
		light.light_color = tint.lerp(beam_tint, 0.45)
		var energy := lerpf(float(entry.get("night", 0.0)), float(entry.get("day", 4.8)), daylight)
		light.light_energy = energy
		_set_fx_visible(light, energy > 0.02)
	for entry in _daylight_fills:
		var light := entry.get("light") as Light3D
		if not is_instance_valid(light):
			continue
		var energy := lerpf(0.0, float(entry.get("day", 2.8)), daylight)
		light.light_energy = energy
		_set_fx_visible(light, energy > 0.02)
	var lamp_factor := lerpf(0.04, 1.0, pow(night_mix, 0.72))
	for lamp in _lanterns:
		if is_instance_valid(lamp) and lamp.has_method("set_lit_factor"):
			lamp.set_lit_factor(lamp_factor, -1.0, 8.5)
	for entry in _pools:
		var light := entry.get("light") as OmniLight3D
		if is_instance_valid(light):
			light.light_energy = lerpf(float(entry.get("day", 0.15)), float(entry.get("night", 1.5)), night_mix)

# ── light effects kept out of the selection box ───────────────────────────────

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE, NOTIFICATION_TRANSFORM_CHANGED, NOTIFICATION_VISIBILITY_CHANGED:
			_sync_fx()

## Move every light, beam and floor caustic built by _build() under the holder.
func _detach_fx() -> void:
	var nodes: Array[Node3D] = []
	for list in [_window_lights, _daylight_fills, _pools]:
		for entry: Dictionary in list:
			var light := entry.get("light") as Node3D
			if is_instance_valid(light) and light not in nodes:
				nodes.append(light)
	for n in _fx_marked:
		if is_instance_valid(n) and n not in nodes:
			nodes.append(n)
	_fx_marked.clear()
	if nodes.is_empty():
		return
	var holder := Node.new()
	holder.name = FX_HOLDER
	add_child(holder)
	for n in nodes:
		if not is_ancestor_of(n):
			continue
		var rel := n.transform
		var p := n.get_parent()
		while p != null and p != self:
			if p is Node3D:
				rel = (p as Node3D).transform * rel
			p = p.get_parent()
		n.set_meta(FX_LOCAL, rel)
		if not n.has_meta(FX_WANT):
			n.set_meta(FX_WANT, n.visible)
		n.get_parent().remove_child(n)
		holder.add_child(n)
		_fx.append(n)
	_sync_fx()

## Lights switched by time of day: remember the wish, show only while the piece is shown.
func _set_fx_visible(n: Node3D, on: bool) -> void:
	n.set_meta(FX_WANT, on)
	n.visible = on and (is_visible_in_tree() if is_inside_tree() else visible)

func _sync_fx() -> void:
	if _fx.is_empty():
		return
	var base := global_transform if is_inside_tree() else transform
	var shown := is_visible_in_tree() if is_inside_tree() else visible
	for n in _fx:
		if not is_instance_valid(n):
			continue
		n.transform = base * (n.get_meta(FX_LOCAL, Transform3D.IDENTITY) as Transform3D)
		n.visible = shown and bool(n.get_meta(FX_WANT, true))

# ── helpers (shared geometry code, local space) ───────────────────────────────

## Local Y of the structure floor (scope y = 0) below the origin, for floor caustics of
## pieces whose origin sits up on the wall.
func _floor_y() -> float:
	var xf := to_scope()
	return (xf.affine_inverse() * Vector3(xf.origin.x, 0.0, xf.origin.z)).y

func _reserve_station(pos: Vector3, footprint: Vector2, height: float, local_axes := false) -> void:
	if local_axes:
		var outline := _rect_outline(Rect2(Vector2(pos.x, pos.z) - footprint * 0.5, footprint))
		var bounds := Rect2(outline[0], Vector2.ZERO)
		for p in outline:
			bounds = bounds.expand(p)
		_stations.append(bounds)
	else:
		var c := to_plan(pos)
		_stations.append(Rect2(c - footprint * 0.5, footprint))
	var h := maxf(height, 0.1)
	var body := StaticBody3D.new()
	# Footprints are authored in structure axes unless `local_axes` is requested.
	var basis := Basis.IDENTITY if local_axes else to_scope().basis.orthonormalized().inverse()
	body.transform = Transform3D(basis, pos + Vector3.UP * h * 0.5)
	var shape := BoxShape3D.new(); shape.size = Vector3(footprint.x, h, footprint.y)
	var col := CollisionShape3D.new(); col.shape = shape; body.add_child(col); add_child(body)

func _pool(pos: Vector3, tint: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	add_child(lamp)
	_pools.append({"light": lamp, "night": energy, "day": energy * 0.14})
	return lamp

func _glb_prop(parent: Node3D, path: String, pos: Vector3, yaw := 0.0, uniform_scale := 1.0, brass := false) -> Node3D:
	var preset := "brass_antique" if (brass or "candle" in path) else ("oak_aged" if ("stool" in path or "crate" in path or "chest" in path) else "walnut_varnish")
	return FurnitureCatalog.spawn_glb(parent, path, pos, yaw, uniform_scale, preset)

static func recipe_preset(recipe: String) -> String:
	if recipe in ["Cabinets/Bookshelf", "Cabinets/LinenCabinet", "Tables/ReceptionDesk", "Props/Screen"]:
		return "walnut_varnish"
	if recipe in ["Props/Stove", "Props/KitchenHood"]:
		return "iron_wrought"
	if recipe == "Props/Chalkboard":
		return "slate_honed"
	if recipe.begins_with("Lighting/"):
		return "brass_antique"
	if recipe == "Props/Schematic":
		return "linen_cream"
	if recipe == "Props/PocketWatch":
		return "brass_antique"
	if recipe == "Props/RulesBooklet":
		return "leather_oxblood"
	if recipe == "Cabinets/BedsideCabinet":
		return "walnut_varnish"
	return "oak_aged"

func _prop(parent: Node3D, recipe: String, pos: Vector3, yaw := 0.0, params := {}) -> Node3D:
	return FurnitureCatalog.spawn_recipe(parent, recipe, pos, yaw, params, recipe_preset(recipe))

static func pointed_arch_y(x_norm: float) -> float:
	var u := clampf(absf(x_norm), 0, 1)
	return CROWN_RISE * sqrt(maxf(0, 4.0 - pow(u + 1.0, 2)) / 3.0)

## Height of a pointed arch of half-span `half` (springing `spring`, rise `rise`) at offset
## `dz` from its centre; below the springing outside the span.
static func arch_y(dz: float, half: float, spring: float, rise: float) -> float:
	return spring + rise * pointed_arch_y(dz / half) / CROWN_RISE

## Pointed arch in the local YZ plane at depth x, centred on z = cz.
static func arch_curve(x: float, cz: float, half: float, spring: float, rise: float, steps := 16) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in steps + 1:
		var dz := lerpf(-half, half, float(i) / float(steps))
		pts.append(Vector3(x, arch_y(dz, half, spring, rise), cz + dz))
	return pts

## Wall face pierced by an arch: front and back faces from the arch up to `top`, plus the
## soffit joining them along the arch. x0 / x1 = the two faces.
static func pierced_face(st: SurfaceTool, curve: PackedVector3Array, top: float, x0: float, x1: float) -> void:
	var x_min := minf(x0, x1)
	var x_max := maxf(x0, x1)
	for i in range(1, curve.size()):
		var a := curve[i - 1]; var b := curve[i]
		# -X face (outward normal -X)
		var p0 := Vector3(x_min, a.y, a.z); var q0 := Vector3(x_min, b.y, b.z)
		var pt0 := Vector3(x_min, top, a.z); var qt0 := Vector3(x_min, top, b.z)
		_add_quad(st, p0, pt0, qt0, q0)
		# +X face (outward normal +X)
		var p1 := Vector3(x_max, a.y, a.z); var q1 := Vector3(x_max, b.y, b.z)
		var pt1 := Vector3(x_max, top, a.z); var qt1 := Vector3(x_max, top, b.z)
		_add_quad(st, p1, q1, qt1, pt1)
		# Arch soffit (facing down/into the opening)
		_add_quad(st, p0, q0, q1, p1)

## Ring in the local YZ plane at depth x (for roundels and foils).
static func yz_ring(x: float, c: Vector2, r: float, steps := 24) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in steps + 1:
		var a := TAU * float(i) / float(steps)
		pts.append(Vector3(x, c.y + sin(a) * r, c.x + cos(a) * r))
	return pts

## Normalised pointed-arch profile: 1 at the crown, 0 at the springing.
static func arch_shape(x_norm: float) -> float:
	return pointed_arch_y(x_norm) / CROWN_RISE

## Height of a quadripartite vault at normalised (nx across, nz along the bay), with the wall
## ribs over the side walls rising `lunette` of the full rise.
static func vault_height(nx: float, nz: float, spring := SPRING_H, rise := CROWN_RISE, lunette := LUNETTE) -> float:
	var transverse := arch_shape(nx)
	return spring + rise * (transverse + lunette * maxf(0, arch_shape(nz) - transverse))

## Wall face in the local YZ plane at depth x, from y0 to y1 over z0..z1, with holes. Each hole:
## {"z0", "z1", "bottom": float, "top": Callable(z) -> float}. Double-sided.
static func holed_face(st: SurfaceTool, x: float, z0: float, z1: float, y0: float, y1: float, holes: Array) -> void:
	var cuts := [z0, z1]
	for h: Dictionary in holes:
		cuts.append(h.z0); cuts.append(h.z1)
		var n := maxi(2, ceili((float(h.z1) - float(h.z0)) / 0.06))
		for i in range(1, n):
			cuts.append(lerpf(h.z0, h.z1, float(i) / n))
	cuts.sort()
	for i in range(1, cuts.size()):
		var za: float = cuts[i - 1]
		var zb: float = cuts[i]
		if zb - za < 1e-4 or za < z0 - 1e-4 or zb > z1 + 1e-4:
			continue
		var zm := (za + zb) * 0.5
		var hole: Dictionary = {}
		for h: Dictionary in holes:
			if zm > float(h.z0) and zm < float(h.z1):
				hole = h
				break
		if hole.is_empty():
			_yz_quad(st, x, za, zb, y0, y0, y1, y1)
		else:
			var b: float = hole.bottom
			var ta: float = hole.top.call(za)
			var tb: float = hole.top.call(zb)
			if b > y0:
				_yz_quad(st, x, za, zb, y0, y0, b, b)
			if ta < y1 or tb < y1:
				_yz_quad(st, x, za, zb, minf(ta, y1), minf(tb, y1), y1, y1)

## Single-sided quad in the YZ plane between z = za and zb, bottom ya0/yb0, top ya1/yb1.
## Faces -X when x < 0 and +X when x >= 0 to avoid back-to-back duplicate triangles and Z-fighting.
static func _yz_quad(st: SurfaceTool, x: float, za: float, zb: float, ya0: float, yb0: float, ya1: float, yb1: float) -> void:
	var a := Vector3(x, ya0, za); var b := Vector3(x, yb0, zb)
	var c := Vector3(x, yb1, zb); var d := Vector3(x, ya1, za)
	if x < 0.0:
		_add_quad(st, a, d, c, b)
	else:
		_add_quad(st, a, b, c, d)

## Reveal joining two outlines (same point count) at depths x0 and x1; `closed` also joins
## the last point back to the first (the sill of an arch_outline). Single-sided facing into the opening.
static func reveal(st: SurfaceTool, inner: PackedVector2Array, x0: float, outer: PackedVector2Array, x1: float, closed := true) -> void:
	if closed:
		inner = inner.duplicate(); inner.append(inner[0])
		outer = outer.duplicate(); outer.append(outer[0])
	var forward := x0 <= x1
	for i in range(1, inner.size()):
		var a := Vector3(x0, inner[i - 1].y, inner[i - 1].x); var b := Vector3(x0, inner[i].y, inner[i].x)
		var c := Vector3(x1, outer[i].y, outer[i].x); var d := Vector3(x1, outer[i - 1].y, outer[i - 1].x)
		if forward:
			_add_quad(st, a, b, c, d)
		else:
			_add_quad(st, d, c, b, a)

## Outline (z, y) of a pointed opening: up the left jamb, over the arch, down the right jamb.
static func arch_outline(cz: float, half: float, sill: float, spring: float, rise: float, steps := 16) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(cz - half, sill)])
	for i in steps + 1:
		var dz := lerpf(-half, half, float(i) / steps)
		out.append(Vector2(cz + dz, arch_y(dz, half, spring, rise)))
	out.append(Vector2(cz + half, sill))
	return out

## Hole description for holed_face() matching arch_outline().
static func arch_hole(cz: float, half: float, sill: float, spring: float, rise: float) -> Dictionary:
	return {"z0": cz - half, "z1": cz + half, "bottom": sill,
		"top": func(z: float) -> float: return arch_y(clampf(z - cz, -half, half), half, spring, rise)}

func _make_stained_glass_mat(tex: Texture2D, fallback: Color, emit_gain: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = StainedGlassShader
	m.set_shader_parameter("glass_tex", tex)
	m.set_shader_parameter("has_tex", tex != null)
	m.set_shader_parameter("fallback_color", fallback)
	m.set_shader_parameter("emit_gain", maxf(emit_gain, 0.45))
	_glass_mats.append(m)
	return m

func _build_glass_glow_quad(parent: Node3D, center: Vector3, u_vec: Vector3, v_vec: Vector3, normal: Vector3, tex: Texture2D, fallback: Color, uv_rect: Vector4, base_strength: float, is_circular: float, quad_name: String) -> void:
	var m := ShaderMaterial.new()
	m.shader = StainedGlassGlowShader
	m.render_priority = 104
	m.set_shader_parameter("glass_tex", tex)
	m.set_shader_parameter("has_tex", tex != null)
	m.set_shader_parameter("fallback_color", fallback)
	m.set_shader_parameter("uv_rect", uv_rect)
	m.set_shader_parameter("glow_strength", 0.0)
	m.set_shader_parameter("is_circular", is_circular)
	m.set_meta("base_strength", base_strength)
	_glow_mats.append(m)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hu := u_vec * 0.5
	var hv := v_vec * 0.5
	_add_uv_quad(st, center - hu - hv, center + hu - hv, center + hu + hv, center - hu + hv, Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), Vector2(0.0, 0.0), normal)
	var inst := MeshInstance3D.new()
	inst.name = quad_name
	inst.mesh = st.commit()
	inst.material_override = m
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	inst.set_meta(NO_PICK, true)
	parent.add_child(inst)
	if "Caustic" in quad_name:
		_fx_marked.append(inst)

func _build_tyndall_beam(parent: Node3D, origin: Vector3, dir: Vector3, start_r: float, end_r: float, length: float, tex: Texture2D, fallback: Color, uv_rect: Vector4, base_intensity: float, beam_name: String) -> void:
	var n_dir := dir.normalized()
	var ref_up := Vector3.UP if absf(n_dir.y) < 0.92 else Vector3.RIGHT
	var side := n_dir.cross(ref_up).normalized()
	var up := side.cross(n_dir).normalized()
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = StainedGlassBeamShader
	cone_mat.render_priority = 105
	cone_mat.set_shader_parameter("stained_tex", tex)
	cone_mat.set_shader_parameter("has_tex", tex != null)
	cone_mat.set_shader_parameter("fallback_color", fallback)
	cone_mat.set_shader_parameter("uv_rect", uv_rect)
	cone_mat.set_shader_parameter("beam_intensity", base_intensity)
	cone_mat.set_shader_parameter("radial_wrap", 1.0)
	cone_mat.set_meta("base_intensity", base_intensity)
	_beam_mats.append(cone_mat)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 12
	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var d0 := side * cos(TAU * u0) + up * sin(TAU * u0)
		var d1 := side * cos(TAU * u1) + up * sin(TAU * u1)
		_add_uv_quad(st, origin + d0 * start_r, origin + d1 * start_r, origin + n_dir * length + d1 * end_r, origin + n_dir * length + d0 * end_r,
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), (d0 + d1).normalized())
	var cone := MeshInstance3D.new()
	cone.name = beam_name
	cone.mesh = st.commit()
	cone.material_override = cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cone.set_meta(NO_PICK, true)
	parent.add_child(cone)
	_fx_marked.append(cone)
	var rib_mat := cone_mat.duplicate() as ShaderMaterial
	rib_mat.set_shader_parameter("radial_wrap", 0.0)
	rib_mat.set_shader_parameter("beam_intensity", base_intensity * 0.65)
	rib_mat.set_meta("base_intensity", base_intensity * 0.65)
	_beam_mats.append(rib_mat)
	var rst := SurfaceTool.new()
	rst.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: Vector3 in [side, up]:
		var n := axis.cross(n_dir).normalized()
		_add_uv_quad(rst, origin - axis * start_r * 0.9, origin + axis * start_r * 0.9, origin + n_dir * length + axis * end_r * 0.9, origin + n_dir * length - axis * end_r * 0.9,
			Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), n)
	var ribs := MeshInstance3D.new()
	ribs.name = beam_name + "_Core"
	ribs.mesh = rst.commit()
	ribs.material_override = rib_mat
	ribs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribs.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ribs.set_meta(NO_PICK, true)
	parent.add_child(ribs)
	_fx_marked.append(ribs)

## A spot light aimed along dir (works before the piece is in the tree).
func _aimed_spot(parent: Node3D, pos: Vector3, dir: Vector3) -> SpotLight3D:
	var spot := SpotLight3D.new()
	spot.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), pos)
	parent.add_child(spot)
	return spot

func _commit_mesh(st: SurfaceTool, m: Material, mesh_name: String, parent: Node3D = null) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = mesh_name
	inst.mesh = st.commit()
	inst.material_override = m
	inst.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	(self if parent == null else parent).add_child(inst)
	return inst

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

static func _add_uv_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2, n: Vector3) -> void:
	_add_uv_tri(st, a, b, c, uva, uvb, uvc, n)
	_add_uv_tri(st, a, c, d, uva, uvc, uvd, n)

static func _add_uv_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, n: Vector3) -> void:
	st.set_normal(n); st.set_uv(uva); st.add_vertex(a)
	st.set_normal(n); st.set_uv(uvb); st.add_vertex(b)
	st.set_normal(n); st.set_uv(uvc); st.add_vertex(c)

static func _sweep_rib(st: SurfaceTool, path: PackedVector3Array, r: float) -> void:
	if path.size() < 2:
		return
	var sides := 6
	var rings: Array = []
	var prev_side := Vector3.ZERO
	for i in path.size():
		var p_prev := path[maxi(i - 1, 0)]
		var p_next := path[mini(i + 1, path.size() - 1)]
		var t := (p_next - p_prev).normalized()
		if t.length_squared() < 1e-6:
			t = Vector3.UP
		var ref := Vector3.UP if absf(t.y) < 0.92 else Vector3.RIGHT
		var side := t.cross(ref).normalized()
		if prev_side.length_squared() > 0.01 and prev_side.dot(side) < 0.0:
			side = -side
		prev_side = side
		var up := side.cross(t).normalized()
		var ring: Array = []
		for k in sides:
			var ang := TAU * float(k) / float(sides)
			ring.append(path[i] + (side * cos(ang) + up * sin(ang)) * r)
		rings.append(ring)
	for i in path.size() - 1:
		for k in sides:
			var kn := (k + 1) % sides
			_add_quad(st, rings[i][k], rings[i][kn], rings[i + 1][kn], rings[i + 1][k])

static func _box(parent: Node3D, p: Vector3, sz: Vector3, m: Material) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	inst.mesh = b
	inst.position = p
	inst.material_override = m
	inst.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(inst)
	return inst

## Axis-aligned plan rectangle (local XZ) → plan-space outline.
func _rect_outline(local: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(local.position.x, 0, local.position.y)), to_plan(Vector3(local.end.x, 0, local.position.y)),
		to_plan(Vector3(local.end.x, 0, local.end.y)), to_plan(Vector3(local.position.x, 0, local.end.y))])
