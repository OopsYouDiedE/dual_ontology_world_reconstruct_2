@tool
class_name F08FloorPlazaAndSublevelsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F08 · 十字玻璃拱廊街（S02-02，40×40×20m）— E0 十字步行街黑白菱形拼花地砖、中央八角广场与 S-03 黄铜罗盘、
## 南翼玻璃地板下暗渠槽、E-1 十字地下货运管廊与中央干式下沉庭院（14°石砌回升坡）、以及四翼 3.5m 高商铺橱窗与双开店门。

const F08Mat := preload("res://levels/liminal_64/batch_01/f08/F08Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(40.0, 0.0, 0.0)),
		to_plan(Vector3(40.0, 0.0, 40.0)),
		to_plan(Vector3(0.0, 0.0, 40.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"walnut": F08Mat.dark_bronze_walnut(),
		"terrazzo": F08Mat.dark_terrazzo(),
		"limestone": F08Mat.warm_limestone(),
		"marble": F08Mat.carrara_marble(),
		"brass": F08Mat.brass_porcelain(),
		"porcelain": F08Mat.porcelain_sign(),
		"iron": F08Mat.riveted_iron(),
		"glass": F08Mat.arcade_glass(),
		"fog_glass": F08Mat.fogged_glass(),
		"water": F08Mat.canal_water(),
		"amber_on": F08Mat.amber_prism_glow(true),
		"amber_off": F08Mat.amber_prism_glow(false),
		"lamp": F08Mat.gaslight_globe(),
	}

	_build_e0_cruciform_streets_and_plaza(mats)
	_build_central_brass_compass(mats)
	_build_south_glass_floor_canal(mats)
	_build_em1_sublevel_and_sunken_court(mats)
	_build_four_wing_shopfronts(mats)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(node_name: String, parent: Node3D = null) -> Node3D:
	var g := Node3D.new()
	g.name = node_name
	if parent == null:
		g.set_meta(GENERATED_META, true)
		add_child(g)
	else:
		parent.add_child(g)
	return g

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 20, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = radial_segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_torus(parent: Node3D, node_name: String, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 28
	tm.ring_segments = 10
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_walkable_slab(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.add_to_group(&"walkable")
	parent.add_child(sb)

	_add_box(sb, "Mesh", size, Vector3.ZERO, mat, Vector3.ZERO, cast_shadow)

	var col := CollisionShape3D.new()
	col.name = "Col"
	var bx := BoxShape3D.new()
	bx.size = size
	col.shape = bx
	sb.add_child(col)
	return sb

# ── 1. E0 Cruciform Streets, Octagonal Plaza & Diamond Parquet Tiles ─────────

func _build_e0_cruciform_streets_and_plaza(mats: Dictionary) -> void:
	var grp := _make_group("E0_CruciformStreetsAndPlaza")

	# Structural base slabs for the 4 street wings (leaving South canal slot x=18.5..21.5, z=26..38 open)
	# North wing (x=16..24, z=0..13.5)
	_add_walkable_slab(grp, "Slab_NorthWing", Vector3(8.0, 0.50, 13.5), Vector3(20.0, -0.25, 6.75), mats["terrazzo"])
	# West wing (x=0..13.5, z=16..24)
	_add_walkable_slab(grp, "Slab_WestWing", Vector3(13.5, 0.50, 8.0), Vector3(6.75, -0.25, 20.0), mats["terrazzo"])
	# East wing (x=26.5..40, z=16..24)
	_add_walkable_slab(grp, "Slab_EastWing", Vector3(13.5, 0.50, 8.0), Vector3(33.25, -0.25, 20.0), mats["terrazzo"])
	# South wing flanking strips around the glass-floor canal (x=16..18.5 & 21.5..24, plus end threshold z=38..40)
	_add_walkable_slab(grp, "Slab_SouthWing_W", Vector3(2.5, 0.50, 12.0), Vector3(17.25, -0.25, 32.0), mats["terrazzo"])
	_add_walkable_slab(grp, "Slab_SouthWing_E", Vector3(2.5, 0.50, 12.0), Vector3(22.75, -0.25, 32.0), mats["terrazzo"])
	_add_walkable_slab(grp, "Slab_SouthWing_CapS", Vector3(8.0, 0.50, 2.0), Vector3(20.0, -0.25, 39.0), mats["terrazzo"])

	# Carrara marble curb borders along all 4 wings
	_add_box(grp, "Curb_N_W", Vector3(0.45, 0.04, 13.5), Vector3(16.22, 0.01, 6.75), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "Curb_N_E", Vector3(0.45, 0.04, 13.5), Vector3(23.78, 0.01, 6.75), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "Curb_S_W", Vector3(0.45, 0.04, 14.0), Vector3(16.22, 0.01, 33.0), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "Curb_S_E", Vector3(0.45, 0.04, 14.0), Vector3(23.78, 0.01, 33.0), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "Curb_W_N", Vector3(13.5, 0.04, 0.45), Vector3(6.75, 0.01, 16.22), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "Curb_W_S", Vector3(13.5, 0.04, 0.45), Vector3(6.75, 0.01, 23.78), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "Curb_E_N", Vector3(13.5, 0.04, 0.45), Vector3(33.25, 0.01, 16.22), mats["marble"], Vector3.ZERO, false)
	_add_box(grp, "Curb_E_S", Vector3(13.5, 0.04, 0.45), Vector3(33.25, 0.01, 23.78), mats["marble"], Vector3.ZERO, false)

	# Central Octagonal Plaza Ring (R_in = 4.3m .. R_out = 7.4m, bypassing central sunken court R=4.2m)
	var r_in := 4.30
	var r_out := 7.40
	var r_mid := (r_in + r_out) * 0.5
	var ring_w := r_out - r_in
	var seg_ang := TAU / 8.0
	for i in range(8):
		var a := seg_ang * float(i) + seg_ang * 0.5
		var yaw := -rad_to_deg(a)
		var chord := 2.0 * r_mid * tan(seg_ang * 0.5) + 0.55
		var pos := Vector3(20.0 + cos(a) * r_mid, -0.25, 20.0 + sin(a) * r_mid)
		_add_walkable_slab(grp, "OctPlazaRing_%d" % i, Vector3(ring_w, 0.50, chord), pos, mats["marble"] if (i % 2 == 0) else mats["terrazzo"], Vector3(0.0, yaw, 0.0))
		# Inner Carrara coping rim bordering the sunken court opening
		var rim_pos := Vector3(20.0 + cos(a) * (r_in + 0.16), 0.04, 20.0 + sin(a) * (r_in + 0.16))
		_add_box(grp, "OctCourtCoping_%d" % i, Vector3(0.32, 0.08, 2.0 * r_in * tan(seg_ang * 0.5) + 0.14),
			rim_pos, mats["marble"], Vector3(0.0, yaw, 0.0), false)

	# Four cardinal limestone bridge piers & walkways spanning across the sunken court to the central compass turntable
	var bridge_dirs: Array[Dictionary] = [
		{"tag": "N", "pos": Vector3(20.0, -0.25, 16.55), "pier": Vector3(20.0, -2.0, 16.55), "size": Vector3(2.4, 0.50, 2.3)},
		{"tag": "S", "pos": Vector3(20.0, -0.25, 23.45), "pier": Vector3(20.0, -2.0, 23.45), "size": Vector3(2.4, 0.50, 2.3)},
		{"tag": "W", "pos": Vector3(16.55, -0.25, 20.0), "pier": Vector3(16.55, -2.0, 20.0), "size": Vector3(2.3, 0.50, 2.4)},
		{"tag": "E", "pos": Vector3(23.45, -0.25, 20.0), "pier": Vector3(23.45, -2.0, 20.0), "size": Vector3(2.3, 0.50, 2.4)},
	]
	for bd in bridge_dirs:
		_add_walkable_slab(grp, "CompassBridge_%s" % bd["tag"], bd["size"], bd["pos"], mats["marble"])
		_add_box(grp, "BridgePier_%s" % bd["tag"], Vector3(1.1, 3.6, 1.1), bd["pier"], mats["limestone"])

	# Batched 45-degree black & white diamond parquet tiles across the 4 street wings
	_build_diamond_tiles_multimesh(grp, mats)

func _build_diamond_tiles_multimesh(parent: Node3D, mats: Dictionary) -> void:
	var light_xforms: Array[Transform3D] = []
	var dark_xforms: Array[Transform3D] = []
	var rot45 := Basis(Vector3.UP, PI * 0.25)
	var step := 1.45

	# North, West, East wings (x/z grids)
	for ix in range(4):
		var tx := 17.8 + float(ix) * step
		for iz in range(9):
			var tz := 0.8 + float(iz) * step
			var xf := Transform3D(rot45, Vector3(tx, 0.012, tz))
			if (ix + iz) % 2 == 0:
				light_xforms.append(xf)
			else:
				dark_xforms.append(xf)

	for ix in range(9):
		var tx_w := 0.8 + float(ix) * step
		var tx_e := 27.2 + float(ix) * step
		for iz in range(4):
			var tz := 17.8 + float(iz) * step
			var xf_w := Transform3D(rot45, Vector3(tx_w, 0.012, tz))
			var xf_e := Transform3D(rot45, Vector3(tx_e, 0.012, tz))
			if (ix + iz) % 2 == 0:
				light_xforms.append(xf_w)
				dark_xforms.append(xf_e)
			else:
				dark_xforms.append(xf_w)
				light_xforms.append(xf_e)

	for pair_idx in range(2):
		var list: Array[Transform3D] = light_xforms if pair_idx == 0 else dark_xforms
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3(0.96, 0.02, 0.96)
		mm.mesh = bm
		mm.instance_count = list.size()
		for i in range(list.size()):
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "DiamondTiles_%s" % ("Marble" if pair_idx == 0 else "Terrazzo")
		mmi.multimesh = mm
		mmi.material_override = mats["marble"] if pair_idx == 0 else mats["terrazzo"]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)

# ── 2. Central (20, 0.04, 20) Brass Compass Landmark (S-03 Fixed Point) ──────

func _build_central_brass_compass(mats: Dictionary) -> void:
	var grp := _make_group("CentralBrassCompass_S03")
	grp.position = Vector3(20.0, 0.0, 20.0)

	# Walkable central pedestal platform (R = 2.6m, supported down to E-1 court)
	var sb := StaticBody3D.new()
	sb.name = "CompassPlatformBody"
	sb.add_to_group(&"walkable")
	grp.add_child(sb)
	_add_cyl(sb, "PlatformDrum", 2.60, 2.70, 0.50, Vector3(0.0, -0.25, 0.0), mats["marble"], Vector3.ZERO, 24)
	_add_cyl(sb, "SupportPedestal", 1.85, 2.15, 3.60, Vector3(0.0, -2.25, 0.0), mats["limestone"], Vector3.ZERO, 20)
	var col := CollisionShape3D.new()
	col.name = "ColCompassDeck"
	var cyl_shape := CylinderShape3D.new()
	cyl_shape.radius = 2.60
	cyl_shape.height = 0.50
	col.shape = cyl_shape
	col.position = Vector3(0.0, -0.25, 0.0)
	sb.add_child(col)

	# Large brass compass rose inlay at y = 0.04m (Variant C: glowing S-03 highlight)
	var is_var_c := (variant_mode == 2)
	var star_mat: Material = mats["amber_on"] if is_var_c else mats["brass"]

	_add_torus(grp, "CompassOuterRing", 2.28, 2.48, Vector3(0.0, 0.04, 0.0), mats["brass"])
	_add_torus(grp, "CompassInnerRing", 1.12, 1.28, Vector3(0.0, 0.045, 0.0), star_mat)
	_add_cyl(grp, "CompassCenterBoss", 0.42, 0.48, 0.08, Vector3(0.0, 0.04, 0.0), star_mat, Vector3.ZERO, 20, false)

	# 8-point compass rose star rays (4 cardinal long rays + 4 intercardinal shorter rays)
	for i in range(8):
		var a := float(i) * 45.0
		var is_cardinal := (i % 2 == 0)
		var ray_len := 4.45 if is_cardinal else 3.10
		var ray_w := 0.24 if is_cardinal else 0.14
		_add_box(grp, "CompassRay_%d" % i, Vector3(ray_w, 0.04, ray_len),
			Vector3(0.0, 0.045, 0.0), star_mat if is_cardinal else mats["brass"], Vector3(0.0, a, 0.0), false)

	# 4 porcelain cardinal plaques (N / E / S / W)
	for ci in range(4):
		var a := float(ci) * PI * 0.5
		_add_box(grp, "CardinalPlaque_%d" % ci, Vector3(0.42, 0.03, 0.42),
			Vector3(sin(a) * 2.02, 0.045, -cos(a) * 2.02), mats["porcelain"], Vector3.ZERO, false)

# ── 3. South Wing Glass-Floor Under-Canal (x=18.5..21.5, z=26..38, d=1.8m) ───

func _build_south_glass_floor_canal(mats: Dictionary) -> void:
	var grp := _make_group("SouthWingGlassCanal")
	var cx := 20.0
	var z_mid := 32.0
	var canal_len := 12.0
	var is_var_b := (variant_mode == 1)

	# 1.8m-deep limestone canal bed and retaining walls
	_add_box(grp, "CanalBed", Vector3(3.4, 0.30, canal_len + 0.4), Vector3(cx, -1.85, z_mid), mats["limestone"])
	_add_box(grp, "CanalWall_W", Vector3(0.32, 1.85, canal_len), Vector3(18.35, -0.92, z_mid), mats["limestone"])
	_add_box(grp, "CanalWall_E", Vector3(0.32, 1.85, canal_len), Vector3(21.65, -0.92, z_mid), mats["limestone"])
	_add_box(grp, "CanalBulkhead_N", Vector3(3.4, 1.85, 0.32), Vector3(cx, -0.92, 25.85), mats["limestone"])
	_add_box(grp, "CanalBulkhead_S", Vector3(3.4, 1.85, 0.32), Vector3(cx, -0.92, 38.15), mats["limestone"])

	# Canal water surface (SHADOW_CASTING_SETTING_OFF)
	var water_y := -0.42 if is_var_b else -0.72
	_add_box(grp, "CanalWaterSurface", Vector3(2.96, 0.08, canal_len - 0.1),
		Vector3(cx, water_y, z_mid), mats["water"], Vector3.ZERO, false)

	# Variant B glowing underwater channel guide strips along both canal ledges
	var strip_mat: Material = mats["amber_on"] if is_var_b else mats["amber_off"]
	_add_box(grp, "CanalGlowStrip_W", Vector3(0.10, 0.12, canal_len - 0.6), Vector3(18.60, -0.26, z_mid), strip_mat, Vector3.ZERO, false)
	_add_box(grp, "CanalGlowStrip_E", Vector3(0.10, 0.12, canal_len - 0.6), Vector3(21.40, -0.26, z_mid), strip_mat, Vector3.ZERO, false)

	# Cast-iron structural subframe + brass trim + 6 shadowless glass floor panels + walkable collider
	_add_box(grp, "GlassRim_W", Vector3(0.14, 0.12, canal_len), Vector3(18.52, -0.04, z_mid), mats["brass"])
	_add_box(grp, "GlassRim_E", Vector3(0.14, 0.12, canal_len), Vector3(21.48, -0.04, z_mid), mats["brass"])
	for bi in range(7):
		var bz := 26.0 + float(bi) * 2.0
		_add_box(grp, "GlassCrossBeam_%d" % bi, Vector3(3.0, 0.14, 0.14), Vector3(cx, -0.07, bz), mats["iron"])
		if bi < 6:
			_add_box(grp, "GlassFloorPanel_%d" % bi, Vector3(2.86, 0.06, 1.86),
				Vector3(cx, -0.02, bz + 1.0), mats["glass"], Vector3.ZERO, false)

	var sb := StaticBody3D.new()
	sb.name = "GlassFloorWalkableCollider"
	sb.add_to_group(&"walkable")
	grp.add_child(sb)
	var col := CollisionShape3D.new()
	col.name = "ColGlassFloor"
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.0, 0.12, canal_len)
	col.shape = bx
	col.position = Vector3(cx, -0.06, z_mid)
	sb.add_child(col)

# ── 4. E-1(-4m) Cruciform Freight Sublevel, Sunken Court & 14-deg Stone Ramp ─

func _build_em1_sublevel_and_sunken_court(mats: Dictionary) -> void:
	var grp := _make_group("Em1_FreightCorridorAndSunkenCourt")

	# Cruciform underground freight gallery slabs at y = -4.0m (walkable)
	_add_walkable_slab(grp, "Em1_Floor_EW", Vector3(38.0, 0.60, 6.0), Vector3(20.0, -4.30, 20.0), mats["terrazzo"])
	_add_walkable_slab(grp, "Em1_Floor_N", Vector3(6.0, 0.60, 16.0), Vector3(20.0, -4.30, 9.0), mats["terrazzo"])
	_add_walkable_slab(grp, "Em1_Floor_S", Vector3(6.0, 0.60, 16.0), Vector3(20.0, -4.30, 31.0), mats["terrazzo"])

	# Freight gallery side retaining walls (6m wide passages)
	_add_box(grp, "Em1_Wall_WN", Vector3(13.5, 3.8, 0.60), Vector3(7.75, -2.1, 16.7), mats["limestone"])
	_add_box(grp, "Em1_Wall_WS", Vector3(13.5, 3.8, 0.60), Vector3(7.75, -2.1, 23.3), mats["limestone"])
	_add_box(grp, "Em1_Wall_EN", Vector3(13.5, 3.8, 0.60), Vector3(32.25, -2.1, 16.7), mats["limestone"])
	_add_box(grp, "Em1_Wall_ES", Vector3(13.5, 3.8, 0.60), Vector3(32.25, -2.1, 23.3), mats["limestone"])
	_add_box(grp, "Em1_Wall_NW", Vector3(0.60, 3.8, 13.5), Vector3(16.7, -2.1, 7.75), mats["limestone"])
	_add_box(grp, "Em1_Wall_NE", Vector3(0.60, 3.8, 13.5), Vector3(23.3, -2.1, 7.75), mats["limestone"])

	# Central Dry Sunken Courtyard (R = 4.2m wall ring + 1.2m stepped planter landing buffer)
	var court_segs := 8
	var seg_ang := TAU / float(court_segs)
	for i in range(court_segs):
		var a := seg_ang * float(i) + seg_ang * 0.5
		var yaw := -rad_to_deg(a)
		# Only place full perimeter wall on intercardinal faces so cardinal freight tunnels stay open
		var r_wall := 4.25
		var chord := 2.0 * r_wall * tan(seg_ang * 0.5) + 0.16
		_add_box(grp, "SunkenCourtWall_%d" % i, Vector3(0.45, 3.8, chord),
			Vector3(20.0 + cos(a) * r_wall, -2.1, 20.0 + sin(a) * r_wall), mats["limestone"], Vector3(0.0, yaw, 0.0))

		# 1.2m wide 2-step terraced planter cushion band around the courtyard base (walkable fall buffer)
		var r_p1 := 3.55
		var r_p2 := 3.00
		_add_walkable_slab(grp, "PlanterStepHigh_%d" % i, Vector3(0.65, 0.85, 2.0 * r_p1 * tan(seg_ang * 0.5) + 0.12),
			Vector3(20.0 + cos(a) * r_p1, -3.575, 20.0 + sin(a) * r_p1), mats["limestone"], Vector3(0.0, yaw, 0.0))
		_add_walkable_slab(grp, "PlanterStepLow_%d" % i, Vector3(0.60, 0.42, 2.0 * r_p2 * tan(seg_ang * 0.5) + 0.12),
			Vector3(20.0 + cos(a) * r_p2, -3.79, 20.0 + sin(a) * r_p2), mats["marble"], Vector3(0.0, yaw, 0.0))

	# 14-degree stone return ramp ascending from E-1(-4.0m) to E0(0.0m) along West wing north edge
	# Rise = 4.0m, Horizontal run = 16.0m -> atan(4/16) = 14.036 deg, slope length = sqrt(256+16) = 16.492m
	var ramp_len := 16.492
	var ramp_angle := rad_to_deg(atan2(4.0, 16.0))
	_add_walkable_slab(grp, "StoneReturnRamp_14deg", Vector3(ramp_len, 0.45, 2.20),
		Vector3(10.0, -2.22, 18.2), mats["terrazzo"], Vector3(0.0, 0.0, -ramp_angle))
	# Dwarf limestone ramp parapet curb
	_add_box(grp, "RampParapet_S", Vector3(ramp_len, 0.75, 0.24),
		Vector3(10.0, -1.65, 19.35), mats["limestone"], Vector3(0.0, 0.0, -ramp_angle))

# ── 5. Four-Wing 3.5m Walnut & Bronze Shopfronts + Double Glass Doors ────────

func _build_four_wing_shopfronts(mats: Dictionary) -> void:
	var grp := _make_group("FourWingShopfronts")
	var is_var_c := (variant_mode == 2)

	# 4 wings x 2 sides x 3 bays (4.0m bay width, 3.5m height)
	# Wing definitions: axis, fixed_coord_sideA, fixed_coord_sideB, bay_centers, yawA, yawB, is_south
	var wings: Array[Dictionary] = [
		{"name": "N", "axis": "Z", "xA": 15.85, "xB": 24.15, "bays": [2.2, 6.4, 10.6], "yawA": 90.0, "yawB": -90.0, "is_south": false},
		{"name": "S", "axis": "Z", "xA": 15.85, "xB": 24.15, "bays": [28.4, 32.6, 36.8], "yawA": 90.0, "yawB": -90.0, "is_south": true},
		{"name": "W", "axis": "X", "xA": 15.85, "xB": 24.15, "bays": [2.2, 6.4, 10.6], "yawA": 0.0, "yawB": 180.0, "is_south": false},
		{"name": "E", "axis": "X", "xA": 15.85, "xB": 24.15, "bays": [28.4, 32.6, 36.8], "yawA": 0.0, "yawB": 180.0, "is_south": false},
	]

	for w in wings:
		var w_name: String = w["name"]
		var axis: String = w["axis"]
		var is_south: bool = w["is_south"]
		var glass_mat: Material = mats["fog_glass"] if (is_var_c and is_south) else mats["glass"]
		var door_ajar_deg: float = 18.0 if (is_var_c and not is_south) else 0.0
		var bays: Array = w["bays"]

		for side_idx in range(2):
			var fixed_c: float = w["xA"] if side_idx == 0 else w["xB"]
			var yaw: float = w["yawA"] if side_idx == 0 else w["yawB"]
			var s_tag := "A" if side_idx == 0 else "B"

			for bi in range(bays.size()):
				var bc: float = float(bays[bi])
				var pos := Vector3(fixed_c, 0.0, bc) if axis == "Z" else Vector3(bc, 0.0, fixed_c)
				_build_single_shopfront_bay(grp, "Shop_%s_%s_%d" % [w_name, s_tag, bi], pos, yaw, glass_mat, door_ajar_deg, mats)

func _build_single_shopfront_bay(parent: Node3D, node_name: String, pos: Vector3, yaw_deg: float, glass_mat: Material, door_ajar_deg: float, mats: Dictionary) -> void:
	var bay := _make_group(node_name, parent)
	bay.position = pos
	bay.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

	# 3.8m wide x 3.5m high walnut & dark-bronze arcade shopfront frame (local +Z faces into street)
	_add_box(bay, "Pilaster_L", Vector3(0.28, 3.50, 0.34), Vector3(-1.82, 1.75, 0.0), mats["walnut"])
	_add_box(bay, "Pilaster_R", Vector3(0.28, 3.50, 0.34), Vector3(1.82, 1.75, 0.0), mats["walnut"])
	_add_box(bay, "CorniceHeader", Vector3(4.02, 0.42, 0.44), Vector3(0.0, 3.30, 0.04), mats["walnut"])
	_add_box(bay, "BrassSignTrim", Vector3(3.60, 0.08, 0.08), Vector3(0.0, 3.06, 0.22), mats["brass"], Vector3.ZERO, false)
	_add_box(bay, "PorcelainShopSign", Vector3(2.20, 0.28, 0.04), Vector3(0.0, 3.30, 0.27), mats["porcelain"], Vector3.ZERO, false)

	# Flanking showcase display windows (left x=-1.20, right x=+1.20) with low walnut stallrisers
	for sx: float in [-1.20, 1.20]:
		var st := "L" if sx < 0.0 else "R"
		_add_box(bay, "Stallriser_%s" % st, Vector3(0.96, 0.72, 0.24), Vector3(sx, 0.36, 0.0), mats["walnut"])
		_add_box(bay, "BrassSill_%s" % st, Vector3(0.98, 0.06, 0.28), Vector3(sx, 0.74, 0.02), mats["brass"], Vector3.ZERO, false)
		_add_box(bay, "ShowcaseGlass_%s" % st, Vector3(0.92, 2.26, 0.04), Vector3(sx, 1.90, 0.04), glass_mat, Vector3.ZERO, false)

	# Dark recessed shop interior backing behind doorway (so ajar doors reveal a dark liminal gap)
	_add_box(bay, "ShopDarkInteriorBack", Vector3(3.50, 3.10, 0.14), Vector3(0.0, 1.55, -0.58), mats["iron"], Vector3.ZERO, false)

	# Double glass shop doors in center (width 1.40m = 2 x 0.68m leaves, height 2.45m)
	for side_d in range(2):
		var hinge_x := -0.70 if side_d == 0 else 0.70
		var leaf_sign := 1.0 if side_d == 0 else -1.0
		var d_pivot := _make_group("DoorLeaf_%s" % ("L" if side_d == 0 else "R"), bay)
		d_pivot.position = Vector3(hinge_x, 0.0, 0.02)
		# Variant C N/W/E doors crack slightly open into the dark shop interior
		d_pivot.rotation_degrees = Vector3(0.0, leaf_sign * door_ajar_deg, 0.0)
		var cx := leaf_sign * 0.34
		_add_box(d_pivot, "DoorFrameBot", Vector3(0.68, 0.62, 0.07), Vector3(cx, 0.31, 0.0), mats["walnut"])
		_add_box(d_pivot, "DoorFrameTop", Vector3(0.68, 0.22, 0.07), Vector3(cx, 2.34, 0.0), mats["walnut"])
		_add_box(d_pivot, "DoorStileOuter", Vector3(0.10, 2.45, 0.07), Vector3(leaf_sign * 0.05, 1.225, 0.0), mats["walnut"])
		_add_box(d_pivot, "DoorStileInner", Vector3(0.10, 2.45, 0.07), Vector3(leaf_sign * 0.63, 1.225, 0.0), mats["walnut"])
		_add_box(d_pivot, "DoorGlass", Vector3(0.48, 1.62, 0.03), Vector3(cx, 1.42, 0.0), glass_mat, Vector3.ZERO, false)
		_add_cyl(d_pivot, "BrassHandle", 0.025, 0.025, 0.36, Vector3(leaf_sign * 0.56, 1.12, 0.07), mats["brass"], Vector3.ZERO, 8, false)
	# Transom fanlight glass above double doors
	_add_box(bay, "DoorTransomBar", Vector3(1.44, 0.10, 0.14), Vector3(0.0, 2.48, 0.02), mats["walnut"])
	_add_box(bay, "DoorTransomGlass", Vector3(1.40, 0.48, 0.03), Vector3(0.0, 2.77, 0.02), glass_mat, Vector3.ZERO, false)
