@tool
class_name F22HingedRampsAndSuspensionBridgeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F22 · 可沉降模块化浮桥与木桩码头网（S09-07，32×40×12m）SA-05 组合构件：
## 1. 跨航道人行悬索桥（Z=20.0m，标高 E1=+4.0m），连接西码头、中央灯标塔与东货栈悬挑廊（浮桥全沉时高位闭环零软锁）；
## 2. 货栈外挂 23° 木折坡（E0↔E1↔E2 全高连通）与北/东/西码头 22° 落水登岸木坡；
## 3. 潮位铰接引桥（随变体俯仰并严格钳制 <= 28°），配防夹搭板、麻绳栏杆（留 1.5m 断口绳头垂水）与浅白踩痕路标；
## 4. 三变体（A_Canonical / B_HighTideW3 / C_HalfSunkBypass），全量 F22Materials，真实碰撞（walkable 组）。

const F22MaterialsScript = preload("res://levels/liminal_64/batch_03/f22/F22Materials.gd")

@export_enum("A_Canonical", "B_HighTideW3", "C_HalfSunkBypass")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 32.0
const AREA_L := 40.0
const E_BED := -4.0
const E0 := 0.0
const E1 := 4.0
const E2 := 8.0


func shape_key() -> Array:
	return [variant_mode]


func plan_kind() -> String:
	return "assembly"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(AREA_W, 0.0),
		Vector2(AREA_W, AREA_L),
		Vector2(0.0, AREA_L),
	])


func rebuild() -> void:
	_clear_generated_children()
	var root := Node3D.new()
	root.name = "F22HingedRampsAndSuspensionBridgeRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_suspension_bridge_and_beacon_tower(root)
	_build_warehouse_cantilever_galleries(root)
	_build_external_23deg_timber_switchbacks(root)
	_build_22deg_water_climbout_ramps(root)
	_build_tidal_hinged_gangways(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F22Materials，可走面入 walkable 组）
# =============================================================================

func _add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	walkable: bool = false,
	cast_shadow: bool = true,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)

	if walkable:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.position = pos
		if rot_deg != Vector3.ZERO:
			body.rotation_degrees = rot_deg
		body.add_to_group("walkable")
		body.set_meta(GENERATED_META, true)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		parent.add_child(body)
	return mi


func _add_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)
	return mi


func _add_pile(parent: Node3D, node_name: String, x: float, z: float, top_y: float, radius: float = 0.22) -> void:
	## 湿焦油黑木桩（沉入港池底 E-1=-4.0m）+ 潮位绿藻环
	var pile_mat := F22MaterialsScript.tarred_oak_pile()
	var algae := F22MaterialsScript.algae_tide_ring()
	var h := maxf(1.0, top_y - E_BED)
	_add_cyl(parent, node_name, Vector3(x, E_BED + h * 0.5, z), radius, h, pile_mat)
	# 水线绿藻环（位于 y=-0.45m）
	if top_y > 0.0:
		_add_cyl(parent, node_name + "_Algae", Vector3(x, -0.45, z), radius + 0.018, 0.72, algae)


func _add_timber_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_thickness: float = 0.22,
	beam_depth: float = 0.36
) -> void:
	var oak := F22MaterialsScript.weathered_oak_deck()
	var pile := F22MaterialsScript.tarred_oak_pile()
	var salt := F22MaterialsScript.salt_frosted_beam()

	# 主橡木甲板（walkable 碰撞）
	_add_box(
		parent,
		node_name + "_Deck",
		Vector3(center_top.x, center_top.y - deck_thickness * 0.5, center_top.z),
		Vector3(size_xz.x, deck_thickness, size_xz.y),
		oak,
		true
	)
	# 下嵌双纵焦油木大梁
	if beam_depth > 0.05:
		var by := center_top.y - deck_thickness - beam_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				var bz := center_top.z + sz * maxf(0.15, size_xz.y * 0.5 - 0.18)
				_add_box(
					parent,
					"%s_Beam_%s" % [node_name, "S" if sz > 0.0 else "N"],
					Vector3(center_top.x, by, bz),
					Vector3(size_xz.x, beam_depth, 0.20),
					pile,
					false
				)
		else:
			for sx: float in [-1.0, 1.0]:
				var bx := center_top.x + sx * maxf(0.15, size_xz.x * 0.5 - 0.18)
				_add_box(
					parent,
					"%s_Beam_%s" % [node_name, "E" if sx > 0.0 else "W"],
					Vector3(bx, by, center_top.z),
					Vector3(0.20, beam_depth, size_xz.y),
					pile,
					false
				)
	# 24mm 盐霜泛白边梁压顶
	_add_box(
		parent,
		node_name + "_SaltEdge",
		Vector3(center_top.x, center_top.y - 0.012, center_top.z),
		Vector3(size_xz.x + 0.04, 0.024, size_xz.y + 0.04),
		salt,
		false
	)


func _add_segment_cyl(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	radius: float,
	mat: Material
) -> void:
	var delta := p1 - p0
	var length := delta.length()
	if length < 0.05:
		return
	var mid := (p0 + p1) * 0.5
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = mid
	var up := delta.normalized()
	var basis := Basis.IDENTITY
	if absf(up.dot(Vector3.UP)) > 0.999:
		basis = Basis.IDENTITY if up.y > 0.0 else Basis(Vector3.RIGHT, PI)
	else:
		var axis := Vector3.UP.cross(up).normalized()
		var angle := acos(clampf(Vector3.UP.dot(up), -1.0, 1.0))
		basis = Basis(axis, angle)
	mi.basis = basis
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)


func _add_hemp_railing_with_gap(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.02,
	gap_width: float = 0.0,
	dangle_len: float = 1.35
) -> void:
	## 麻绳木桩栏杆；当 gap_width > 0 时在中段留出断口并垂下两根麻绳头
	var pile := F22MaterialsScript.tarred_oak_pile()
	var rope := F22MaterialsScript.hemp_rope_and_fender()
	var delta := p1 - p0
	var total_len := delta.length()
	if total_len < 0.3:
		return

	var spans: Array[Array] = []
	if gap_width > 0.1 and total_len > gap_width + 1.0:
		var t_a := 0.5 - (gap_width * 0.5) / total_len
		var t_b := 0.5 + (gap_width * 0.5) / total_len
		var pa := p0.lerp(p1, t_a)
		var pb := p0.lerp(p1, t_b)
		spans.append([p0, pa])
		spans.append([pb, p1])
		# 断口两侧绳头垂水
		for di: int in range(2):
			var dp: Vector3 = pa if di == 0 else pb
			var tag := "A" if di == 0 else "B"
			_add_segment_cyl(
				parent,
				"%s_DangleTop_%s" % [node_name, tag],
				dp + Vector3(0.0, height, 0.0),
				dp + Vector3(0.0, height - dangle_len, 0.0),
				0.024,
				rope
			)
			_add_segment_cyl(
				parent,
				"%s_DangleMid_%s" % [node_name, tag],
				dp + Vector3(0.0, height * 0.52, 0.0),
				dp + Vector3(0.0, height * 0.52 - dangle_len * 0.72, 0.0),
				0.020,
				rope
			)
	else:
		spans.append([p0, p1])

	for si: int in range(spans.size()):
		var sp0: Vector3 = spans[si][0]
		var sp1: Vector3 = spans[si][1]
		var slen := (sp1 - sp0).length()
		var posts := maxi(2, int(ceil(slen / 1.8)) + 1)
		for i: int in range(posts):
			var t := float(i) / float(posts - 1)
			var pt := sp0.lerp(sp1, t)
			_add_box(
				parent,
				"%s_Post_%d_%d" % [node_name, si, i],
				pt + Vector3(0.0, height * 0.5, 0.0),
				Vector3(0.09, height, 0.09),
				pile,
				false
			)
		# 上/中双道麻绳索
		_add_segment_cyl(
			parent,
			"%s_RopeTop_%d" % [node_name, si],
			sp0 + Vector3(0.0, height, 0.0),
			sp1 + Vector3(0.0, height, 0.0),
			0.028,
			rope
		)
		_add_segment_cyl(
			parent,
			"%s_RopeMid_%d" % [node_name, si],
			sp0 + Vector3(0.0, height * 0.52, 0.0),
			sp1 + Vector3(0.0, height * 0.52, 0.0),
			0.024,
			rope
		)


func _add_timber_ramp_z(
	parent: Node3D,
	node_name: String,
	x_center: float,
	width: float,
	z_start: float,
	y_start: float,
	z_end: float,
	y_end: float,
	rail_west: bool = true,
	rail_east: bool = true,
	gap_width: float = 0.0,
	piles_to_bed: bool = true
) -> void:
	## 沿 Z 轴倾斜的木坡/铰接引桥（带 walkable BoxShape3D 平滑 Clip、焦油木纵梁、踩痕路标与木桩支撑）
	var oak := F22MaterialsScript.weathered_oak_deck()
	var pile := F22MaterialsScript.tarred_oak_pile()
	var salt := F22MaterialsScript.salt_frosted_beam()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)
	var thick := 0.22
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	# 主坡面（walkable）
	_add_box(
		parent,
		node_name + "_Slab",
		mid + normal_down * (thick * 0.5),
		Vector3(width, thick, slope_len),
		oak,
		true,
		true,
		Vector3(pitch_deg, 0.0, 0.0)
	)
	# 双侧下嵌焦油木纵梁与 24mm 盐霜泛白跳边
	for sx: float in [-1.0, 1.0]:
		var gx := x_center + sx * (width * 0.5 - 0.12)
		_add_box(
			parent,
			"%s_Stringer_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(gx, mid.y, mid.z) + normal_down * (thick + 0.17),
			Vector3(0.16, 0.34, slope_len),
			pile,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)
		_add_box(
			parent,
			"%s_SaltEdge_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(x_center + sx * (width * 0.5 - 0.025), mid.y, mid.z) + normal_down * 0.012,
			Vector3(0.05, 0.024, slope_len),
			salt,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)

	# 中央浅白踩痕路标带
	_add_box(
		parent,
		node_name + "_FootprintStrip",
		mid - normal_down * 0.010,
		Vector3(0.32, 0.016, slope_len - 0.2),
		salt,
		false,
		true,
		Vector3(pitch_deg, 0.0, 0.0)
	)

	# 防滑横木条（视觉增强，不破坏平滑 Clip）
	var cleat_count := int(floor(slope_len / 0.55))
	for i: int in range(1, cleat_count):
		var t := float(i) / float(cleat_count)
		var cp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(
			parent,
			"%s_Cleat_%d" % [node_name, i],
			cp + Vector3(0.0, 0.010, 0.0),
			Vector3(width - 0.16, 0.020, 0.055),
			salt if (i % 4 == 0) else pile,
			false
		)

	# 支撑木桩（落地至 E-1，避免悬空）
	if piles_to_bed:
		for f_t: float in [0.30, 0.70]:
			var py := lerpf(y_start, y_end, f_t) - 0.42
			var pz := lerpf(z_start, z_end, f_t)
			for sx: float in [-1.0, 1.0]:
				_add_pile(
					parent,
					"%s_Pile_%d_%s" % [node_name, int(f_t * 100.0), "E" if sx > 0.0 else "W"],
					x_center + sx * (width * 0.5 - 0.14),
					pz,
					py,
					0.15
				)

	if rail_west:
		_add_hemp_railing_with_gap(
			parent,
			node_name + "_RailW",
			Vector3(x_center - width * 0.5 + 0.05, y_start, z_start),
			Vector3(x_center - width * 0.5 + 0.05, y_end, z_end),
			1.02,
			gap_width
		)
	if rail_east:
		_add_hemp_railing_with_gap(
			parent,
			node_name + "_RailE",
			Vector3(x_center + width * 0.5 - 0.05, y_start, z_start),
			Vector3(x_center + width * 0.5 - 0.05, y_end, z_end),
			1.02,
			gap_width
		)


func _add_gaslamp_bollard(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var pile := F22MaterialsScript.tarred_oak_pile()
	var brass := F22MaterialsScript.brass_air_valve()
	var glow := F22MaterialsScript.bollard_gaslamp_glow()
	_add_cyl(parent, node_name + "_Post", pos + Vector3(0.0, 1.05, 0.0), 0.11, 2.1, pile)
	_add_cyl(parent, node_name + "_Collar", pos + Vector3(0.0, 2.12, 0.0), 0.16, 0.10, brass)
	_add_box(parent, node_name + "_Lantern", pos + Vector3(0.0, 2.34, 0.0), Vector3(0.24, 0.34, 0.24), glow, false, false)


# =============================================================================
# 1. 跨航道人行悬索桥（Z=20.0m，标高 E1=+4.0m）与中央灯标塔
# =============================================================================

func _build_suspension_bridge_and_beacon_tower(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SuspensionBridgeAndBeaconTower_E1"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var pile := F22MaterialsScript.tarred_oak_pile()
	var brick := F22MaterialsScript.warehouse_brick()
	var salt := F22MaterialsScript.salt_frosted_beam()
	var rope := F22MaterialsScript.hemp_rope_and_fender()
	var brass := F22MaterialsScript.brass_air_valve()
	var gauge := F22MaterialsScript.porcelain_tide_gauge()
	var glow := F22MaterialsScript.bollard_gaslamp_glow()

	const Z_BRIDGE := 20.0
	const DECK_W := 1.9

	# 1) 西码头 E1(+4.0m) 桥头塔台（X: 1.6..5.6, Z: 17.8..22.2）
	_add_timber_deck(grp, "WestBridgeHead_E1", Vector3(3.6, E1, Z_BRIDGE), Vector2(4.0, 4.4), 0.24, 0.40)
	for px: float in [1.9, 5.3]:
		for pz: float in [18.1, 21.9]:
			_add_pile(grp, "WestBridgeHead_Pile_%d_%d" % [int(px * 10.0), int(pz * 10.0)], px, pz, E1 - 0.24, 0.22)

	# 2) 中央灯标塔（X: 14.0..18.0, Z: 18.0..22.0）
	# 砖石沉箱基座（E-1 -> E0+0.6）+ 焦油木桩护舷 + 白瓷潮尺
	_add_box(grp, "BeaconPier_MasonryBase", Vector3(16.0, -1.7, Z_BRIDGE), Vector3(3.8, 4.6, 3.8), brick, false)
	_add_timber_deck(grp, "BeaconTower_E1Deck", Vector3(16.0, E1, Z_BRIDGE), Vector2(4.2, 4.2), 0.26, 0.44)
	for px: float in [14.2, 17.8]:
		for pz: float in [18.2, 21.8]:
			_add_pile(grp, "BeaconTower_Pile_%d_%d" % [int(px * 10.0), int(pz * 10.0)], px, pz, E1 + 4.8, 0.22)
	# 灯标塔顶 2350K 航标灯笼与白瓷潮尺
	_add_box(grp, "BeaconTower_Roof", Vector3(16.0, E1 + 4.9, Z_BRIDGE), Vector3(4.2, 0.24, 4.2), pile, false)
	_add_cyl(grp, "BeaconTower_Lantern", Vector3(16.0, E1 + 5.65, Z_BRIDGE), 0.42, 1.1, glow, Vector3.ZERO, false)
	_add_cyl(grp, "BeaconTower_Cap", Vector3(16.0, E1 + 6.32, Z_BRIDGE), 0.56, 0.22, brass)
	_add_box(grp, "BeaconPier_TideGauge", Vector3(14.04, 0.2, Z_BRIDGE), Vector3(0.08, 3.6, 0.34), gauge, false)

	# 3) 两跨悬索桥面：西跨 X in [5.5..14.1]（8.6m），东跨 X in [17.9..26.1]（8.2m）
	var bridge_spans: Array[Array] = [
		["WestSpan", 5.5, 14.1],
		["EastSpan", 17.9, 26.1],
	]
	for sp: Array in bridge_spans:
		var tag: String = sp[0]
		var x0: float = sp[1]
		var x1: float = sp[2]
		var span_len := x1 - x0
		var xc := (x0 + x1) * 0.5

		_add_timber_deck(grp, "SuspBridge_%s" % tag, Vector3(xc, E1, Z_BRIDGE), Vector2(span_len, DECK_W), 0.22, 0.38)
		# 中央浅白踩痕路标
		_add_box(grp, "SuspBridge_%s_Footprint" % tag, Vector3(xc, E1 + 0.012, Z_BRIDGE), Vector3(span_len - 0.3, 0.018, 0.34), salt, false)

		# 两侧麻绳护栏（北侧留 1.5m 跳台断口并垂下绳头）
		_add_hemp_railing_with_gap(
			grp,
			"SuspBridge_%s_RailN" % tag,
			Vector3(x0 + 0.1, E1, Z_BRIDGE - DECK_W * 0.5 + 0.05),
			Vector3(x1 - 0.1, E1, Z_BRIDGE - DECK_W * 0.5 + 0.05),
			1.05,
			1.50
		)
		_add_hemp_railing_with_gap(
			grp,
			"SuspBridge_%s_RailS" % tag,
			Vector3(x0 + 0.1, E1, Z_BRIDGE + DECK_W * 0.5 - 0.05),
			Vector3(x1 - 0.1, E1, Z_BRIDGE + DECK_W * 0.5 - 0.05),
			1.05,
			0.0
		)

		# 抛物线双主悬索 + 竖向吊杆
		var segs := 8
		var y_saddle := E1 + 4.4
		var sag := 2.95
		for sz: float in [-1.0, 1.0]:
			var cz := Z_BRIDGE + sz * (DECK_W * 0.5 - 0.06)
			for i: int in range(segs):
				var t0 := float(i) / float(segs)
				var t1 := float(i + 1) / float(segs)
				var px0 := lerpf(x0, x1, t0)
				var px1 := lerpf(x0, x1, t1)
				var py0 := y_saddle - 4.0 * sag * t0 * (1.0 - t0)
				var py1 := y_saddle - 4.0 * sag * t1 * (1.0 - t1)
				_add_segment_cyl(
					grp,
					"SuspCable_%s_%s_%d" % [tag, "S" if sz > 0.0 else "N", i],
					Vector3(px0, py0, cz),
					Vector3(px1, py1, cz),
					0.052,
					pile
				)
				if i > 0:
					_add_segment_cyl(
						grp,
						"SuspHanger_%s_%s_%d" % [tag, "S" if sz > 0.0 else "N", i],
						Vector3(px0, py0, cz),
						Vector3(px0, E1 - 0.12, cz),
						0.022,
						rope
					)

	# 4) 西/东两岸门式悬索桥塔（X=5.5 与 X=26.1，高度至 E1+4.8m）
	for tx: float in [5.5, 26.1]:
		var t_tag := "WestTower" if tx < 16.0 else "EastTower"
		for sz: float in [-1.0, 1.0]:
			_add_pile(grp, "%s_Leg_%s" % [t_tag, "S" if sz > 0.0 else "N"], tx, Z_BRIDGE + sz * 1.05, E1 + 4.8, 0.22)
		_add_box(grp, "%s_CrossBeamTop" % t_tag, Vector3(tx, E1 + 4.55, Z_BRIDGE), Vector3(0.32, 0.34, 2.5), pile, false)
		_add_box(grp, "%s_CrossBeamMid" % t_tag, Vector3(tx, E1 + 2.85, Z_BRIDGE), Vector3(0.24, 0.24, 2.4), pile, false)


# =============================================================================
# 2. 东货栈 E1(+4.0m) 与 E2(+8.0m) 悬挑廊
# =============================================================================

func _build_warehouse_cantilever_galleries(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "EastWarehouseCantileverGalleries"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var pile := F22MaterialsScript.tarred_oak_pile()

	# 东货栈 E1(+4.0m) 悬挑廊：X in [25.8..28.2]（宽 2.4m），Z in [7.0..34.0]（长 27.0m）
	_add_timber_deck(grp, "EastWarehouseGallery_E1", Vector3(27.0, E1, 20.5), Vector2(2.4, 27.0), 0.24, 0.42)
	# 货栈墙体斜撑托架（每 4.5m 一组）
	for iz: int in range(7):
		var bz := 8.0 + float(iz) * 4.2
		_add_box(
			grp,
			"EastGalleryE1_KneeBrace_%d" % iz,
			Vector3(27.4, E1 - 1.15, bz),
			Vector3(2.2, 0.22, 0.22),
			pile,
			false,
			true,
			Vector3(0.0, 0.0, 38.0)
		)
	# E1 悬挑廊西侧护栏（在 Z=20m 悬索桥入口留 2.2m 通道）
	_add_hemp_railing_with_gap(grp, "EastGalleryE1_RailN", Vector3(25.86, E1, 7.2), Vector3(25.86, E1, 18.9), 1.02, 0.0)
	_add_hemp_railing_with_gap(grp, "EastGalleryE1_RailS", Vector3(25.86, E1, 21.1), Vector3(25.86, E1, 33.8), 1.02, 0.0)

	# 东货栈 E2(+8.0m) 上层装卸廊：X in [26.4..29.4]（宽 3.0m），Z in [10.0..31.6]
	_add_timber_deck(grp, "EastWarehouseGallery_E2", Vector3(27.9, E2, 20.8), Vector2(3.0, 21.6), 0.24, 0.42)
	for iz: int in range(5):
		var bz := 11.5 + float(iz) * 4.6
		_add_box(
			grp,
			"EastGalleryE2_KneeBrace_%d" % iz,
			Vector3(28.0, E2 - 1.15, bz),
			Vector3(2.2, 0.22, 0.22),
			pile,
			false,
			true,
			Vector3(0.0, 0.0, 38.0)
		)
	_add_hemp_railing_with_gap(grp, "EastGalleryE2_RailW", Vector3(26.46, E2, 10.2), Vector3(26.46, E2, 31.4), 1.02, 1.50)


# =============================================================================
# 3. 货栈外挂 23° 木折坡（E0 ↔ E1 ↔ E2 全高连通）
# =============================================================================

func _build_external_23deg_timber_switchbacks(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "External23DegTimberSwitchbacks"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	# 单段 run = 9.4m, dy = 4.0m => atan(4.0 / 9.4) = 23.05° <= 28°
	# 1) 东货栈北段外挂木坡：E0(z=7.6) -> E1(z=17.0)，x = 27.0，宽 1.5m
	_add_timber_ramp_z(grp, "EastWarehouseRamp_N_E0_E1", 27.0, 1.5, 7.6, E0, 17.0, E1, true, false, 0.0, true)
	# 2) 东货栈南段外挂木坡：E0(z=33.4) -> E1(z=24.0)，x = 27.0，宽 1.5m
	_add_timber_ramp_z(grp, "EastWarehouseRamp_S_E0_E1", 27.0, 1.5, 33.4, E0, 24.0, E1, true, false, 0.0, true)
	# 3) 东货栈外挂二层折坡：E1(z=21.2) -> E2(z=30.6)，x = 28.6，宽 1.5m（接 E2 装卸廊）
	_add_timber_ramp_z(grp, "EastWarehouseRamp_E1_E2", 28.6, 1.5, 21.2, E1, 30.6, E2, true, false, 0.0, true)

	# 4) 西码头双向 23° 外挂木折坡：直连西码头 E0 与 Z=20m 悬索桥西桥头 E1
	_add_timber_ramp_z(grp, "WestWharfRamp_N_E0_E1", 3.4, 1.5, 8.4, E0, 17.8, E1, true, true, 0.0, true)
	_add_timber_ramp_z(grp, "WestWharfRamp_S_E0_E1", 3.4, 1.5, 31.6, E0, 22.2, E1, true, true, 0.0, true)


# =============================================================================
# 4. 北/东/西码头 22° 落水登岸木坡（零落水软锁）
# =============================================================================

func _build_22deg_water_climbout_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WaterClimboutRamps_22Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var gauge := F22MaterialsScript.porcelain_tide_gauge()

	# dy = 1.6m (y: -1.6 -> 0.0), run = 4.0m => atan(1.6 / 4.0) = 21.80° <= 22°
	# 1) 北码头落水登岸木坡（X = 7.4，从 z=10.5 水下升至 z=6.5 北码头 E0）
	_add_timber_ramp_z(grp, "ClimboutRamp_NorthPier", 7.4, 1.5, 10.5, -1.6, 6.5, E0, false, true, 0.0, true)
	_add_box(grp, "ClimboutGauge_North", Vector3(6.6, 0.2, 6.6), Vector3(0.08, 2.4, 0.26), gauge, false)

	# 2) 西码头北/南双侧落水登岸木坡（紧贴西码头外缘 X = 6.75）
	_add_timber_ramp_z(grp, "ClimboutRamp_WestNorth", 6.75, 1.4, 15.2, -1.6, 11.2, E0, false, true, 0.0, true)
	_add_timber_ramp_z(grp, "ClimboutRamp_WestSouth", 6.75, 1.4, 24.8, -1.6, 28.8, E0, false, true, 0.0, true)

	# 3) 东货栈码头落水登岸木坡（紧贴东码头外缘 X = 25.25）
	_add_timber_ramp_z(grp, "ClimboutRamp_EastSouth", 25.25, 1.4, 24.8, -1.6, 28.8, E0, true, false, 0.0, true)
	_add_box(grp, "ClimboutGauge_East", Vector3(25.95, 0.2, 28.8), Vector3(0.08, 2.4, 0.26), gauge, false)


# =============================================================================
# 5. 潮位铰接引桥（钳制 <= 28°，配防夹搭板、1.5m 断口麻绳栏杆与浅白踩痕路标）
# =============================================================================

func _build_tidal_hinged_gangways(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "TidalHingedGangways"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var pile := F22MaterialsScript.tarred_oak_pile()
	var salt := F22MaterialsScript.salt_frosted_beam()
	var brass := F22MaterialsScript.brass_air_valve()

	# 根据变体计算浮箱端标高，并严格钳制坡度 <= 26°（< 28° 上限）
	var target_pontoon_y: float = -0.35
	if variant_mode == 1:
		target_pontoon_y = 1.35    # B_HighTideW3 高潮抬升（+12.68°）
	elif variant_mode == 2:
		target_pontoon_y = -2.65   # C_HalfSunkBypass 半沉状态（-23.83° <= 28°）

	var gangway_run := 6.0
	var max_dy := gangway_run * tan(deg_to_rad(26.0))
	var clamped_y := clampf(target_pontoon_y, -max_dy, max_dy)

	# 4 座潮位铰接引桥：连接北码头（Z=6.5）与南码头（Z=34.5）至西/东两列浮箱通道（X=11.0 与 X=21.0）
	var configs: Array[Array] = [
		["NorthWest", 11.0, 6.5, 12.5],
		["NorthEast", 21.0, 6.5, 12.5],
		["SouthWest", 11.0, 34.5, 28.5],
		["SouthEast", 21.0, 34.5, 28.5],
	]

	for cfg: Array in configs:
		var tag: String = cfg[0]
		var gx: float = cfg[1]
		var z_fixed: float = cfg[2]
		var z_float: float = cfg[3]
		var dir_z: float = 1.0 if z_float > z_fixed else -1.0

		# 铰接引桥主体（带 1.5m 麻绳断口绳头垂水 + 浅白踩痕路标，无沉底桩以免妨碍浮箱升降）
		_add_timber_ramp_z(
			grp,
			"HingedGangway_%s" % tag,
			gx, 2.1,
			z_fixed, E0,
			z_float, clamped_y,
			true, true,
			1.50,
			false
		)

		# 固定端重型铸铁铰链转轴筒与黄铜注气/绞盘阀柱
		_add_cyl(
			grp,
			"HingeAxle_%s" % tag,
			Vector3(gx, E0 - 0.08, z_fixed),
			0.13, 2.35,
			pile,
			Vector3(0.0, 0.0, 90.0)
		)
		_add_cyl(
			grp,
			"HingeBrassPin_%s" % tag,
			Vector3(gx, E0 - 0.08, z_fixed),
			0.07, 2.52,
			brass,
			Vector3(0.0, 0.0, 90.0)
		)

		# 两端防夹过渡搭板（Anti-Pinch Transition Flap，walkable 平滑防绊脚）
		_add_box(
			grp,
			"AntiPinchFlap_Fixed_%s" % tag,
			Vector3(gx, E0 + 0.015, z_fixed - dir_z * 0.22),
			Vector3(2.05, 0.04, 0.48),
			salt,
			true
		)
		_add_box(
			grp,
			"AntiPinchFlap_Float_%s" % tag,
			Vector3(gx, clamped_y + 0.015, z_float + dir_z * 0.22),
			Vector3(2.05, 0.04, 0.48),
			salt,
			true
		)

		# 引桥口系缆桩煤气灯
		_add_gaslamp_bollard(grp, "GangwayLamp_%s" % tag, Vector3(gx - 1.25, E0, z_fixed - dir_z * 0.5))


# =============================================================================
# 6. 三变体专属构筑（B_HighTideW3 / C_HalfSunkBypass）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var pile := F22MaterialsScript.tarred_oak_pile()
	var salt := F22MaterialsScript.salt_frosted_beam()
	var brass := F22MaterialsScript.brass_air_valve()

	if variant_mode == 1:
		# B_HighTideW3：高潮位港池水面（y=+0.85m，cast_shadow=false）与增压黄铜气阀站
		var water := F22MaterialsScript.harbor_water()
		_add_box(
			grp,
			"HighTideWaterSurface",
			Vector3(16.0, 0.85, 20.5),
			Vector3(20.0, 0.06, 28.0),
			water,
			false,
			false
		)
		# 南/北高潮注气阀绞盘台
		for pz: float in [6.0, 35.0]:
			_add_cyl(grp, "HighTideValveWheel_%d" % int(pz), Vector3(16.0, E0 + 1.15, pz), 0.36, 0.08, brass, Vector3(90.0, 0.0, 0.0))
			_add_box(grp, "HighTideValvePedestal_%d" % int(pz), Vector3(16.0, E0 + 0.55, pz), Vector3(0.45, 1.1, 0.45), pile, false)

	elif variant_mode == 2:
		# C_HalfSunkBypass：南端 Z=33.0m 增设 E1(+4.0m) 应急高位悬索绕行桥（直连西码头与东货栈 E1 廊）
		const Z_BYPASS := 33.0
		_add_timber_deck(grp, "HalfSunkBypassBridge_E1", Vector3(15.8, E1, Z_BYPASS), Vector2(20.4, 1.65), 0.22, 0.38)
		_add_box(grp, "HalfSunkBypassBridge_Footprint", Vector3(15.8, E1 + 0.012, Z_BYPASS), Vector3(19.8, 0.018, 0.30), salt, false)
		_add_hemp_railing_with_gap(grp, "BypassBridge_RailN", Vector3(5.8, E1, Z_BYPASS - 0.78), Vector3(25.8, E1, Z_BYPASS - 0.78), 1.02, 1.50)
		_add_hemp_railing_with_gap(grp, "BypassBridge_RailS", Vector3(5.8, E1, Z_BYPASS + 0.78), Vector3(25.8, E1, Z_BYPASS + 0.78), 1.02, 0.0)
		# 绕行桥中间木桩排架墩（X=12.0 与 X=19.6）
		for px: float in [12.0, 19.6]:
			for sz: float in [-0.75, 0.75]:
				_add_pile(grp, "BypassPier_%d_%s" % [int(px * 10.0), "S" if sz > 0.0 else "N"], px, Z_BYPASS + sz, E1 - 0.22, 0.20)
		# 西端连接 Z=33m 应急桥与西码头 E1 休息台
		_add_timber_deck(grp, "BypassWestLanding_E1", Vector3(4.5, E1, Z_BYPASS), Vector2(2.6, 2.4), 0.22, 0.36)
		_add_gaslamp_bollard(grp, "BypassBeacon_W", Vector3(5.8, E1, Z_BYPASS - 0.85))
		_add_gaslamp_bollard(grp, "BypassBeacon_E", Vector3(25.6, E1, Z_BYPASS - 0.85))
