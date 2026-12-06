extends RefCounted
class_name Opening15mRooms
## Compact, fully roofed, richly lit, heavily furnished 1900 14-room architectural builder,
## collision generator, wayfinding registry, and vision-marker registry for Opening15mLevel.
##
## Collision layers:
##   Layer 1 (bit 1): Solid floors, walls, ceilings, doorframes, furniture & prop colliders.
##   Layer 2 (bit 2): Raycast-detectable visual markers (lamps, signs, hearths, props, wayfinding).
##                    These have NO collision with RoguePlayer; only 3-ray AI vision casts against Layer 1|2.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const Roster := preload("res://gameplay/crossing/Roster.gd")

const WALL_HEIGHT := 4.2
const WALL_THICK := 0.35
const DOOR_WIDTH := 3.6
const DOOR_HEIGHT := 3.2

## Compact 14-room 1900 Grand Hotel + Metropolitan Transit Concourse (plus revolving_lift partition).
const ROOM_SPECS := {
	"room_304": {
		"title": "304 室焦黑废墟", "rect": Rect2(-6.0, -64.0, 12.0, 10.0),
		"rules": ["P-04", "S-02"],
	},
	"room_302": {
		"title": "302 号壁炉客房", "rect": Rect2(-6.0, -54.0, 12.0, 12.0),
		"rules": ["P-02", "S-02"],
	},
	"north_corridor": {
		"title": "北翼无窗长廊", "rect": Rect2(-3.5, -42.0, 7.0, 32.0),
		"rules": ["S-01", "P-02", "P-04"],
	},
	"alcove_a": {
		"title": "北廊西铜门槛侧室 A", "rect": Rect2(-11.5, -35.0, 8.0, 8.0),
		"rules": ["S-01", "P-02"],
	},
	"alcove_b": {
		"title": "北廊东铜门槛侧室 B", "rect": Rect2(3.5, -23.0, 8.0, 8.0),
		"rules": ["S-01", "P-02"],
	},
	"pendulum_atrium": {
		"title": "傅科摆中转中庭", "rect": Rect2(-14.0, -10.0, 28.0, 24.0),
		"rules": ["T-01", "T-02", "S-03"],
	},
	"dining_vestibule": {
		"title": "餐厅前厅", "rect": Rect2(-24.0, -4.0, 10.0, 12.0),
		"rules": ["U-02", "P-02"],
	},
	"dining_salon": {
		"title": "百年餐厅", "rect": Rect2(-46.0, -6.0, 22.0, 16.0),
		"rules": ["U-02", "C-03", "P-02"],
	},
	"service_pantry": {
		"title": "后厨配餐间", "rect": Rect2(-56.0, -4.0, 10.0, 12.0),
		"rules": ["U-02", "P-02"],
	},
	"archive_antechamber": {
		"title": "档案室前厅", "rect": Rect2(14.0, -4.0, 10.0, 12.0),
		"rules": ["S-02", "P-02"],
	},
	"reading_room": {
		"title": "旧阅览室", "rect": Rect2(24.0, -6.0, 20.0, 16.0),
		"rules": ["S-02", "I-05"],
	},
	"archive_vault": {
		"title": "旧档案密库", "rect": Rect2(44.0, -4.0, 12.0, 12.0),
		"rules": ["I-05", "I-02"],
	},
	"waiting_concourse": {
		"title": "夜间候车大堂", "rect": Rect2(-34.0, 14.0, 68.0, 28.0),
		"rules": ["I-04", "D-03", "P-04"],
	},
	"revolving_lift": {
		"title": "旋转门货运捷径井", "rect": Rect2(-4.5, 14.0, 9.0, 28.0),
		"rules": ["S-05", "B-01"],
	},
	"clocktower_desk": {
		"title": "钟楼前台与账房", "rect": Rect2(-14.0, 42.0, 28.0, 16.0),
		"rules": ["C-01", "T-02", "B-01"],
	},
	"platform_exit": {
		"title": "大都会站台铁闸", "rect": Rect2(-12.0, 58.0, 24.0, 18.0),
		"rules": ["T-01", "C-01"],
	},
}

static func build_world(parent: Node3D) -> Dictionary:
	var arch_root := Node3D.new()
	arch_root.name = "Opening15mArchitecture"
	parent.add_child(arch_root)

	var mat_floor := FurnitureCatalog.material("slate_honed")
	var mat_wall := FurnitureCatalog.material("oak_aged")
	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_cream := FurnitureCatalog.material("linen_cream")
	var mat_baize := FurnitureCatalog.material("wool_baize")
	var mat_oxblood := FurnitureCatalog.material("leather_oxblood")
	var mat_copper := _make_tinted_metal(Color("c96f44"), 0.88, 0.24)
	var mat_marble := _make_simple_mat(Color("d6cec0"), 0.02, 0.36)
	var mat_plaster := _make_simple_mat(Color("cfc4b0"), 0.0, 0.88)

	var vision_nodes: Dictionary = {}
	var visual_refs: Dictionary = {"hearth_lights": []}

	# 1. Unified ground floor collider spanning the compact footprint (-60..60, -68..80)
	_add_solid_box(arch_root, "MainFloor", Vector3(0.0, -0.25, 6.0), Vector3(124.0, 0.5, 152.0), mat_floor, 1)

	# 2. Ceilings (solid Layer 1 at y=4.2m) + dark walnut coffered ceiling beams + warm interior lights
	_build_ceilings_and_lighting(arch_root, mat_plaster, mat_walnut, mat_brass, mat_baize, mat_oxblood)

	# 3. Room perimeter walls with 3.6m doorways, architrave doorframes, transoms, baseboards & wainscot
	# Room 304 (x:-6..6, z:-64..-54) -> door south x=0, z=-54
	_add_wall_seg(arch_root, "r304_n", Vector3(-6, 0, -64), Vector3(6, 0, -64), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "r304_w", Vector3(-6, 0, -64), Vector3(-6, 0, -54), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "r304_e", Vector3(6, 0, -64), Vector3(6, 0, -54), mat_wall, mat_walnut)
	_add_wall_with_door(arch_root, "r304_s", Vector3(-6, 0, -54), Vector3(6, 0, -54), 0.0, mat_wall, mat_walnut, mat_brass)

	# Room 302 (x:-6..6, z:-54..-42) -> door south x=0, z=-42
	_add_wall_seg(arch_root, "r302_w", Vector3(-6, 0, -54), Vector3(-6, 0, -42), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "r302_e", Vector3(6, 0, -54), Vector3(6, 0, -42), mat_wall, mat_walnut)
	_add_wall_with_door(arch_root, "r302_s", Vector3(-6, 0, -42), Vector3(6, 0, -42), 0.0, mat_wall, mat_walnut, mat_brass)

	# North Corridor (x:-3.5..3.5, z:-42..-10) -> doors: alcove_a west z=-31, alcove_b east z=-19
	_add_wall_with_door(arch_root, "nc_w", Vector3(-3.5, 0, -42), Vector3(-3.5, 0, -10), -31.0, mat_wall, mat_walnut, mat_brass)
	_add_wall_with_door(arch_root, "nc_e", Vector3(3.5, 0, -42), Vector3(3.5, 0, -10), -19.0, mat_wall, mat_walnut, mat_brass)

	# Alcove A (x:-11.5..-3.5, z:-35..-27)
	_add_wall_seg(arch_root, "alca_n", Vector3(-11.5, 0, -35), Vector3(-3.5, 0, -35), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "alca_s", Vector3(-11.5, 0, -27), Vector3(-3.5, 0, -27), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "alca_w", Vector3(-11.5, 0, -35), Vector3(-11.5, 0, -27), mat_wall, mat_walnut)

	# Alcove B (x:3.5..11.5, z:-23..-15)
	_add_wall_seg(arch_root, "alcb_n", Vector3(3.5, 0, -23), Vector3(11.5, 0, -23), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "alcb_s", Vector3(3.5, 0, -15), Vector3(11.5, 0, -15), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "alcb_e", Vector3(11.5, 0, -23), Vector3(11.5, 0, -15), mat_wall, mat_walnut)

	# Pendulum Atrium (x:-14..14, z:-10..14)
	_add_wall_with_door(arch_root, "atr_n", Vector3(-14, 0, -10), Vector3(14, 0, -10), 0.0, mat_wall, mat_walnut, mat_brass)
	_add_wall_with_door(arch_root, "atr_w", Vector3(-14, 0, -10), Vector3(-14, 0, 14), 2.0, mat_wall, mat_walnut, mat_brass)
	_add_wall_with_door(arch_root, "atr_e", Vector3(14, 0, -10), Vector3(14, 0, 14), 2.0, mat_wall, mat_walnut, mat_brass)
	_add_wall_with_doors_x(arch_root, "atr_s", -14.0, 14.0, 14.0, [-9.0, 0.0, 9.0], mat_wall, mat_walnut, mat_brass)

	# Dining Vestibule (x:-24..-14, z:-4..8) -> doors: east x=-14,z=2; west x=-24,z=2
	_add_wall_seg(arch_root, "dvest_n", Vector3(-24, 0, -4), Vector3(-14, 0, -4), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "dvest_s", Vector3(-24, 0, 8), Vector3(-14, 0, 8), mat_wall, mat_walnut)
	_add_wall_with_door(arch_root, "dvest_w", Vector3(-24, 0, -6), Vector3(-24, 0, 10), 2.0, mat_wall, mat_walnut, mat_brass)

	# Dining Salon (x:-46..-24, z:-6..10) -> doors: east x=-24,z=2; west x=-46,z=2
	_add_wall_seg(arch_root, "dsal_n", Vector3(-46, 0, -6), Vector3(-24, 0, -6), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "dsal_s", Vector3(-46, 0, 10), Vector3(-24, 0, 10), mat_wall, mat_walnut)
	_add_wall_with_door(arch_root, "dsal_w", Vector3(-46, 0, -6), Vector3(-46, 0, 10), 2.0, mat_wall, mat_walnut, mat_brass)

	# Service Pantry (x:-56..-46, z:-4..8) -> door: east x=-46,z=2
	_add_wall_seg(arch_root, "pant_n", Vector3(-56, 0, -4), Vector3(-46, 0, -4), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "pant_s", Vector3(-56, 0, 8), Vector3(-46, 0, 8), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "pant_w", Vector3(-56, 0, -4), Vector3(-56, 0, 8), mat_wall, mat_walnut)

	# Archive Antechamber (x:14..24, z:-4..8) -> doors: west x=14,z=2; east x=24,z=2
	_add_wall_seg(arch_root, "aant_n", Vector3(14, 0, -4), Vector3(24, 0, -4), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "aant_s", Vector3(14, 0, 8), Vector3(24, 0, 8), mat_wall, mat_walnut)
	_add_wall_with_door(arch_root, "aant_e", Vector3(24, 0, -6), Vector3(24, 0, 10), 2.0, mat_wall, mat_walnut, mat_brass)

	# Reading Room (x:24..44, z:-6..10) -> doors: west x=24,z=2; east x=44,z=2
	_add_wall_seg(arch_root, "read_n", Vector3(24, 0, -6), Vector3(44, 0, -6), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "read_s", Vector3(24, 0, 10), Vector3(44, 0, 10), mat_wall, mat_walnut)
	_add_wall_with_door(arch_root, "read_e", Vector3(44, 0, -6), Vector3(44, 0, 10), 2.0, mat_wall, mat_walnut, mat_brass)

	# Archive Vault (x:44..56, z:-4..8) -> door: west x=44,z=2
	_add_wall_seg(arch_root, "vault_n", Vector3(44, 0, -4), Vector3(56, 0, -4), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "vault_s", Vector3(44, 0, 8), Vector3(56, 0, 8), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "vault_e", Vector3(56, 0, -4), Vector3(56, 0, 8), mat_wall, mat_walnut)

	# Waiting Concourse (x:-34..34, z:14..42) + Revolving Lift (x:-4.5..4.5, z:14..42)
	_add_wall_seg(arch_root, "wait_n_w", Vector3(-34, 0, 14), Vector3(-14, 0, 14), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "wait_n_e", Vector3(14, 0, 14), Vector3(34, 0, 14), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "wait_w", Vector3(-34, 0, 14), Vector3(-34, 0, 42), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "wait_e", Vector3(34, 0, 14), Vector3(34, 0, 42), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "lift_w", Vector3(-4.5, 0, 14), Vector3(-4.5, 0, 42), mat_iron, mat_iron)
	_add_wall_seg(arch_root, "lift_e", Vector3(4.5, 0, 14), Vector3(4.5, 0, 42), mat_iron, mat_iron)
	_add_wall_seg(arch_root, "wait_s_w", Vector3(-34, 0, 42), Vector3(-14, 0, 42), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "wait_s_e", Vector3(14, 0, 42), Vector3(34, 0, 42), mat_wall, mat_walnut)
	_add_wall_with_doors_x(arch_root, "wait_s_c", -14.0, 14.0, 42.0, [-9.0, 0.0, 9.0], mat_wall, mat_walnut, mat_brass)

	# Clocktower Front Desk (x:-14..14, z:42..58) -> door south x=0, z=58
	_add_wall_seg(arch_root, "clk_w", Vector3(-14, 0, 42), Vector3(-14, 0, 58), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "clk_e", Vector3(14, 0, 42), Vector3(14, 0, 58), mat_wall, mat_walnut)
	_add_wall_with_door(arch_root, "clk_s", Vector3(-14, 0, 58), Vector3(14, 0, 58), 0.0, mat_wall, mat_walnut, mat_brass)

	# Platform Exit (x:-12..12, z:58..76)
	_add_wall_seg(arch_root, "plt_w", Vector3(-12, 0, 58), Vector3(-12, 0, 76), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "plt_e", Vector3(12, 0, 58), Vector3(12, 0, 76), mat_wall, mat_walnut)
	_add_wall_seg(arch_root, "plt_s", Vector3(-12, 0, 76), Vector3(12, 0, 76), mat_wall, mat_walnut)

	# 4. Richly furnished interior props with solid Layer-1 colliders (leaving >= 2.4m clear walkways)
	_build_interior_furniture(arch_root)

	# 5. 100% 3D visible rule objects + Layer-2 vision markers + dynamic visual_refs
	_build_rule_objects(arch_root, vision_nodes, visual_refs, mat_brass, mat_iron, mat_copper, mat_walnut, mat_marble, mat_cream, mat_oxblood)

	# 6. 3D Diegetic Wayfinding Signs (Label3D + brass plaque + Layer-2 wayfinding_sign marker)
	_build_wayfinding_signs(arch_root, vision_nodes, mat_walnut, mat_brass)

	return {"root": arch_root, "vision_nodes": vision_nodes, "visual_refs": visual_refs}

static func room_at(pos: Vector3) -> String:
	var p := Vector2(pos.x, pos.z)
	var lift_r: Rect2 = ROOM_SPECS["revolving_lift"]["rect"]
	if lift_r.has_point(p):
		return "revolving_lift"
	for rid in ROOM_SPECS:
		if rid == "revolving_lift":
			continue
		var r: Rect2 = ROOM_SPECS[rid]["rect"]
		if r.has_point(p):
			return rid
	return "corridor_edge"

# ==============================================================================
# CEILINGS, COFFERED WALNUT BEAMS, RUNNERS & INTERIOR WARM LIGHTING
# ==============================================================================

static func _build_ceilings_and_lighting(root: Node3D, mat_plaster: Material, mat_walnut: Material, mat_brass: Material, mat_baize: Material, mat_oxblood: Material) -> void:
	var ceil_root := Node3D.new()
	ceil_root.name = "CeilingsAndLights"
	root.add_child(ceil_root)

	for rid in ROOM_SPECS:
		if rid == "revolving_lift":
			continue
		var r: Rect2 = ROOM_SPECS[rid]["rect"]
		var cx := r.position.x + r.size.x * 0.5
		var cz := r.position.y + r.size.y * 0.5
		# Solid Layer-1 ceiling slab padded slightly to eliminate any sky/seam gaps
		_add_solid_box(ceil_root, "Ceil_" + rid, Vector3(cx, WALL_HEIGHT + 0.16, cz), Vector3(r.size.x + 0.7, 0.32, r.size.y + 0.7), mat_plaster, 1)

		# Coffered dark walnut ceiling beams (cross + longitudinal)
		var step_x := 4.5 if r.size.x <= 14.0 else 6.0
		var x := r.position.x + step_x * 0.5
		while x < r.position.x + r.size.x - 0.5:
			_add_visual_strip(ceil_root, "BeamX_%s_%.0f" % [rid, x], Vector3(x, WALL_HEIGHT - 0.12, cz), Vector3(0.24, 0.24, r.size.y - 0.2), mat_walnut)
			x += step_x
		var step_z := 4.5 if r.size.y <= 14.0 else 6.0
		var z := r.position.y + step_z * 0.5
		while z < r.position.y + r.size.y - 0.5:
			_add_visual_strip(ceil_root, "BeamZ_%s_%.0f" % [rid, z], Vector3(cx, WALL_HEIGHT - 0.12, z), Vector3(r.size.x - 0.2, 0.24, 0.24), mat_walnut)
			z += step_z

	# Decorative woven aisle runners on the floor (y=0.008, no collision)
	_add_visual_strip(ceil_root, "Runner_NC", Vector3(0.0, 0.008, -26.0), Vector3(2.2, 0.016, 31.0), mat_oxblood)
	_add_visual_strip(ceil_root, "Runner_Dining", Vector3(-35.0, 0.008, 2.0), Vector3(40.0, 0.016, 2.2), mat_oxblood)
	_add_visual_strip(ceil_root, "Runner_Archive", Vector3(34.0, 0.008, 2.0), Vector3(38.0, 0.016, 2.2), mat_baize)
	_add_visual_strip(ceil_root, "Runner_Desk", Vector3(0.0, 0.008, 50.0), Vector3(3.0, 0.016, 15.0), mat_oxblood)
	_add_visual_strip(ceil_root, "Runner_Exit", Vector3(0.0, 0.008, 67.0), Vector3(3.2, 0.016, 16.0), mat_baize)

	# Warm 1900 interior sconces & chandeliers across all 14 rooms + lift shaft
	var lights := [
		["l_304", Vector3(0.0, 3.85, -59.0), 11.0, 1.5, Color("ffbe78")],
		["l_302", Vector3(0.0, 3.85, -48.0), 12.0, 2.0, Color("ffd296")],
		["l_nc_1", Vector3(0.0, 3.85, -36.0), 11.0, 1.6, Color("ffc884")],
		["l_nc_2", Vector3(0.0, 3.85, -24.0), 11.0, 1.6, Color("ffc884")],
		["l_nc_3", Vector3(0.0, 3.85, -14.0), 11.0, 1.6, Color("ffc884")],
		["l_alca", Vector3(-7.5, 3.85, -31.0), 9.0, 1.6, Color("ffcb88")],
		["l_alcb", Vector3(7.5, 3.85, -19.0), 9.0, 1.6, Color("ffcb88")],
		["l_atr_c", Vector3(0.0, 3.9, 2.0), 18.0, 2.5, Color("ffd69c")],
		["l_atr_nw", Vector3(-9.0, 3.85, -5.0), 14.0, 1.7, Color("ffc986")],
		["l_atr_ne", Vector3(9.0, 3.85, -5.0), 14.0, 1.7, Color("ffc986")],
		["l_atr_sw", Vector3(-9.0, 3.85, 9.0), 14.0, 1.7, Color("ffc986")],
		["l_atr_se", Vector3(9.0, 3.85, 9.0), 14.0, 1.7, Color("ffc986")],
		["l_dvest", Vector3(-19.0, 3.85, 2.0), 12.0, 1.9, Color("ffd092")],
		["l_dsal_e", Vector3(-30.0, 3.85, 2.0), 15.0, 2.1, Color("ffd092")],
		["l_dsal_w", Vector3(-40.0, 3.85, 2.0), 15.0, 2.1, Color("ffd092")],
		["l_pantry", Vector3(-51.0, 3.85, 2.0), 12.0, 1.8, Color("ffca86")],
		["l_aant", Vector3(19.0, 3.85, 2.0), 12.0, 1.9, Color("ffd092")],
		["l_read_w", Vector3(30.0, 3.85, 2.0), 15.0, 2.1, Color("ffd092")],
		["l_read_e", Vector3(39.0, 3.85, 2.0), 15.0, 2.1, Color("ffd092")],
		["l_vault", Vector3(50.0, 3.85, 2.0), 12.0, 1.9, Color("ffca88")],
		["l_wait_nw", Vector3(-22.0, 3.85, 22.0), 18.0, 2.2, Color("ffcb8a")],
		["l_wait_sw", Vector3(-22.0, 3.85, 34.0), 18.0, 2.2, Color("ffcb8a")],
		["l_wait_ne", Vector3(22.0, 3.85, 22.0), 18.0, 2.2, Color("ffcb8a")],
		["l_wait_se", Vector3(22.0, 3.85, 34.0), 18.0, 2.2, Color("ffcb8a")],
		["l_lift_n", Vector3(0.0, 3.85, 20.0), 11.0, 1.6, Color("ffb86c")],
		["l_lift_s", Vector3(0.0, 3.85, 34.0), 11.0, 1.6, Color("ffb86c")],
		["l_desk_c", Vector3(0.0, 3.85, 50.0), 16.0, 2.4, Color("ffd89e")],
		["l_desk_w", Vector3(-9.0, 3.85, 50.0), 13.0, 1.8, Color("ffcb88")],
		["l_desk_e", Vector3(9.0, 3.85, 50.0), 13.0, 1.8, Color("ffcb88")],
		["l_exit_n", Vector3(0.0, 3.85, 63.0), 15.0, 2.2, Color("ffd494")],
		["l_exit_s", Vector3(0.0, 3.85, 72.0), 15.0, 2.5, Color("ffe0a8")],
	]
	for entry in lights:
		_add_ceiling_chandelier(ceil_root, entry[0], entry[1], entry[2], entry[3], entry[4], mat_brass)

static func _add_ceiling_chandelier(parent: Node3D, n: String, pos: Vector3, light_range: float, energy: float, col: Color, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = n
	holder.position = pos
	parent.add_child(holder)

	var rod := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.035
	cm.height = 0.35
	rod.mesh = cm
	rod.position = Vector3(0.0, 0.17, 0.0)
	rod.material_override = mat_brass
	holder.add_child(rod)

	var globe := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.28
	globe.mesh = sm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = col
	gm.emission_enabled = true
	gm.emission = col
	gm.emission_energy_multiplier = 2.2
	globe.material_override = gm
	holder.add_child(globe)

	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.35
	l.position = Vector3(0.0, -0.22, 0.0)
	holder.add_child(l)

# ==============================================================================
# HEAVILY FURNISHED INTERIOR WITH SOLID LAYER-1 COLLIDERS
# ==============================================================================

static func _add_furniture_with_collider(parent: Node3D, catalog_kind: String, catalog_id: String, pos: Vector3, yaw: float, col_size: Vector3, params: Dictionary = {}, uniform_scale: float = 1.0, preset_override: String = "") -> Node3D:
	var node: Node3D = null
	if catalog_kind == "glb":
		node = FurnitureCatalog.spawn_glb(parent, catalog_id, pos, yaw, uniform_scale, preset_override)
	else:
		node = FurnitureCatalog.spawn_recipe(parent, catalog_id, pos, yaw, params, preset_override)
	if node == null:
		node = Node3D.new()
		node.name = "Fallback_" + catalog_id
		node.position = pos
		node.rotation.y = yaw
		parent.add_child(node)

	var body := StaticBody3D.new()
	body.name = "SolidCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(0.0, col_size.y * 0.5, 0.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = col_size
	cs.shape = sh
	body.add_child(cs)
	node.add_child(body)
	return node

static func _build_interior_furniture(root: Node3D) -> void:
	var furn := Node3D.new()
	furn.name = "InteriorFurniture"
	root.add_child(furn)

	# --- Room 304 (x:-6..6, z:-64..-54) ---
	_add_furniture_with_collider(furn, "recipe", "bed", Vector3(-4.2, 0.0, -62.0), PI * 0.5, Vector3(1.2, 0.9, 2.0))
	_add_furniture_with_collider(furn, "recipe", "bedside_cabinet", Vector3(-4.8, 0.0, -56.2), PI * 0.5, Vector3(0.7, 0.85, 0.6))
	_add_furniture_with_collider(furn, "recipe", "dining_table", Vector3(-3.2, 0.0, -60.0), 0.0, Vector3(1.4, 0.8, 0.9))
	_add_furniture_with_collider(furn, "recipe", "crates", Vector3(4.5, 0.0, -62.2), 0.2, Vector3(1.1, 1.0, 1.1))
	_add_furniture_with_collider(furn, "recipe", "privacy_screen", Vector3(4.6, 0.0, -56.0), -0.4, Vector3(1.5, 1.9, 0.3))

	# --- Room 302 (x:-6..6, z:-54..-42; spawn at (0,0.05,-48)) ---
	# Note: hero bed_turned_down (-4.2,-51.5) & anchor_desk_302 (-4.4,-47.0) are in manifest objects + colliders below
	_add_furniture_with_collider(furn, "recipe", "bedside_cabinet", Vector3(-4.8, 0.0, -49.5), PI * 0.5, Vector3(0.65, 0.8, 0.65))
	_add_furniture_with_collider(furn, "recipe", "linen_cabinet", Vector3(4.6, 0.0, -51.5), -PI * 0.5, Vector3(1.1, 2.0, 0.65))
	_add_furniture_with_collider(furn, "recipe", "washstand", Vector3(4.7, 0.0, -45.0), -PI * 0.5, Vector3(0.95, 1.1, 0.6))
	_add_furniture_with_collider(furn, "recipe", "high_back_chair", Vector3(-3.1, 0.0, -47.0), -PI * 0.5, Vector3(0.65, 1.1, 0.65))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(4.8, 0.0, -48.5), 0.0, Vector3(0.45, 1.8, 0.45))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-4.8, 0.0, -43.4), 0.0, Vector3(0.6, 1.2, 0.6))
	_add_furniture_with_collider(furn, "glb", "manor_chest", Vector3(4.5, 0.0, -43.4), -PI * 0.5, Vector3(1.0, 0.75, 0.65))

	# --- North Corridor (x:-3.5..3.5, z:-42..-10; keep x:-1.3..1.3 >= 2.6m clear!) ---
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-2.6, 0.0, -39.5), 0.0, Vector3(0.55, 1.1, 0.55))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(2.6, 0.0, -39.5), 0.0, Vector3(0.55, 1.1, 0.55))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(2.65, 0.0, -26.5), -PI * 0.5, Vector3(1.4, 0.75, 0.55))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(-2.65, 0.0, -14.5), PI * 0.5, Vector3(1.4, 0.75, 0.55))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(2.6, 0.0, -12.0), 0.0, Vector3(0.45, 1.8, 0.45))

	# --- Alcove A (x:-11.5..-3.5, z:-35..-27; hearth at -7.5,-31) ---
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(-10.5, 0.0, -33.5), PI * 0.5, Vector3(1.5, 2.2, 0.55))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(-10.4, 0.0, -28.5), PI * 0.5, Vector3(1.3, 0.75, 0.55))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(-10.5, 0.0, -27.8), 0.0, Vector3(0.45, 1.8, 0.45))

	# --- Alcove B (x:3.5..11.5, z:-23..-15; hearth at 7.5,-19) ---
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(10.5, 0.0, -21.5), -PI * 0.5, Vector3(1.5, 2.2, 0.55))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(10.4, 0.0, -16.5), -PI * 0.5, Vector3(1.3, 0.75, 0.55))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(10.5, 0.0, -15.8), 0.0, Vector3(0.45, 1.8, 0.45))

	# --- Pendulum Atrium (x:-14..14, z:-10..14; clear N/S/E/W axes >= 4m!) ---
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(-9.5, 0.0, -8.5), 0.0, Vector3(1.8, 0.8, 0.6))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(9.5, 0.0, -8.5), 0.0, Vector3(1.8, 0.8, 0.6))
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(-12.8, 0.0, -6.5), PI * 0.5, Vector3(1.8, 2.3, 0.55))
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(12.8, 0.0, -6.5), -PI * 0.5, Vector3(1.8, 2.3, 0.55))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-12.5, 0.0, -1.5), 0.0, Vector3(0.7, 1.4, 0.7))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(12.5, 0.0, -1.5), 0.0, Vector3(0.7, 1.4, 0.7))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-12.5, 0.0, 5.8), 0.0, Vector3(0.7, 1.4, 0.7))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(12.5, 0.0, 5.8), 0.0, Vector3(0.7, 1.4, 0.7))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(-5.0, 0.0, -8.5), 0.0, Vector3(0.45, 1.8, 0.45))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(5.0, 0.0, -8.5), 0.0, Vector3(0.45, 1.8, 0.45))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(-12.6, 0.0, 10.5), PI * 0.5, Vector3(1.6, 0.8, 0.6))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(12.6, 0.0, 10.5), -PI * 0.5, Vector3(1.6, 0.8, 0.6))

	# --- Dining Vestibule (x:-24..-14, z:-4..8; clear center z=2) ---
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-15.5, 0.0, -2.8), 0.0, Vector3(0.65, 1.2, 0.65))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-22.5, 0.0, -2.8), 0.0, Vector3(0.65, 1.2, 0.65))
	_add_furniture_with_collider(furn, "recipe", "linen_cabinet", Vector3(-19.0, 0.0, 6.8), PI, Vector3(1.4, 2.0, 0.65))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(-16.0, 0.0, 6.8), 0.0, Vector3(0.45, 1.8, 0.45))

	# --- Dining Salon (x:-46..-24, z:-6..10; clear center walkway around z=2 except hero table at -33,2) ---
	_add_furniture_with_collider(furn, "glb", "manor_table_long", Vector3(-28.0, 0.0, -3.8), 0.0, Vector3(2.4, 0.85, 1.0))
	_add_furniture_with_collider(furn, "glb", "manor_chair", Vector3(-28.0, 0.0, -4.8), 0.0, Vector3(0.6, 1.0, 0.6))
	_add_furniture_with_collider(furn, "glb", "manor_table_long", Vector3(-39.0, 0.0, -3.8), 0.0, Vector3(2.4, 0.85, 1.0))
	_add_furniture_with_collider(furn, "glb", "manor_chair", Vector3(-39.0, 0.0, -4.8), 0.0, Vector3(0.6, 1.0, 0.6))
	_add_furniture_with_collider(furn, "glb", "brass_candle_triple", Vector3(-28.0, 0.82, -3.8), 0.0, Vector3(0.3, 0.4, 0.3))
	_add_furniture_with_collider(furn, "glb", "brass_candle_triple", Vector3(-39.0, 0.82, -3.8), 0.0, Vector3(0.3, 0.4, 0.3))
	_add_furniture_with_collider(furn, "recipe", "crockery_shelf", Vector3(-26.0, 0.0, 8.8), PI, Vector3(1.8, 2.1, 0.6))
	_add_furniture_with_collider(furn, "recipe", "dining_table", Vector3(-32.5, 0.0, 7.8), 0.0, Vector3(1.8, 0.85, 1.0))
	_add_furniture_with_collider(furn, "glb", "academy_side_chair", Vector3(-32.5, 0.0, 8.9), PI, Vector3(0.6, 1.0, 0.6))
	_add_furniture_with_collider(furn, "recipe", "privacy_screen", Vector3(-44.6, 0.0, -3.8), 0.3, Vector3(1.5, 1.9, 0.35))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-44.6, 0.0, 8.5), 0.0, Vector3(0.7, 1.3, 0.7))

	# --- Service Pantry (x:-56..-46, z:-4..8; seal_1_dining at -52,1.1,2) ---
	_add_furniture_with_collider(furn, "recipe", "stove", Vector3(-54.4, 0.0, -2.2), PI * 0.5, Vector3(1.2, 1.2, 1.4))
	_add_furniture_with_collider(furn, "recipe", "work_counter", Vector3(-50.5, 0.0, -2.8), 0.0, Vector3(2.2, 0.95, 0.8))
	_add_furniture_with_collider(furn, "recipe", "crockery_shelf", Vector3(-50.5, 0.0, 6.8), PI, Vector3(1.8, 2.1, 0.6))
	_add_furniture_with_collider(furn, "glb", "supply_crates", Vector3(-54.4, 0.0, 6.2), 0.2, Vector3(1.2, 1.1, 1.2))

	# --- Archive Antechamber (x:14..24, z:-4..8; anchor_desk_arc at 19,0,-2; hearth at 19,0,6) ---
	_add_furniture_with_collider(furn, "recipe", "pedestal_desk", Vector3(19.0, 0.0, -2.0), 0.0, Vector3(1.6, 0.85, 0.9))
	_add_furniture_with_collider(furn, "recipe", "banker_lamp", Vector3(19.4, 0.82, -2.0), 0.0, Vector3(0.3, 0.4, 0.3), {"light_energy": 1.0})
	_add_furniture_with_collider(furn, "recipe", "high_back_chair", Vector3(19.0, 0.0, -3.1), 0.0, Vector3(0.65, 1.1, 0.65))
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(15.2, 0.0, -2.5), PI * 0.5, Vector3(1.5, 2.2, 0.55))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(22.8, 0.0, -2.8), 0.0, Vector3(0.65, 1.2, 0.65))

	# --- Reading Room (x:24..44, z:-6..10; antimeme_code at 34,1.6,-5.2) ---
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(28.0, 0.0, -4.8), 0.0, Vector3(2.2, 2.3, 0.55), {"width": 2.2, "bays": 2, "shelves": 4})
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(40.0, 0.0, -4.8), 0.0, Vector3(2.2, 2.3, 0.55), {"width": 2.2, "bays": 2, "shelves": 4})
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(28.0, 0.0, 8.8), PI, Vector3(2.2, 2.3, 0.55), {"width": 2.2, "bays": 2, "shelves": 4})
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(40.0, 0.0, 8.8), PI, Vector3(2.2, 2.3, 0.55), {"width": 2.2, "bays": 2, "shelves": 4})
	_add_furniture_with_collider(furn, "glb", "manor_table_long", Vector3(34.0, 0.0, 6.2), 0.0, Vector3(2.4, 0.85, 1.0))
	_add_furniture_with_collider(furn, "glb", "manor_chair", Vector3(33.2, 0.0, 5.2), PI, Vector3(0.6, 1.0, 0.6))
	_add_furniture_with_collider(furn, "glb", "manor_chair", Vector3(34.8, 0.0, 5.2), PI, Vector3(0.6, 1.0, 0.6))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(31.5, 0.0, 6.2), 0.0, Vector3(0.45, 1.8, 0.45))

	# --- Archive Vault (x:44..56, z:-4..8; telegraph_i02 at 50,1.1,-2; seal_2 at 52,1.1,2) ---
	_add_furniture_with_collider(furn, "recipe", "work_counter", Vector3(50.0, 0.0, -2.2), 0.0, Vector3(2.0, 0.95, 0.8))
	_add_furniture_with_collider(furn, "glb", "manor_shelf_large", Vector3(54.8, 0.0, -1.8), -PI * 0.5, Vector3(1.8, 2.2, 0.65))
	_add_furniture_with_collider(furn, "glb", "manor_shelf_large", Vector3(54.8, 0.0, 5.8), -PI * 0.5, Vector3(1.8, 2.2, 0.65))
	_add_furniture_with_collider(furn, "glb", "supply_crates", Vector3(47.2, 0.0, 6.4), 0.1, Vector3(1.2, 1.1, 1.2))

	# --- Waiting Concourse (x:-34..34, z:14..42, partitioned by lift x:-4.5..4.5) ---
	# West hall benches & props (keep x=-9 corridor and -26,28 hearth clear!)
	for bz in [18.5, 25.5, 32.5]:
		_add_furniture_with_collider(furn, "recipe", "bench", Vector3(-21.5, 0.0, bz), 0.0, Vector3(2.2, 0.8, 0.65))
		_add_furniture_with_collider(furn, "recipe", "bench", Vector3(21.5, 0.0, bz), 0.0, Vector3(2.2, 0.8, 0.65))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-32.2, 0.0, 16.0), 0.0, Vector3(0.75, 1.4, 0.75))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-32.2, 0.0, 40.0), 0.0, Vector3(0.75, 1.4, 0.75))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(32.2, 0.0, 16.0), 0.0, Vector3(0.75, 1.4, 0.75))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(32.2, 0.0, 40.0), 0.0, Vector3(0.75, 1.4, 0.75))
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(32.5, 0.0, 28.0), -PI * 0.5, Vector3(2.2, 2.3, 0.6))
	_add_furniture_with_collider(furn, "glb", "supply_crates", Vector3(-32.0, 0.0, 21.0), 0.15, Vector3(1.2, 1.1, 1.2))
	_add_furniture_with_collider(furn, "glb", "manor_chest", Vector3(32.0, 0.0, 21.0), -PI * 0.5, Vector3(1.1, 0.8, 0.7))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(-6.2, 0.0, 28.0), 0.0, Vector3(0.45, 1.8, 0.45))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(6.2, 0.0, 28.0), 0.0, Vector3(0.45, 1.8, 0.45))

	# --- Clocktower Front Desk (x:-14..14, z:42..58; front desk at (0,0,50) in manifest) ---
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(-12.8, 0.0, 45.0), PI * 0.5, Vector3(2.0, 2.3, 0.55))
	_add_furniture_with_collider(furn, "recipe", "bookshelf", Vector3(12.8, 0.0, 45.0), -PI * 0.5, Vector3(2.0, 2.3, 0.55))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(-12.6, 0.0, 54.5), PI * 0.5, Vector3(1.8, 0.8, 0.6))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(12.6, 0.0, 54.5), -PI * 0.5, Vector3(1.8, 0.8, 0.6))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-5.0, 0.0, 56.2), 0.0, Vector3(0.7, 1.3, 0.7))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(5.0, 0.0, 56.2), 0.0, Vector3(0.7, 1.3, 0.7))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(-3.2, 0.0, 50.0), 0.0, Vector3(0.45, 1.8, 0.45))
	_add_furniture_with_collider(furn, "recipe", "floor_lamp", Vector3(3.2, 0.0, 50.0), 0.0, Vector3(0.45, 1.8, 0.45))

	# --- Platform Exit (x:-12..12, z:58..76; ledger at -6,1.1,63; exit arch at 0,0.2,73) ---
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(-10.2, 0.0, 68.0), PI * 0.5, Vector3(2.2, 0.8, 0.65))
	_add_furniture_with_collider(furn, "recipe", "bench", Vector3(10.2, 0.0, 68.0), -PI * 0.5, Vector3(2.2, 0.8, 0.65))
	_add_furniture_with_collider(furn, "glb", "supply_crates", Vector3(9.8, 0.0, 61.0), -0.2, Vector3(1.3, 1.1, 1.2))
	_add_furniture_with_collider(furn, "recipe", "potted_plant", Vector3(-10.2, 0.0, 60.5), 0.0, Vector3(0.7, 1.3, 0.7))

# ==============================================================================
# 100% 3D VISIBLE RULE OBJECTS + DYNAMIC VISUAL FEEDBACK
# ==============================================================================

static func _build_rule_objects(root: Node3D, vision_nodes: Dictionary, visual_refs: Dictionary, mat_brass: Material, mat_iron: Material, mat_copper: Material, mat_walnut: Material, mat_marble: Material, mat_cream: Material, mat_oxblood: Material) -> void:
	var props := Node3D.new()
	props.name = "RuleObjects3D"
	root.add_child(props)

	var _vm := func(id: String, pos: Vector3, sz: Vector3, tag: String, room: String, state: String = "normal") -> StaticBody3D:
		var marker := _add_vision_marker(props, id, pos, sz, tag, room, state)
		vision_nodes[id] = marker
		return marker

	# --- 1. Companion Hale at (2.4, 0, -58.5) ---
	var hale_node := Node3D.new()
	hale_node.name = "HaleActor3D"
	hale_node.position = Vector3(2.4, 0.0, -58.5)
	hale_node.rotation.y = -PI * 0.65
	props.add_child(hale_node)
	var attached := Roster.attach(hale_node, "hale")
	if not attached:
		_build_stylized_figure(hale_node, Color("3c342e"), Color("c8a98a"), Color("222026"))
	_add_local_collider(hale_node, Vector3(0.7, 1.8, 0.7))
	visual_refs["hale_actor"] = hale_node
	_vm.call("hale_actor", Vector3(2.4, 1.2, -58.5), Vector3(1.2, 2.0, 1.2), "companion_hale", "room_304", "telegraph_valve")

	# --- 2. Hanging Brass Cage Gas Lamps (dynamically cyan-green #22ffbb when cyan!) ---
	var lamp_specs := [
		["lamp_304", Vector3(0.0, 3.4, -59.0), "room_304", "cyan"],
		["lamp_nc_1", Vector3(0.0, 3.4, -32.0), "north_corridor", "normal"],
		["lamp_nc_2", Vector3(0.0, 3.4, -19.0), "north_corridor", "normal"],
		["lamp_wait_w", Vector3(-20.0, 3.4, 28.0), "waiting_concourse", "normal"],
	]
	for ls in lamp_specs:
		var lid: String = ls[0]
		var lpos: Vector3 = ls[1]
		var lroom: String = ls[2]
		var lstate: String = ls[3]
		visual_refs[lid] = _build_gas_lamp(props, lid, lpos, mat_brass, lstate == "cyan")
		_vm.call(lid, lpos, Vector3(2.4, 0.9, 2.4), "gas_lamp", lroom, lstate)

	# --- 3. Vertical Polished Copper Pipes bolted to walls ---
	var pipe_specs := [
		["pipe_304", Vector3(5.2, 1.4, -59.0), "room_304"],
		["pipe_nc_1", Vector3(3.1, 1.4, -33.0), "north_corridor"],
		["pipe_nc_2", Vector3(-3.1, 1.4, -20.0), "north_corridor"],
		["pipe_wait_w", Vector3(-32.8, 1.4, 28.0), "waiting_concourse"],
	]
	for ps in pipe_specs:
		_build_copper_pipe(props, ps[0], ps[1], mat_copper, mat_brass)
		_vm.call(ps[0], ps[1], Vector3(1.3, 2.2, 1.3), "copper_pipe", ps[2], "ready")

	# --- 4. Warm Hearth Tiles (marble slab + glowing brass border + cast-iron brazier + warm OmniLight3D) ---
	var hearth_specs := [
		["hearth_302", Vector3(0.0, 0.0, -48.0), "room_302", Vector3(0.0, 0.0, -2.0)],
		["hearth_alca", Vector3(-7.5, 0.0, -31.0), "alcove_a", Vector3(-1.8, 0.0, 0.0)],
		["hearth_alcb", Vector3(7.5, 0.0, -19.0), "alcove_b", Vector3(1.8, 0.0, 0.0)],
		["hearth_atrium", Vector3(0.0, 0.0, -5.0), "pendulum_atrium", Vector3(0.0, 0.0, -1.9)],
		["hearth_dining", Vector3(-41.0, 0.0, 7.0), "dining_salon", Vector3(0.0, 0.0, 1.8)],
		["hearth_archive", Vector3(19.0, 0.0, 6.0), "archive_antechamber", Vector3(0.0, 0.0, 1.3)],
		["hearth_wait_w", Vector3(-26.0, 0.0, 28.0), "waiting_concourse", Vector3(-1.9, 0.0, 0.0)],
		["hearth_desk", Vector3(-9.0, 0.0, 50.0), "clocktower_desk", Vector3(-1.9, 0.0, 0.0)],
	]
	for hs in hearth_specs:
		var hl := _build_warm_hearth(props, hs[0], hs[1], hs[3], mat_marble, mat_brass, mat_iron)
		visual_refs["hearth_lights"].append(hl)
		_vm.call(hs[0], hs[1] + Vector3(0.0, 0.12, 0.0), Vector3(4.6, 0.24, 4.6), "warm_tile", hs[2], "warm")

	# --- 5. Foucault Pendulum Bob (0, 2.2, 2) + Brouwer Fixed Point (0, 0.05, 2) ---
	visual_refs["pendulum_bob"] = _build_pendulum(props, Vector3(0.0, 4.15, 2.0), mat_brass)
	_vm.call("pendulum_bob", Vector3(0.0, 2.2, 2.0), Vector3(4.2, 1.8, 4.2), "foucault_pendulum", "pendulum_atrium", "safe")

	visual_refs["fixed_point_s03"] = _build_fixed_point_s03(props, Vector3(0.0, 0.05, 2.0), mat_marble, mat_brass, mat_cream)
	_vm.call("fixed_point_s03", Vector3(0.0, 0.15, 2.0), Vector3(2.8, 0.3, 2.8), "brouwer_pin", "pendulum_atrium", "idle")

	# --- 6. Phase Gate Archways & Overhead Phase Lanterns ---
	visual_refs["gate_west_sign"] = _build_phase_gate(props, "gate_west_sign", Vector3(-13.4, 2.8, 2.0), PI * 0.5, mat_iron, mat_brass)
	_vm.call("gate_west_sign", Vector3(-13.4, 2.8, 2.0), Vector3(0.8, 0.9, 3.4), "t01_gate", "pendulum_atrium", "open")

	visual_refs["gate_east_sign"] = _build_phase_gate(props, "gate_east_sign", Vector3(13.4, 2.8, 2.0), PI * 0.5, mat_iron, mat_brass)
	_vm.call("gate_east_sign", Vector3(13.4, 2.8, 2.0), Vector3(0.8, 0.9, 3.4), "t01_gate", "pendulum_atrium", "open")

	visual_refs["gate_exit_sign"] = _build_phase_gate(props, "gate_exit_sign", Vector3(0.0, 2.8, 66.0), 0.0, mat_iron, mat_brass)
	_vm.call("gate_exit_sign", Vector3(0.0, 2.8, 66.0), Vector3(3.8, 0.9, 0.9), "t01_exit_gate", "platform_exit", "locked")

	# --- 7. Room 302 & 304 Story / Anchor Props ---
	_build_notice_board(props, "notice_302", Vector3(2.4, 1.55, -53.5), 0.0, "夜间住客须知\nSAFETY NOTICE", mat_walnut, mat_brass, mat_cream)
	_vm.call("notice_302", Vector3(2.4, 1.55, -53.5), Vector3(1.4, 1.0, 0.5), "official_notice", "room_302", "unread")

	_build_charred_page(props, Vector3(-3.2, 0.85, -60.0), mat_brass)
	_vm.call("page_304", Vector3(-3.2, 0.85, -60.0), Vector3(1.4, 0.6, 1.4), "charred_page_304", "room_304", "unread")

	_build_anchor_plate(props, "anchor_desk_302", Vector3(-4.4, 0.86, -47.0), mat_brass)
	_vm.call("anchor_desk_302", Vector3(-4.4, 1.1, -47.0), Vector3(1.8, 1.2, 1.6), "s02_anchor_desk", "room_302", "unanchored")

	# --- 8. North Corridor Brass Thresholds & Wallpaper Strip markers ---
	_add_visual_strip(props, "BrassThreshA", Vector3(-3.5, 0.02, -31.0), Vector3(0.35, 0.04, 3.6), mat_brass)
	_vm.call("thresh_alca", Vector3(-3.6, 0.15, -31.0), Vector3(1.2, 0.3, 3.4), "copper_threshold", "alcove_a", "ready")
	_add_visual_strip(props, "BrassThreshB", Vector3(3.5, 0.02, -19.0), Vector3(0.35, 0.04, 3.6), mat_brass)
	_vm.call("thresh_alcb", Vector3(3.6, 0.15, -19.0), Vector3(1.2, 0.3, 3.4), "copper_threshold", "alcove_b", "ready")
	_vm.call("wallpaper_nc", Vector3(-3.2, 1.55, -26.0), Vector3(0.5, 2.0, 28.0), "wallpaper_strip", "north_corridor", "steady")
	_vm.call("chime_indicator", Vector3(0.0, 3.0, 12.0), Vector3(4.5, 0.8, 1.0), "t02_chime", "pendulum_atrium", "quiet")

	# --- 9. Dining Wing: Boot U-02, Shoe Rack, Literal Sign C-03, Luggage Cart C-03, Seal 1 ---
	visual_refs["boot_u02"] = _build_displaced_boot(props, "BootU02_Table", Vector3(-33.0, 0.85, 2.0), true)
	_vm.call("boot_u02", Vector3(-33.0, 0.85, 2.0), Vector3(1.8, 0.8, 1.8), "displaced_boot", "dining_salon", "on_table")

	var rack_node := _build_shoe_rack(props, Vector3(-19.0, 0.0, -2.0), mat_walnut, mat_brass)
	var ret_boot := _build_displaced_boot(rack_node, "BootU02_Returned", Vector3(0.0, 0.42, 0.0), false)
	ret_boot.visible = false
	visual_refs["returned_boot"] = ret_boot
	_vm.call("shoerack_u02", Vector3(-19.0, 0.4, -2.0), Vector3(1.8, 0.9, 1.4), "shoe_rack", "dining_vestibule", "empty")

	_build_hanging_marble_sign(props, Vector3(-34.0, 2.8, 2.0), "禁止徒步踏足\nNO WALKING ON FLOOR", mat_marble, mat_brass)
	_vm.call("sign_c03", Vector3(-34.0, 2.8, 2.0), Vector3(0.9, 0.9, 3.4), "literal_sign_c03", "dining_salon", "active")

	_build_luggage_cart(props, Vector3(-30.0, 0.0, -2.5), mat_brass, mat_iron, mat_walnut, mat_oxblood)
	_vm.call("cart_c03", Vector3(-30.0, 0.6, -2.5), Vector3(1.8, 1.3, 1.6), "luggage_cart", "dining_salon", "ready")

	visual_refs["seal_1_dining"] = _build_seal_pedestal(props, "Seal1Dining", Vector3(-52.0, 0.0, 2.0), mat_walnut, mat_brass, Color("d8382c"))
	_vm.call("seal_1_dining", Vector3(-52.0, 1.1, 2.0), Vector3(1.8, 1.4, 1.8), "relay_seal_1", "service_pantry", "available")

	# --- 10. Archive Wing: Anchor Desk, Antimeme Code, Antimeme Wall, Telegraph I-02, Seal 2 ---
	_build_anchor_plate(props, "anchor_desk_arc", Vector3(19.0, 0.86, -2.0), mat_brass)
	_vm.call("anchor_desk_arc", Vector3(19.0, 1.1, -2.0), Vector3(1.8, 1.2, 1.6), "s02_anchor_desk", "archive_antechamber", "unanchored")

	_build_antimeme_chalkboard(props, Vector3(34.0, 1.6, -5.2), mat_walnut, mat_brass)
	_vm.call("antimeme_code", Vector3(34.0, 1.6, -5.2), Vector3(2.2, 1.4, 0.8), "antimeme_code", "reading_room", "visible")

	visual_refs["antimeme_wall"] = _build_antimeme_wall(props, Vector3(44.2, 1.8, 2.0), mat_walnut, mat_brass)
	_vm.call("antimeme_wall", Vector3(44.2, 1.8, 2.0), Vector3(1.2, 2.8, 3.4), "antimeme_door", "archive_vault", "erased")

	visual_refs["telegraph_i02"] = _build_telegraph_station(props, Vector3(50.0, 0.95, -2.0), mat_brass, mat_iron, mat_walnut)
	_vm.call("telegraph_i02", Vector3(50.0, 1.1, -2.0), Vector3(2.0, 1.3, 1.6), "i02_telegraph", "archive_vault", "ready")

	visual_refs["seal_2_archive"] = _build_seal_pedestal(props, "Seal2Archive", Vector3(52.0, 0.0, 2.0), mat_walnut, mat_brass, Color("2e7cd6"))
	_vm.call("seal_2_archive", Vector3(52.0, 1.1, 2.0), Vector3(1.8, 1.4, 1.8), "relay_seal_2", "archive_vault", "available")

	# --- 11. Waiting Concourse: 4 Cloaked Strangers + Tally Station + Revolving Lift ---
	var stranger_specs := [
		["stranger_w1", Vector3(-17.0, 0.0, 23.0), "active"],
		["stranger_w2", Vector3(-14.0, 0.0, 34.0), "inactive"],
		["stranger_e1", Vector3(17.0, 0.0, 23.0), "active"],
		["stranger_e2", Vector3(14.0, 0.0, 34.0), "inactive"],
	]
	for ss in stranger_specs:
		var sid: String = ss[0]
		var spos: Vector3 = ss[1]
		visual_refs[sid] = _build_stranger_figure(props, sid, spos)
		_vm.call(sid, spos + Vector3(0.0, 1.2, 0.0), Vector3(1.6, 2.2, 1.6), "i04_stranger", "waiting_concourse", ss[2])

	_build_tally_station(props, Vector3(-27.0, 0.0, 36.0), mat_walnut, mat_brass)
	_vm.call("tally_station", Vector3(-27.0, 1.1, 36.0), Vector3(2.0, 1.4, 1.8), "station_tally", "waiting_concourse", "available")

	_build_lift_gate(props, "LiftEntry", Vector3(0.0, 0.0, 16.0), mat_iron, mat_brass)
	_vm.call("lift_entry", Vector3(0.0, 1.8, 16.0), Vector3(3.4, 2.2, 1.4), "s05_lift", "revolving_lift", "active")
	_build_lift_gate(props, "LiftMid", Vector3(0.0, 0.0, 28.0), mat_iron, mat_brass)
	_vm.call("lift_mid", Vector3(0.0, 1.8, 28.0), Vector3(3.4, 2.2, 1.4), "s05_lift", "revolving_lift", "active")

	# --- 12. Clocktower Desk: East Candlestick, Causal Scale, Checkout Bell ---
	# Decorative west twin candlestick for visual symmetry contrast
	_build_candlestick_stand(props, "WestCandlestickTwin", Vector3(-11.0, 0.0, 49.0), mat_walnut, mat_brass)
	visual_refs["east_candlestick"] = _build_candlestick_stand(props, "EastCandlestick", Vector3(11.0, 0.0, 49.0), mat_walnut, mat_brass)
	_vm.call("east_candlestick", Vector3(11.0, 1.1, 49.0), Vector3(1.6, 1.6, 1.6), "s06_candlestick", "clocktower_desk", "symmetric")

	visual_refs["causal_scale"] = _build_causal_scale(props, Vector3(8.0, 0.0, 51.0), mat_walnut, mat_brass)
	_vm.call("causal_scale", Vector3(8.0, 1.1, 51.0), Vector3(1.8, 1.4, 1.8), "b01_scale", "clocktower_desk", "balanced")

	_build_checkout_bell(props, Vector3(0.0, 1.12, 50.0), mat_brass)
	_vm.call("checkout_bell", Vector3(0.0, 1.15, 50.0), Vector3(2.4, 1.2, 1.8), "c01_checkout", "clocktower_desk", "pending")
	_vm.call("chime_desk", Vector3(0.0, 3.0, 44.0), Vector3(4.5, 0.8, 1.0), "t02_chime", "clocktower_desk", "quiet")

	# --- 13. Platform Exit: Passenger Ledger & Golden Exit Arch ---
	_build_passenger_ledger(props, Vector3(-6.0, 0.0, 63.0), mat_walnut, mat_brass, mat_cream)
	_vm.call("passenger_ledger", Vector3(-6.0, 1.1, 63.0), Vector3(1.8, 1.4, 1.8), "i01_ledger", "platform_exit", "unsigned")

	_build_exit_arch(props, Vector3(0.0, 0.0, 73.0), mat_brass, mat_iron)
	_vm.call("exit_threshold", Vector3(0.0, 0.2, 73.0), Vector3(6.8, 0.5, 2.2), "exit_zone", "platform_exit", "ready")

# ==============================================================================
# DIEGETIC 3D WAYFINDING SIGNS
# ==============================================================================

static func _build_wayfinding_signs(root: Node3D, vision_nodes: Dictionary, mat_walnut: Material, mat_brass: Material) -> void:
	var wf_root := Node3D.new()
	wf_root.name = "WayfindingSigns"
	root.add_child(wf_root)

	var signs := [
		["wf_302_to_304", Vector3(-2.3, 2.35, -53.6), 0.0, "↑ 304 室\nROOM 304", "room_304", Vector3(0, 0, -1), "room_302"],
		["wf_304_to_302", Vector3(-2.3, 2.35, -54.4), PI, "↓ 302 室\nROOM 302", "room_302", Vector3(0, 0, 1), "room_304"],
		["wf_302_to_nc", Vector3(2.3, 2.35, -42.4), PI, "↓ 北翼长廊\nNORTH CORRIDOR", "north_corridor", Vector3(0, 0, 1), "room_302"],
		["wf_nc_to_alca", Vector3(-3.1, 2.35, -31.0), PI * 0.5, "← 铜门槛侧室 A\nALCOVE A", "alcove_a", Vector3(-1, 0, 0), "north_corridor"],
		["wf_nc_to_alcb", Vector3(3.1, 2.35, -19.0), -PI * 0.5, "→ 铜门槛侧室 B\nALCOVE B", "alcove_b", Vector3(1, 0, 0), "north_corridor"],
		["wf_nc_to_atrium", Vector3(2.1, 2.35, -10.8), PI, "↓ 傅科摆中庭\nPENDULUM ATRIUM", "pendulum_atrium", Vector3(0, 0, 1), "north_corridor"],
		["wf_atr_to_dining", Vector3(-13.4, 2.35, -0.5), PI * 0.5, "← 百年餐厅\nDINING WING", "dining_vestibule", Vector3(-1, 0, 0), "pendulum_atrium"],
		["wf_atr_to_archive", Vector3(13.4, 2.35, -0.5), -PI * 0.5, "→ 旧档案库\nARCHIVE WING", "archive_antechamber", Vector3(1, 0, 0), "pendulum_atrium"],
		["wf_atr_to_wait_w", Vector3(-9.0, 2.35, 13.4), PI, "↓ 候车大堂西\nWAITING HALL W", "waiting_concourse", Vector3(0, 0, 1), "pendulum_atrium"],
		["wf_atr_to_lift", Vector3(0.0, 2.35, 13.4), PI, "↓ 旋转捷径井\nREVOLVING LIFT", "revolving_lift", Vector3(0, 0, 1), "pendulum_atrium"],
		["wf_atr_to_wait_e", Vector3(9.0, 2.35, 13.4), PI, "↓ 候车大堂东\nWAITING HALL E", "waiting_concourse", Vector3(0, 0, 1), "pendulum_atrium"],
		["wf_dvest_to_dsalon", Vector3(-23.4, 2.35, -0.4), PI * 0.5, "← 百年餐厅\nDINING SALON", "dining_salon", Vector3(-1, 0, 0), "dining_vestibule"],
		["wf_dsalon_to_pantry", Vector3(-45.4, 2.35, -0.4), PI * 0.5, "← 后厨配餐间\nSERVICE PANTRY", "service_pantry", Vector3(-1, 0, 0), "dining_salon"],
		["wf_pantry_to_dsalon", Vector3(-46.6, 2.35, 4.4), -PI * 0.5, "→ 返回餐厅\nDINING SALON", "dining_salon", Vector3(1, 0, 0), "service_pantry"],
		["wf_aante_to_read", Vector3(23.4, 2.35, -0.4), -PI * 0.5, "→ 旧阅览室\nREADING ROOM", "reading_room", Vector3(1, 0, 0), "archive_antechamber"],
		["wf_read_to_vault", Vector3(43.4, 2.35, -0.4), -PI * 0.5, "→ 档案密库\nARCHIVE VAULT", "archive_vault", Vector3(1, 0, 0), "reading_room"],
		["wf_vault_to_read", Vector3(44.6, 2.35, 4.4), PI * 0.5, "← 返回阅览室\nREADING ROOM", "reading_room", Vector3(-1, 0, 0), "archive_vault"],
		["wf_wait_w_to_desk", Vector3(-9.0, 2.35, 41.4), PI, "↓ 钟楼前台\nCLOCKTOWER DESK", "clocktower_desk", Vector3(0, 0, 1), "waiting_concourse"],
		["wf_wait_e_to_desk", Vector3(9.0, 2.35, 41.4), PI, "↓ 钟楼前台\nCLOCKTOWER DESK", "clocktower_desk", Vector3(0, 0, 1), "waiting_concourse"],
		["wf_lift_to_desk", Vector3(0.0, 2.35, 41.4), PI, "↓ 钟楼前台\nCLOCKTOWER DESK", "clocktower_desk", Vector3(0, 0, 1), "revolving_lift"],
		["wf_desk_to_exit", Vector3(2.3, 2.35, 57.4), PI, "↓ 大都会站台\nPLATFORM EXIT", "platform_exit", Vector3(0, 0, 1), "clocktower_desk"],
	]
	for s in signs:
		_add_wayfinding_sign(wf_root, vision_nodes, s[0], s[1], s[2], s[3], s[4], s[5], s[6], mat_walnut, mat_brass)

static func _add_wayfinding_sign(parent: Node3D, vision_nodes: Dictionary, id: String, pos: Vector3, yaw: float, label_text: String, target_room: String, dir_vec: Vector3, room_id: String, mat_walnut: Material, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "Sign_" + id
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)

	_add_visual_strip(holder, "Plaque", Vector3.ZERO, Vector3(1.55, 0.56, 0.08), mat_walnut)
	_add_visual_strip(holder, "TrimTop", Vector3(0.0, 0.29, 0.0), Vector3(1.62, 0.05, 0.11), mat_brass)
	_add_visual_strip(holder, "TrimBot", Vector3(0.0, -0.29, 0.0), Vector3(1.62, 0.05, 0.11), mat_brass)

	for side in [1.0, -1.0]:
		var lbl := Label3D.new()
		lbl.text = label_text
		lbl.font_size = 28
		lbl.pixel_size = 0.0065
		lbl.modulate = Color("f6e3b4")
		lbl.outline_modulate = Color("1e140c")
		lbl.outline_size = 6
		lbl.position = Vector3(0.0, 0.0, 0.055 * side)
		if side < 0.0:
			lbl.rotation.y = PI
		holder.add_child(lbl)

	var vm := _add_vision_marker(parent, id, pos, Vector3(1.6, 0.7, 0.7), "wayfinding_sign", room_id, "active")
	vm.set_meta("vision_target", target_room)
	vm.set_meta("vision_dir", dir_vec.normalized())
	vision_nodes[id] = vm

# ==============================================================================
# RULE OBJECT 3D CONSTRUCTORS
# ==============================================================================

static func _build_gas_lamp(parent: Node3D, id: String, pos: Vector3, mat_brass: Material, start_cyan: bool) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "GasLamp_" + id
	holder.position = pos
	parent.add_child(holder)

	# Suspension chain up to ceiling (y=4.2)
	var chain := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.025
	cm.height = maxf(0.2, WALL_HEIGHT - pos.y)
	chain.mesh = cm
	chain.position = Vector3(0.0, cm.height * 0.5, 0.0)
	chain.material_override = mat_brass
	holder.add_child(chain)

	# Brass cage top/bottom caps + 4 vertical bars
	var cap := CylinderMesh.new()
	cap.top_radius = 0.22
	cap.bottom_radius = 0.26
	cap.height = 0.08
	var top_cap := MeshInstance3D.new()
	top_cap.mesh = cap
	top_cap.position = Vector3(0.0, 0.16, 0.0)
	top_cap.material_override = mat_brass
	holder.add_child(top_cap)

	var bot_cap := MeshInstance3D.new()
	bot_cap.mesh = cap
	bot_cap.position = Vector3(0.0, -0.22, 0.0)
	bot_cap.material_override = mat_brass
	holder.add_child(bot_cap)

	for i in 4:
		var ang := float(i) * PI * 0.5
		var bar := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.018
		bm.bottom_radius = 0.018
		bm.height = 0.38
		bar.mesh = bm
		bar.position = Vector3(cos(ang) * 0.21, -0.03, sin(ang) * 0.21)
		bar.material_override = mat_brass
		holder.add_child(bar)

	# Glowing gas mantle glass
	var mantle := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.30
	mantle.mesh = sm
	mantle.position = Vector3(0.0, -0.03, 0.0)
	var m_mat := StandardMaterial3D.new()
	var c := Color("22ffbb") if start_cyan else Color("ffbf70")
	m_mat.albedo_color = c
	m_mat.emission_enabled = true
	m_mat.emission = c
	m_mat.emission_energy_multiplier = 3.2 if start_cyan else 1.8
	mantle.material_override = m_mat
	holder.add_child(mantle)

	var light := OmniLight3D.new()
	light.light_color = c
	light.light_energy = 2.8 if start_cyan else 1.3
	light.omni_range = 9.5
	light.position = Vector3(0.0, -0.15, 0.0)
	holder.add_child(light)
	return {"root": holder, "light": light, "mantle_mat": m_mat}

static func _build_copper_pipe(parent: Node3D, id: String, pos: Vector3, mat_copper: Material, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "Pipe_" + id
	holder.position = Vector3(pos.x, 0.0, pos.z)
	parent.add_child(holder)

	var pipe := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.09
	cm.height = WALL_HEIGHT
	pipe.mesh = cm
	pipe.position = Vector3(0.0, WALL_HEIGHT * 0.5, 0.0)
	pipe.material_override = mat_copper
	holder.add_child(pipe)

	for by in [0.6, 1.6, 2.8, 3.7]:
		var ring := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.13
		rm.bottom_radius = 0.13
		rm.height = 0.08
		ring.mesh = rm
		ring.position = Vector3(0.0, by, 0.0)
		ring.material_override = mat_brass
		holder.add_child(ring)

	# Valve wheel at hand height (1.35m)
	var wheel := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.11
	tm.outer_radius = 0.16
	wheel.mesh = tm
	wheel.position = Vector3(0.0, 1.35, 0.14)
	wheel.rotation.x = PI * 0.5
	wheel.material_override = mat_brass
	holder.add_child(wheel)
	_add_local_collider(holder, Vector3(0.32, WALL_HEIGHT, 0.32))

static func _build_warm_hearth(parent: Node3D, id: String, pos: Vector3, brazier_offset: Vector3, mat_marble: Material, mat_brass: Material, mat_iron: Material) -> OmniLight3D:
	var holder := Node3D.new()
	holder.name = "Hearth_" + id
	holder.position = pos
	parent.add_child(holder)

	# Marble hearth slab + raised glowing brass border frame
	_add_visual_strip(holder, "Slab", Vector3(0.0, 0.025, 0.0), Vector3(4.2, 0.05, 4.2), mat_marble)
	var glow_brass := StandardMaterial3D.new()
	glow_brass.albedo_color = Color("d4a448")
	glow_brass.metallic = 0.85
	glow_brass.roughness = 0.28
	glow_brass.emission_enabled = true
	glow_brass.emission = Color("ff9e3b")
	glow_brass.emission_energy_multiplier = 0.45

	_add_visual_strip(holder, "BorderN", Vector3(0.0, 0.06, -2.1), Vector3(4.36, 0.10, 0.16), glow_brass)
	_add_visual_strip(holder, "BorderS", Vector3(0.0, 0.06, 2.1), Vector3(4.36, 0.10, 0.16), glow_brass)
	_add_visual_strip(holder, "BorderW", Vector3(-2.1, 0.06, 0.0), Vector3(0.16, 0.10, 4.2), glow_brass)
	_add_visual_strip(holder, "BorderE", Vector3(2.1, 0.06, 0.0), Vector3(0.16, 0.10, 4.2), glow_brass)

	# Cast-iron fireplace brazier at the edge of the hearth
	var brazier := Node3D.new()
	brazier.name = "Brazier"
	brazier.position = brazier_offset
	holder.add_child(brazier)

	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.42
	bm.bottom_radius = 0.28
	bm.height = 0.55
	bowl.mesh = bm
	bowl.position = Vector3(0.0, 0.32, 0.0)
	bowl.material_override = mat_iron
	brazier.add_child(bowl)

	var embers := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.30
	em.height = 0.22
	embers.mesh = em
	embers.position = Vector3(0.0, 0.60, 0.0)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color("ff6a1a")
	emat.emission_enabled = true
	emat.emission = Color("ff7822")
	emat.emission_energy_multiplier = 3.5
	embers.material_override = emat
	brazier.add_child(embers)

	var light := OmniLight3D.new()
	light.light_color = Color("ff8c3a")
	light.light_energy = 1.9
	light.omni_range = 7.5
	light.position = Vector3(0.0, 1.05, 0.0)
	brazier.add_child(light)
	_add_local_collider(brazier, Vector3(0.8, 0.85, 0.8))
	return light

static func _build_pendulum(parent: Node3D, pivot_pos: Vector3, mat_brass: Material) -> Dictionary:
	var pivot := Node3D.new()
	pivot.name = "FoucaultPendulumPivot"
	pivot.position = pivot_pos
	parent.add_child(pivot)

	var rod := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.03
	rm.bottom_radius = 0.03
	rm.height = 3.25
	rod.mesh = rm
	rod.position = Vector3(0.0, -1.625, 0.0)
	rod.material_override = mat_brass
	pivot.add_child(rod)

	var bob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.72
	bob.mesh = sm
	bob.position = Vector3(0.0, -3.25, 0.0)
	bob.material_override = mat_brass
	pivot.add_child(bob)

	var halo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.52
	halo.mesh = tm
	halo.position = Vector3(0.0, -3.25, 0.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("33ff88")
	hmat.emission_enabled = true
	hmat.emission = Color("33ff88")
	hmat.emission_energy_multiplier = 2.6
	halo.material_override = hmat
	pivot.add_child(halo)

	var light := OmniLight3D.new()
	light.light_color = Color("33ff88")
	light.light_energy = 2.0
	light.omni_range = 8.0
	light.position = Vector3(0.0, -3.25, 0.0)
	pivot.add_child(light)
	return {"pivot": pivot, "light": light, "halo_mat": hmat}

static func _build_fixed_point_s03(parent: Node3D, pos: Vector3, mat_marble: Material, mat_brass: Material, mat_cream: Material) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "FixedPointS03"
	holder.position = pos
	parent.add_child(holder)

	_add_visual_strip(holder, "BlueprintFrame", Vector3(0.0, 0.0, 0.0), Vector3(2.4, 0.04, 2.4), mat_brass)
	_add_visual_strip(holder, "BlueprintPaper", Vector3(0.0, 0.025, 0.0), Vector3(2.1, 0.02, 2.1), mat_cream)
	_add_visual_strip(holder, "CompassCrossA", Vector3(0.0, 0.04, 0.0), Vector3(1.8, 0.015, 0.08), mat_marble)
	_add_visual_strip(holder, "CompassCrossB", Vector3(0.0, 0.04, 0.0), Vector3(0.08, 0.015, 1.8), mat_marble)

	var pin := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.09
	cm.height = 0.95
	pin.mesh = cm
	pin.position = Vector3(0.0, 0.48, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("e8b948")
	pmat.metallic = 0.9
	pmat.roughness = 0.22
	pmat.emission_enabled = true
	pmat.emission = Color("ffc84a")
	pmat.emission_energy_multiplier = 0.6
	pin.material_override = pmat
	holder.add_child(pin)

	var light := OmniLight3D.new()
	light.light_color = Color("ffd26a")
	light.light_energy = 1.0
	light.omni_range = 4.5
	light.position = Vector3(0.0, 0.95, 0.0)
	holder.add_child(light)
	return {"pin_mat": pmat, "light": light}

static func _build_phase_gate(parent: Node3D, id: String, pos: Vector3, yaw: float, mat_iron: Material, mat_brass: Material) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "PhaseGate_" + id
	holder.position = Vector3(pos.x, 0.0, pos.z)
	holder.rotation.y = yaw
	parent.add_child(holder)

	# Wrought-iron archway frame around 3.6m doorway
	_add_visual_strip(holder, "PostL", Vector3(-1.85, 1.65, 0.0), Vector3(0.18, 3.3, 0.22), mat_iron)
	_add_visual_strip(holder, "PostR", Vector3(1.85, 1.65, 0.0), Vector3(0.18, 3.3, 0.22), mat_iron)
	_add_visual_strip(holder, "ArchBeam", Vector3(0.0, 3.28, 0.0), Vector3(3.9, 0.20, 0.26), mat_iron)
	_add_visual_strip(holder, "BrassCrest", Vector3(0.0, 3.42, 0.0), Vector3(1.4, 0.14, 0.28), mat_brass)

	# Overhead phase lantern
	var lantern := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.36
	lantern.mesh = sm
	lantern.position = Vector3(0.0, pos.y, 0.0)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color("33ff88")
	lmat.emission_enabled = true
	lmat.emission = Color("33ff88")
	lmat.emission_energy_multiplier = 3.0
	lantern.material_override = lmat
	holder.add_child(lantern)

	var light := OmniLight3D.new()
	light.light_color = Color("33ff88")
	light.light_energy = 2.2
	light.omni_range = 7.0
	light.position = Vector3(0.0, pos.y - 0.1, 0.0)
	holder.add_child(light)
	return {"light": light, "lantern_mat": lmat}

static func _build_notice_board(parent: Node3D, id: String, pos: Vector3, yaw: float, text: String, mat_walnut: Material, mat_brass: Material, mat_cream: Material) -> void:
	var holder := Node3D.new()
	holder.name = "Notice_" + id
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	_add_visual_strip(holder, "Frame", Vector3.ZERO, Vector3(1.1, 0.85, 0.06), mat_walnut)
	_add_visual_strip(holder, "Paper", Vector3(0.0, 0.0, 0.04), Vector3(0.92, 0.68, 0.02), mat_cream)
	_add_visual_strip(holder, "BrassPlate", Vector3(0.0, 0.44, 0.02), Vector3(0.5, 0.08, 0.06), mat_brass)
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 24
	lbl.pixel_size = 0.0045
	lbl.modulate = Color("221810")
	lbl.position = Vector3(0.0, 0.0, 0.06)
	holder.add_child(lbl)

static func _build_charred_page(parent: Node3D, pos: Vector3, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "CharredPage304"
	holder.position = pos
	parent.add_child(holder)
	var mat_char := _make_simple_mat(Color("3a3128"), 0.0, 0.95)
	_add_visual_strip(holder, "Page", Vector3(0.0, 0.01, 0.0), Vector3(0.42, 0.015, 0.54), mat_char)
	_add_visual_strip(holder, "BrassWeight", Vector3(0.14, 0.04, -0.14), Vector3(0.12, 0.05, 0.12), mat_brass)

static func _build_anchor_plate(parent: Node3D, id: String, pos: Vector3, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "AnchorPlate_" + id
	holder.position = pos
	parent.add_child(holder)
	var dish := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = 0.15
	cm.height = 0.04
	dish.mesh = cm
	dish.material_override = mat_brass
	holder.add_child(dish)

static func _build_displaced_boot(parent: Node3D, n: String, pos: Vector3, sickly_glow: bool) -> Node3D:
	var boot := Node3D.new()
	boot.name = n
	boot.position = pos
	parent.add_child(boot)
	var mat_boot := StandardMaterial3D.new()
	mat_boot.albedo_color = Color("2b4228") if sickly_glow else Color("3a261c")
	mat_boot.roughness = 0.55
	if sickly_glow:
		mat_boot.emission_enabled = true
		mat_boot.emission = Color("44aa38")
		mat_boot.emission_energy_multiplier = 0.55
	_add_visual_strip(boot, "Sole", Vector3(0.0, 0.05, 0.04), Vector3(0.16, 0.10, 0.34), mat_boot)
	_add_visual_strip(boot, "Shaft", Vector3(0.0, 0.22, -0.05), Vector3(0.15, 0.30, 0.16), mat_boot)
	if sickly_glow:
		var l := OmniLight3D.new()
		l.light_color = Color("55cc44")
		l.light_energy = 0.9
		l.omni_range = 3.2
		l.position = Vector3(0.0, 0.35, 0.0)
		boot.add_child(l)
	return boot

static func _build_shoe_rack(parent: Node3D, pos: Vector3, mat_walnut: Material, mat_brass: Material) -> Node3D:
	var rack := Node3D.new()
	rack.name = "ShoeRackU02"
	rack.position = pos
	parent.add_child(rack)
	_add_visual_strip(rack, "ShelfBot", Vector3(0.0, 0.16, 0.0), Vector3(1.3, 0.06, 0.5), mat_walnut)
	_add_visual_strip(rack, "ShelfTop", Vector3(0.0, 0.40, 0.0), Vector3(1.3, 0.06, 0.5), mat_walnut)
	_add_visual_strip(rack, "SideL", Vector3(-0.62, 0.28, 0.0), Vector3(0.07, 0.56, 0.52), mat_walnut)
	_add_visual_strip(rack, "SideR", Vector3(0.62, 0.28, 0.0), Vector3(0.07, 0.56, 0.52), mat_walnut)
	_add_visual_strip(rack, "BrassRail", Vector3(0.0, 0.56, -0.22), Vector3(1.3, 0.05, 0.05), mat_brass)
	_add_local_collider(rack, Vector3(1.35, 0.65, 0.55))
	return rack

static func _build_hanging_marble_sign(parent: Node3D, pos: Vector3, text: String, mat_marble: Material, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "LiteralSignC03"
	holder.position = pos
	holder.rotation.y = PI * 0.5
	parent.add_child(holder)
	_add_visual_strip(holder, "Slab", Vector3.ZERO, Vector3(2.4, 0.68, 0.10), mat_marble)
	_add_visual_strip(holder, "BorderT", Vector3(0.0, 0.36, 0.0), Vector3(2.48, 0.07, 0.14), mat_brass)
	_add_visual_strip(holder, "BorderB", Vector3(0.0, -0.36, 0.0), Vector3(2.48, 0.07, 0.14), mat_brass)
	for sx in [-1.0, 1.0]:
		_add_visual_strip(holder, "Chain" + str(sx), Vector3(sx, 0.85, 0.0), Vector3(0.04, 1.1, 0.04), mat_brass)
	for side in [1.0, -1.0]:
		var lbl := Label3D.new()
		lbl.text = text
		lbl.font_size = 28
		lbl.pixel_size = 0.006
		lbl.modulate = Color("2b1b12")
		lbl.position = Vector3(0.0, 0.0, 0.07 * side)
		if side < 0.0:
			lbl.rotation.y = PI
		holder.add_child(lbl)

static func _build_luggage_cart(parent: Node3D, pos: Vector3, mat_brass: Material, mat_iron: Material, mat_walnut: Material, mat_oxblood: Material) -> void:
	var cart := Node3D.new()
	cart.name = "LuggageCartC03"
	cart.position = pos
	parent.add_child(cart)
	_add_visual_strip(cart, "Deck", Vector3(0.0, 0.24, 0.0), Vector3(1.35, 0.10, 0.82), mat_oxblood)
	_add_visual_strip(cart, "DeckTrim", Vector3(0.0, 0.22, 0.0), Vector3(1.42, 0.08, 0.88), mat_brass)
	for wx in [-0.52, 0.52]:
		for wz in [-0.34, 0.34]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.12
			cm.bottom_radius = 0.12
			cm.height = 0.06
			w.mesh = cm
			w.position = Vector3(wx, 0.12, wz)
			w.rotation.x = PI * 0.5
			w.material_override = mat_iron
			cart.add_child(w)
	# Curved brass frame posts + top luggage bar
	for px in [-0.62, 0.62]:
		_add_visual_strip(cart, "PostA" + str(px), Vector3(px, 0.95, -0.34), Vector3(0.05, 1.4, 0.05), mat_brass)
		_add_visual_strip(cart, "PostB" + str(px), Vector3(px, 0.95, 0.34), Vector3(0.05, 1.4, 0.05), mat_brass)
	_add_visual_strip(cart, "TopBar", Vector3(0.0, 1.65, 0.0), Vector3(1.28, 0.06, 0.06), mat_brass)
	_add_visual_strip(cart, "Suitcase", Vector3(-0.18, 0.48, 0.0), Vector3(0.55, 0.38, 0.42), mat_walnut)
	_add_local_collider(cart, Vector3(1.45, 1.1, 0.9))

static func _build_seal_pedestal(parent: Node3D, n: String, pos: Vector3, mat_walnut: Material, mat_brass: Material, seal_col: Color) -> Node3D:
	var holder := Node3D.new()
	holder.name = n
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "Pedestal", Vector3(0.0, 0.52, 0.0), Vector3(0.75, 1.04, 0.75), mat_walnut)
	_add_visual_strip(holder, "PlinthTop", Vector3(0.0, 1.06, 0.0), Vector3(0.84, 0.06, 0.84), mat_brass)
	var seal_group := Node3D.new()
	seal_group.name = "SealOrb"
	seal_group.position = Vector3(0.0, 1.22, 0.0)
	holder.add_child(seal_group)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.24
	cm.height = 0.10
	disc.mesh = cm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = seal_col
	smat.emission_enabled = true
	smat.emission = seal_col
	smat.emission_energy_multiplier = 2.0
	disc.material_override = smat
	seal_group.add_child(disc)
	var l := OmniLight3D.new()
	l.light_color = seal_col
	l.light_energy = 1.4
	l.omni_range = 4.5
	l.position = Vector3(0.0, 0.25, 0.0)
	seal_group.add_child(l)
	_add_local_collider(holder, Vector3(0.85, 1.1, 0.85))
	return seal_group

static func _build_antimeme_chalkboard(parent: Node3D, pos: Vector3, mat_walnut: Material, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "AntimemeCodeBoard"
	holder.position = pos
	parent.add_child(holder)
	var mat_slate := FurnitureCatalog.material("slate_honed")
	_add_visual_strip(holder, "Frame", Vector3.ZERO, Vector3(2.2, 1.3, 0.08), mat_walnut)
	_add_visual_strip(holder, "Slate", Vector3(0.0, 0.0, 0.05), Vector3(2.0, 1.1, 0.02), mat_slate)
	_add_visual_strip(holder, "ChalkTray", Vector3(0.0, -0.62, 0.12), Vector3(2.1, 0.06, 0.16), mat_brass)
	var lbl := Label3D.new()
	lbl.text = "I-05 锚定编号\nARCHIVE VAULT #44-B\n[抄录后方可推门]"
	lbl.font_size = 28
	lbl.pixel_size = 0.0055
	lbl.modulate = Color("eef4f8")
	lbl.position = Vector3(0.0, 0.0, 0.08)
	holder.add_child(lbl)

static func _build_antimeme_wall(parent: Node3D, pos: Vector3, mat_walnut: Material, mat_brass: Material) -> Dictionary:
	var panel := Node3D.new()
	panel.name = "AntimemeWallPanel"
	panel.position = pos
	parent.add_child(panel)
	_add_visual_strip(panel, "OakDoorLeaf", Vector3.ZERO, Vector3(0.24, 3.2, 3.5), mat_walnut)
	_add_visual_strip(panel, "BrassBar", Vector3(-0.14, 0.0, 0.0), Vector3(0.05, 0.14, 2.8), mat_brass)
	var col_body := StaticBody3D.new()
	col_body.name = "DoorBlocker"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.28, 3.2, 3.5)
	cs.shape = sh
	col_body.add_child(cs)
	panel.add_child(col_body)
	return {"panel": panel, "closed_pos": pos, "open_pos": pos + Vector3(0.0, 0.0, 3.4), "blocker": col_body}

static func _build_telegraph_station(parent: Node3D, pos: Vector3, mat_brass: Material, mat_iron: Material, mat_walnut: Material) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "TelegraphI02"
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "Base", Vector3(0.0, 0.04, 0.0), Vector3(0.55, 0.08, 0.35), mat_walnut)
	_add_visual_strip(holder, "KeyLever", Vector3(0.0, 0.12, 0.0), Vector3(0.32, 0.04, 0.06), mat_brass)
	_add_visual_strip(holder, "CoilBox", Vector3(-0.16, 0.15, -0.06), Vector3(0.16, 0.18, 0.16), mat_iron)
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	bulb.mesh = sm
	bulb.position = Vector3(0.18, 0.18, -0.06)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("44ddff")
	bmat.emission_enabled = true
	bmat.emission = Color("44ddff")
	bmat.emission_energy_multiplier = 2.5
	bulb.material_override = bmat
	holder.add_child(bulb)
	var l := OmniLight3D.new()
	l.light_color = Color("44ddff")
	l.light_energy = 1.2
	l.omni_range = 4.0
	l.position = Vector3(0.18, 0.25, -0.06)
	holder.add_child(l)
	return {"light": l, "bulb_mat": bmat}

static func _build_stranger_figure(parent: Node3D, id: String, pos: Vector3) -> Dictionary:
	var node := Node3D.new()
	node.name = "Stranger_" + id
	node.position = pos
	parent.add_child(node)
	_build_stylized_figure(node, Color("191622"), Color("221c2c"), Color("100d18"))
	var light := OmniLight3D.new()
	light.light_color = Color("8844dd")
	light.light_energy = 1.6
	light.omni_range = 5.5
	light.position = Vector3(0.0, 1.55, 0.0)
	node.add_child(light)
	_add_local_collider(node, Vector3(0.75, 1.9, 0.75))
	return {"root": node, "light": light}

static func _build_stylized_figure(parent: Node3D, coat_col: Color, head_col: Color, hat_col: Color) -> void:
	var m_coat := _make_simple_mat(coat_col, 0.02, 0.85)
	var m_head := _make_simple_mat(head_col, 0.0, 0.75)
	var m_hat := _make_simple_mat(hat_col, 0.04, 0.7)
	var coat := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.34
	cm.height = 1.38
	coat.mesh = cm
	coat.position = Vector3(0.0, 0.69, 0.0)
	coat.material_override = m_coat
	parent.add_child(coat)

	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.34
	head.mesh = sm
	head.position = Vector3(0.0, 1.56, 0.0)
	head.material_override = m_head
	parent.add_child(head)

	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.26
	bm.bottom_radius = 0.26
	bm.height = 0.04
	brim.mesh = bm
	brim.position = Vector3(0.0, 1.70, 0.0)
	brim.material_override = m_hat
	parent.add_child(brim)

	var crown := MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 0.15
	crm.bottom_radius = 0.17
	crm.height = 0.18
	crown.mesh = crm
	crown.position = Vector3(0.0, 1.80, 0.0)
	crown.material_override = m_hat
	parent.add_child(crown)

static func _build_tally_station(parent: Node3D, pos: Vector3, mat_walnut: Material, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "TallyStation"
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "Counter", Vector3(0.0, 0.55, 0.0), Vector3(1.5, 1.1, 0.75), mat_walnut)
	_add_visual_strip(holder, "BrassGrill", Vector3(0.0, 1.35, -0.32), Vector3(1.4, 0.55, 0.06), mat_brass)
	_add_visual_strip(holder, "Stamper", Vector3(0.2, 1.16, 0.05), Vector3(0.18, 0.16, 0.18), mat_brass)
	_add_local_collider(holder, Vector3(1.55, 1.2, 0.8))

static func _build_lift_gate(parent: Node3D, n: String, pos: Vector3, mat_iron: Material, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = n
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "ArchL", Vector3(-1.95, 1.7, 0.0), Vector3(0.22, 3.4, 0.22), mat_iron)
	_add_visual_strip(holder, "ArchR", Vector3(1.95, 1.7, 0.0), Vector3(0.22, 3.4, 0.22), mat_iron)
	_add_visual_strip(holder, "ArchTop", Vector3(0.0, 3.35, 0.0), Vector3(4.1, 0.24, 0.26), mat_brass)

static func _build_candlestick_stand(parent: Node3D, n: String, pos: Vector3, mat_walnut: Material, mat_brass: Material) -> Node3D:
	var holder := Node3D.new()
	holder.name = n
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "Stand", Vector3(0.0, 0.45, 0.0), Vector3(0.65, 0.90, 0.65), mat_walnut)
	var pivot := Node3D.new()
	pivot.name = "CandlestickPivot"
	pivot.position = Vector3(0.0, 0.92, 0.0)
	holder.add_child(pivot)
	var stem := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.12
	cm.height = 0.52
	stem.mesh = cm
	stem.position = Vector3(0.0, 0.26, 0.0)
	stem.material_override = mat_brass
	pivot.add_child(stem)
	var wax := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.035
	wm.bottom_radius = 0.035
	wm.height = 0.24
	wax.mesh = wm
	wax.position = Vector3(0.0, 0.62, 0.0)
	wax.material_override = FurnitureCatalog.material("beeswax_candle")
	pivot.add_child(wax)
	var l := OmniLight3D.new()
	l.light_color = Color("ffbb66")
	l.light_energy = 1.1
	l.omni_range = 4.2
	l.position = Vector3(0.0, 0.80, 0.0)
	pivot.add_child(l)
	_add_local_collider(holder, Vector3(0.7, 1.0, 0.7))
	return pivot

static func _build_causal_scale(parent: Node3D, pos: Vector3, mat_walnut: Material, mat_brass: Material) -> Node3D:
	var holder := Node3D.new()
	holder.name = "CausalScaleB01"
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "Pedestal", Vector3(0.0, 0.45, 0.0), Vector3(0.8, 0.9, 0.7), mat_walnut)
	var pillar := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.04
	pm.bottom_radius = 0.10
	pm.height = 0.55
	pillar.mesh = pm
	pillar.position = Vector3(0.0, 1.18, 0.0)
	pillar.material_override = mat_brass
	holder.add_child(pillar)
	var beam := Node3D.new()
	beam.name = "ScaleBeam"
	beam.position = Vector3(0.0, 1.44, 0.0)
	holder.add_child(beam)
	_add_visual_strip(beam, "Crossbar", Vector3.ZERO, Vector3(0.86, 0.05, 0.05), mat_brass)
	for sx in [-0.38, 0.38]:
		var pan := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.14
		cm.bottom_radius = 0.10
		cm.height = 0.05
		pan.mesh = cm
		pan.position = Vector3(sx, -0.22, 0.0)
		pan.material_override = mat_brass
		beam.add_child(pan)
	_add_local_collider(holder, Vector3(0.85, 1.0, 0.75))
	return beam

static func _build_checkout_bell(parent: Node3D, pos: Vector3, mat_brass: Material) -> void:
	var holder := Node3D.new()
	holder.name = "CheckoutBellC01"
	holder.position = pos
	parent.add_child(holder)
	# Key tray
	_add_visual_strip(holder, "KeyTray", Vector3(-0.32, 0.02, 0.0), Vector3(0.42, 0.04, 0.28), mat_brass)
	# Service bell dome
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.16
	dome.mesh = sm
	dome.position = Vector3(0.18, 0.06, 0.0)
	dome.material_override = mat_brass
	holder.add_child(dome)

static func _build_passenger_ledger(parent: Node3D, pos: Vector3, mat_walnut: Material, mat_brass: Material, mat_cream: Material) -> void:
	var holder := Node3D.new()
	holder.name = "PassengerLedgerI01"
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "Lectern", Vector3(0.0, 0.52, 0.0), Vector3(0.78, 1.04, 0.62), mat_walnut)
	_add_visual_strip(holder, "LedgerOpen", Vector3(0.0, 1.08, 0.0), Vector3(0.62, 0.06, 0.42), mat_cream)
	_add_visual_strip(holder, "BrassTrim", Vector3(0.0, 1.04, 0.0), Vector3(0.82, 0.04, 0.66), mat_brass)
	_add_local_collider(holder, Vector3(0.85, 1.1, 0.7))

static func _build_exit_arch(parent: Node3D, pos: Vector3, mat_brass: Material, mat_iron: Material) -> void:
	var holder := Node3D.new()
	holder.name = "GoldenExitArch"
	holder.position = pos
	parent.add_child(holder)
	_add_visual_strip(holder, "PillarL", Vector3(-3.2, 1.85, 0.0), Vector3(0.36, 3.7, 0.42), mat_iron)
	_add_visual_strip(holder, "PillarR", Vector3(3.2, 1.85, 0.0), Vector3(0.36, 3.7, 0.42), mat_iron)
	_add_visual_strip(holder, "BeamTop", Vector3(0.0, 3.65, 0.0), Vector3(6.8, 0.36, 0.46), mat_brass)
	_add_visual_strip(holder, "FloorThreshold", Vector3(0.0, 0.025, 0.0), Vector3(6.4, 0.05, 1.2), mat_brass)
	var lbl := Label3D.new()
	lbl.text = "METROPOLITAN PLATFORM · 大都会站台出口"
	lbl.font_size = 34
	lbl.pixel_size = 0.008
	lbl.modulate = Color("ffe6a8")
	lbl.outline_modulate = Color("241608")
	lbl.outline_size = 6
	lbl.position = Vector3(0.0, 3.25, -0.3)
	lbl.rotation.y = PI
	holder.add_child(lbl)
	var l := OmniLight3D.new()
	l.light_color = Color("ffd980")
	l.light_energy = 3.2
	l.omni_range = 12.0
	l.position = Vector3(0.0, 2.9, -0.5)
	holder.add_child(l)

# ==============================================================================
# LOW-LEVEL GEOMETRY, WALLS, DOORFRAMES & MATERIALS
# ==============================================================================

static func _make_simple_mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m

static func _make_tinted_metal(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	m.metallic_specular = 0.78
	return m

static func _add_local_collider(parent: Node3D, sz: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Collider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(0.0, sz.y * 0.5, 0.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)

static func _add_solid_box(parent: Node3D, n: String, center: Vector3, sz: Vector3, mat: Material, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = n
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	parent.add_child(body)
	return body

static func _add_visual_strip(parent: Node3D, n: String, center: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.position = center
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)

static func _add_vision_marker(parent: Node3D, id: String, pos: Vector3, sz: Vector3, tag: String, room: String, state: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "VM_" + id
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	body.set_meta("vision_id", id)
	body.set_meta("vision_tag", tag)
	body.set_meta("vision_room", room)
	body.set_meta("vision_state", state)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body

static func _add_wall_seg(parent: Node3D, n: String, a: Vector3, b: Vector3, mat: Material, mat_trim: Material = null) -> void:
	var diff := b - a
	var length := diff.length()
	if length < 0.05:
		return
	var horiz_x := absf(diff.x) >= absf(diff.z)
	var mid := (a + b) * 0.5 + Vector3(0.0, WALL_HEIGHT * 0.5, 0.0)
	var sz := Vector3(length, WALL_HEIGHT, WALL_THICK) if horiz_x else Vector3(WALL_THICK, WALL_HEIGHT, length)
	_add_solid_box(parent, n, mid, sz, mat, 1)

	if mat_trim != null:
		var base_mid := (a + b) * 0.5 + Vector3(0.0, 0.11, 0.0)
		var base_sz := Vector3(length, 0.22, WALL_THICK + 0.08) if horiz_x else Vector3(WALL_THICK + 0.08, 0.22, length)
		_add_visual_strip(parent, n + "_base", base_mid, base_sz, mat_trim)
		var rail_mid := (a + b) * 0.5 + Vector3(0.0, 1.15, 0.0)
		var rail_sz := Vector3(length, 0.09, WALL_THICK + 0.06) if horiz_x else Vector3(WALL_THICK + 0.06, 0.09, length)
		_add_visual_strip(parent, n + "_rail", rail_mid, rail_sz, mat_trim)

static func _add_doorframe(parent: Node3D, n: String, center: Vector3, horiz_x: bool, mat_wall: Material, mat_trim: Material, mat_brass: Material) -> void:
	var transom_h := WALL_HEIGHT - DOOR_HEIGHT
	var transom_y := DOOR_HEIGHT + transom_h * 0.5
	var t_sz := Vector3(DOOR_WIDTH, transom_h, WALL_THICK) if horiz_x else Vector3(WALL_THICK, transom_h, DOOR_WIDTH)
	_add_solid_box(parent, n + "_transom", Vector3(center.x, transom_y, center.z), t_sz, mat_wall, 1)

	var half := DOOR_WIDTH * 0.5
	if horiz_x:
		_add_visual_strip(parent, n + "_jambL", Vector3(center.x - half, DOOR_HEIGHT * 0.5, center.z), Vector3(0.18, DOOR_HEIGHT, WALL_THICK + 0.12), mat_trim)
		_add_visual_strip(parent, n + "_jambR", Vector3(center.x + half, DOOR_HEIGHT * 0.5, center.z), Vector3(0.18, DOOR_HEIGHT, WALL_THICK + 0.12), mat_trim)
		_add_visual_strip(parent, n + "_lintel", Vector3(center.x, DOOR_HEIGHT + 0.11, center.z), Vector3(DOOR_WIDTH + 0.42, 0.22, WALL_THICK + 0.16), mat_trim)
		_add_visual_strip(parent, n + "_thresh", Vector3(center.x, 0.015, center.z), Vector3(DOOR_WIDTH, 0.03, 0.28), mat_brass)
	else:
		_add_visual_strip(parent, n + "_jambL", Vector3(center.x, DOOR_HEIGHT * 0.5, center.z - half), Vector3(WALL_THICK + 0.12, DOOR_HEIGHT, 0.18), mat_trim)
		_add_visual_strip(parent, n + "_jambR", Vector3(center.x, DOOR_HEIGHT * 0.5, center.z + half), Vector3(WALL_THICK + 0.12, DOOR_HEIGHT, 0.18), mat_trim)
		_add_visual_strip(parent, n + "_lintel", Vector3(center.x, DOOR_HEIGHT + 0.11, center.z), Vector3(WALL_THICK + 0.16, 0.22, DOOR_WIDTH + 0.42), mat_trim)
		_add_visual_strip(parent, n + "_thresh", Vector3(center.x, 0.015, center.z), Vector3(0.28, 0.03, DOOR_WIDTH), mat_brass)

static func _add_wall_with_door(parent: Node3D, n: String, a: Vector3, b: Vector3, door_coord: float, mat: Material, mat_trim: Material, mat_brass: Material) -> void:
	var half := DOOR_WIDTH * 0.5
	if absf(b.x - a.x) >= absf(b.z - a.z):
		var z := a.z
		_add_wall_seg(parent, n + "_a", Vector3(a.x, 0, z), Vector3(door_coord - half, 0, z), mat, mat_trim)
		_add_wall_seg(parent, n + "_b", Vector3(door_coord + half, 0, z), Vector3(b.x, 0, z), mat, mat_trim)
		_add_doorframe(parent, n + "_df", Vector3(door_coord, 0, z), true, mat, mat_trim, mat_brass)
	else:
		var x := a.x
		_add_wall_seg(parent, n + "_a", Vector3(x, 0, a.z), Vector3(x, 0, door_coord - half), mat, mat_trim)
		_add_wall_seg(parent, n + "_b", Vector3(x, 0, door_coord + half), Vector3(x, 0, b.z), mat, mat_trim)
		_add_doorframe(parent, n + "_df", Vector3(x, 0, door_coord), false, mat, mat_trim, mat_brass)

static func _add_wall_with_doors_x(parent: Node3D, n: String, x0: float, x1: float, z: float, doors: Array, mat: Material, mat_trim: Material, mat_brass: Material) -> void:
	var sorted := doors.duplicate()
	sorted.sort()
	var cur := x0
	var idx := 0
	for d in sorted:
		var dc := float(d)
		var d0 := dc - DOOR_WIDTH * 0.5
		if d0 > cur + 0.05:
			_add_wall_seg(parent, "%s_%d" % [n, idx], Vector3(cur, 0, z), Vector3(d0, 0, z), mat, mat_trim)
			idx += 1
		_add_doorframe(parent, "%s_df_%d" % [n, idx], Vector3(dc, 0, z), true, mat, mat_trim, mat_brass)
		cur = dc + DOOR_WIDTH * 0.5
	if x1 > cur + 0.05:
		_add_wall_seg(parent, "%s_%d" % [n, idx], Vector3(cur, 0, z), Vector3(x1, 0, z), mat, mat_trim)
