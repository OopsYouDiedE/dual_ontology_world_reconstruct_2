extends RefCounted
class_name Opening15mRooms
## Modular 3D architectural builder & vision-marker registry for the 15-minute 1900 opening level.
##
## Collision layers:
##   Layer 1 (bit 1): Solid floors, walls (blocks RoguePlayer & rays).
##   Layer 2 (bit 2): Raycast-detectable visual markers (lamps, signs, floor borders, props, anomalies).
##                    These have NO collision with RoguePlayer; only the 3-ray AI vision casts against Layer 1|2.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const WALL_HEIGHT := 4.2
const WALL_THICK := 0.35
const DOOR_WIDTH := 4.2

## Modular rooms forming a 1900 Grand Hotel + Metropolitan Transit Concourse (strictly <= 3 rules/room).
const ROOM_SPECS := {
	"room_302": {
		"title": "302 号壁炉客房", "rect": Rect2(-10.0, -174.0, 20.0, 18.0),
		"rules": ["P-02", "S-02"],
	},
	"room_304": {
		"title": "304 室焦黑废墟", "rect": Rect2(-10.0, -192.0, 20.0, 18.0),
		"rules": ["P-04", "S-02"],
	},
	"north_corridor": {
		"title": "北翼三百步无窗长廊", "rect": Rect2(-4.5, -156.0, 9.0, 156.0),
		"rules": ["S-01", "P-02", "P-04"],
	},
	"alcove_a": {
		"title": "北廊西铜门槛侧室 A", "rect": Rect2(-15.0, -124.0, 10.5, 10.0),
		"rules": ["S-01", "P-02"],
	},
	"alcove_b": {
		"title": "北廊东铜门槛侧室 B", "rect": Rect2(4.5, -80.0, 10.5, 10.0),
		"rules": ["S-01", "P-02"],
	},
	"alcove_c": {
		"title": "北廊西铜门槛侧室 C", "rect": Rect2(-15.0, -36.0, 10.5, 10.0),
		"rules": ["S-01", "P-02"],
	},
	"pendulum_atrium": {
		"title": "傅科摆中转中庭", "rect": Rect2(-22.0, 0.0, 44.0, 32.0),
		"rules": ["T-01", "T-02", "S-03"],
	},
	"dining_salon": {
		"title": "百年餐厅与后厨廊", "rect": Rect2(-130.0, 4.0, 108.0, 24.0),
		"rules": ["U-02", "C-03", "P-02"],
	},
	"archive_vault": {
		"title": "行李寄存与旧档案库", "rect": Rect2(22.0, 4.0, 108.0, 24.0),
		"rules": ["S-02", "I-05", "I-02"],
	},
	"waiting_concourse": {
		"title": "夜间候车大堂", "rect": Rect2(-72.0, 32.0, 144.0, 56.0),
		"rules": ["I-04", "D-03", "P-04"],
	},
	"revolving_lift": {
		"title": "旋转门货运捷径井", "rect": Rect2(-6.0, 32.0, 12.0, 56.0),
		"rules": ["S-05", "B-01"],
	},
	"clocktower_desk": {
		"title": "钟楼前台与账房", "rect": Rect2(-22.0, 88.0, 44.0, 30.0),
		"rules": ["C-01", "T-02", "B-01"],
	},
	"platform_exit": {
		"title": "大都会站台铁闸", "rect": Rect2(-16.0, 118.0, 32.0, 36.0),
		"rules": ["T-01", "C-01"],
	},
}

static func build_world(parent: Node3D) -> Dictionary:
	var arch_root := Node3D.new()
	arch_root.name = "Opening15mArchitecture"
	parent.add_child(arch_root)

	var mat_floor := FurnitureCatalog.material("slate_honed")
	var mat_wall := FurnitureCatalog.material("oak_aged")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")

	# 1. Unified ground floor collider spanning the full building footprint (-116..116, -200..162)
	_add_solid_box(arch_root, "MainFloor", Vector3(0.0, -0.25, -19.0), Vector3(284.0, 0.5, 366.0), mat_floor, 1)

	# 2. Room perimeter walls with clean 3.6m doorways
	# Room 304 (x:-10..10, z:-192..-174) -> door south at x=0, z=-174
	_add_wall_seg(arch_root, "r304_n", Vector3(-10, 0, -192), Vector3(10, 0, -192), mat_wall)
	_add_wall_seg(arch_root, "r304_w", Vector3(-10, 0, -192), Vector3(-10, 0, -174), mat_wall)
	_add_wall_seg(arch_root, "r304_e", Vector3(10, 0, -192), Vector3(10, 0, -174), mat_wall)
	_add_wall_with_door(arch_root, "r304_s", Vector3(-10, 0, -174), Vector3(10, 0, -174), 0.0, mat_wall)

	# Room 302 (x:-10..10, z:-174..-156) -> door south at x=0, z=-156
	_add_wall_seg(arch_root, "r302_w", Vector3(-10, 0, -174), Vector3(-10, 0, -156), mat_wall)
	_add_wall_seg(arch_root, "r302_e", Vector3(10, 0, -174), Vector3(10, 0, -156), mat_wall)
	_add_wall_with_door(arch_root, "r302_s", Vector3(-10, 0, -156), Vector3(10, 0, -156), 0.0, mat_wall)

	# North Corridor (x:-4.5..4.5, z:-156..0) with doors to Alcove A (w, z=-119), Alcove B (e, z=-75), Alcove C (w, z=-31)
	_add_wall_with_doors_z(arch_root, "nc_w", -4.5, -156.0, 0.0, [-119.0, -31.0], mat_wall)
	_add_wall_with_door(arch_root, "nc_e", Vector3(4.5, 0, -156), Vector3(4.5, 0, 0), -75.0, mat_wall)

	# Alcove A (x:-15..-4.5, z:-124..-114)
	_add_wall_seg(arch_root, "alca_n", Vector3(-15, 0, -124), Vector3(-4.5, 0, -124), mat_wall)
	_add_wall_seg(arch_root, "alca_s", Vector3(-15, 0, -114), Vector3(-4.5, 0, -114), mat_wall)
	_add_wall_seg(arch_root, "alca_w", Vector3(-15, 0, -124), Vector3(-15, 0, -114), mat_wall)

	# Alcove B (x:4.5..15, z:-80..-70)
	_add_wall_seg(arch_root, "alcb_n", Vector3(4.5, 0, -80), Vector3(15, 0, -80), mat_wall)
	_add_wall_seg(arch_root, "alcb_s", Vector3(4.5, 0, -70), Vector3(15, 0, -70), mat_wall)
	_add_wall_seg(arch_root, "alcb_e", Vector3(15, 0, -80), Vector3(15, 0, -70), mat_wall)

	# Alcove C (x:-15..-4.5, z:-36..-26)
	_add_wall_seg(arch_root, "alcc_n", Vector3(-15, 0, -36), Vector3(-4.5, 0, -36), mat_wall)
	_add_wall_seg(arch_root, "alcc_s", Vector3(-15, 0, -26), Vector3(-4.5, 0, -26), mat_wall)
	_add_wall_seg(arch_root, "alcc_w", Vector3(-15, 0, -36), Vector3(-15, 0, -26), mat_wall)

	# Pendulum Atrium (x:-22..22, z:0..32)
	_add_wall_with_door(arch_root, "atr_n", Vector3(-22, 0, 0), Vector3(22, 0, 0), 0.0, mat_wall)
	_add_wall_with_door(arch_root, "atr_w", Vector3(-22, 0, 0), Vector3(-22, 0, 32), 16.0, mat_wall)
	_add_wall_with_door(arch_root, "atr_e", Vector3(22, 0, 0), Vector3(22, 0, 32), 16.0, mat_wall)
	_add_wall_with_doors_x(arch_root, "atr_s", -22.0, 22.0, 32.0, [-14.0, 0.0, 14.0], mat_wall)

	# Dining Salon (x:-106..-22, z:4..28)
	_add_wall_seg(arch_root, "din_n", Vector3(-130, 0, 4), Vector3(-22, 0, 4), mat_wall)
	_add_wall_seg(arch_root, "din_s", Vector3(-130, 0, 28), Vector3(-22, 0, 28), mat_wall)
	_add_wall_seg(arch_root, "din_w", Vector3(-130, 0, 4), Vector3(-130, 0, 28), mat_wall)

	# Archive Vault (x:22..106, z:4..28)
	_add_wall_seg(arch_root, "arc_n", Vector3(22, 0, 4), Vector3(130, 0, 4), mat_wall)
	_add_wall_seg(arch_root, "arc_s", Vector3(22, 0, 28), Vector3(130, 0, 28), mat_wall)
	_add_wall_seg(arch_root, "arc_e", Vector3(130, 0, 4), Vector3(130, 0, 28), mat_wall)

	# Waiting Concourse (x:-72..72, z:32..88) with central Revolving Lift shaft (x:-6..6, z:32..88)
	_add_wall_seg(arch_root, "wait_n_w", Vector3(-72, 0, 32), Vector3(-22, 0, 32), mat_wall)
	_add_wall_seg(arch_root, "wait_n_e", Vector3(22, 0, 32), Vector3(72, 0, 32), mat_wall)
	_add_wall_seg(arch_root, "wait_w", Vector3(-72, 0, 32), Vector3(-72, 0, 88), mat_wall)
	_add_wall_seg(arch_root, "wait_e", Vector3(72, 0, 32), Vector3(72, 0, 88), mat_wall)
	_add_wall_seg(arch_root, "lift_w", Vector3(-6, 0, 32), Vector3(-6, 0, 88), mat_iron)
	_add_wall_seg(arch_root, "lift_e", Vector3(6, 0, 32), Vector3(6, 0, 88), mat_iron)
	_add_wall_seg(arch_root, "wait_s_w", Vector3(-72, 0, 88), Vector3(-22, 0, 88), mat_wall)
	_add_wall_seg(arch_root, "wait_s_e", Vector3(22, 0, 88), Vector3(72, 0, 88), mat_wall)
	_add_wall_with_doors_x(arch_root, "wait_s_c", -22.0, 22.0, 88.0, [-14.0, 0.0, 14.0], mat_wall)

	# Clocktower Front Desk (x:-22..22, z:88..118) -> door south at x=0, z=118
	_add_wall_seg(arch_root, "clk_w", Vector3(-22, 0, 88), Vector3(-22, 0, 118), mat_wall)
	_add_wall_seg(arch_root, "clk_e", Vector3(22, 0, 88), Vector3(22, 0, 118), mat_wall)
	_add_wall_with_door(arch_root, "clk_s", Vector3(-22, 0, 118), Vector3(22, 0, 118), 0.0, mat_wall)

	# Platform Exit (x:-16..16, z:118..154)
	_add_wall_seg(arch_root, "plt_w", Vector3(-16, 0, 118), Vector3(-16, 0, 154), mat_wall)
	_add_wall_seg(arch_root, "plt_e", Vector3(16, 0, 118), Vector3(16, 0, 154), mat_wall)
	_add_wall_seg(arch_root, "plt_s", Vector3(-16, 0, 154), Vector3(16, 0, 154), mat_wall)

	# 3. Vision markers on Layer 2
	var vision_nodes := {}
	var _vm := func(id: String, pos: Vector3, sz: Vector3, tag: String, room: String, state: String = "normal") -> void:
		vision_nodes[id] = _add_vision_marker(arch_root, id, pos, sz, tag, room, state)

	# --- Room 302 ---
	_vm.call("hearth_302", Vector3(0.0, 0.12, -166.0), Vector3(6.4, 0.24, 6.4), "warm_tile", "room_302", "warm")
	_vm.call("notice_302", Vector3(2.2, 1.55, -173.2), Vector3(1.4, 1.0, 0.4), "official_notice", "room_302", "unread")
	_vm.call("anchor_desk_302", Vector3(-6.0, 1.35, -164.0), Vector3(2.4, 1.2, 1.8), "s02_anchor_desk", "room_302", "unanchored")

	# --- Room 304 ---
	_vm.call("page_304", Vector3(-3.0, 0.35, -184.0), Vector3(1.8, 0.5, 1.8), "charred_page_304", "room_304", "unread")
	_vm.call("lamp_304", Vector3(0.0, 2.8, -183.0), Vector3(2.6, 0.8, 2.6), "gas_lamp", "room_304", "cyan")
	_vm.call("pipe_304", Vector3(6.2, 1.4, -183.0), Vector3(1.4, 2.0, 1.4), "copper_pipe", "room_304", "ready")
	_vm.call("hale_actor", Vector3(3.0, 1.4, -182.0), Vector3(1.2, 2.0, 1.2), "companion_hale", "room_304", "telegraph_valve")

	# --- North Corridor (S-01 + P-04 + P-02) ---
	_vm.call("lamp_nc_1", Vector3(0.0, 2.8, -134.0), Vector3(2.6, 0.8, 2.6), "gas_lamp", "north_corridor", "normal")
	_vm.call("pipe_nc_1", Vector3(3.2, 1.4, -138.0), Vector3(1.2, 2.0, 1.8), "copper_pipe", "north_corridor", "ready")
	_vm.call("thresh_alca", Vector3(-4.6, 0.15, -119.0), Vector3(1.4, 0.3, 3.4), "copper_threshold", "alcove_a", "ready")
	_vm.call("hearth_alca", Vector3(-9.5, 0.12, -119.0), Vector3(5.0, 0.24, 5.0), "warm_tile", "alcove_a", "warm")
	_vm.call("lamp_nc_2", Vector3(0.0, 2.8, -92.0), Vector3(2.6, 0.8, 2.6), "gas_lamp", "north_corridor", "normal")
	_vm.call("pipe_nc_2", Vector3(-3.2, 1.4, -96.0), Vector3(1.2, 2.0, 1.8), "copper_pipe", "north_corridor", "ready")
	_vm.call("thresh_alcb", Vector3(4.6, 0.15, -75.0), Vector3(1.4, 0.3, 3.4), "copper_threshold", "alcove_b", "ready")
	_vm.call("hearth_alcb", Vector3(9.5, 0.12, -75.0), Vector3(5.0, 0.24, 5.0), "warm_tile", "alcove_b", "warm")
	_vm.call("thresh_alcc", Vector3(-4.6, 0.15, -31.0), Vector3(1.4, 0.3, 3.4), "copper_threshold", "alcove_c", "ready")
	_vm.call("hearth_alcc", Vector3(-9.5, 0.12, -31.0), Vector3(5.0, 0.24, 5.0), "warm_tile", "alcove_c", "warm")
	_vm.call("wallpaper_nc", Vector3(-4.0, 1.55, -78.0), Vector3(0.6, 2.0, 110.0), "wallpaper_strip", "north_corridor", "steady")

	# --- Pendulum Atrium (T-01 + T-02 + S-03 + Warm Brazier) ---
	_vm.call("pendulum_bob", Vector3(0.0, 2.9, 16.0), Vector3(5.5, 1.2, 5.5), "foucault_pendulum", "pendulum_atrium", "safe")
	_vm.call("fixed_point_s03", Vector3(0.0, 0.15, 16.0), Vector3(3.4, 0.3, 3.4), "brouwer_pin", "pendulum_atrium", "idle")
	_vm.call("hearth_atrium", Vector3(0.0, 0.12, 8.0), Vector3(5.6, 0.24, 5.6), "warm_tile", "pendulum_atrium", "warm")
	_vm.call("gate_west_sign", Vector3(-21.2, 2.7, 16.0), Vector3(0.8, 0.9, 3.4), "t01_gate", "pendulum_atrium", "open")
	_vm.call("gate_east_sign", Vector3(21.2, 2.7, 16.0), Vector3(0.8, 0.9, 3.4), "t01_gate", "pendulum_atrium", "open")
	_vm.call("chime_indicator", Vector3(0.0, 3.0, 29.0), Vector3(6.0, 0.9, 1.2), "t02_chime", "pendulum_atrium", "quiet")

	# --- Dining Salon (U-02 + C-03 + P-02) ---
	_vm.call("boot_u02", Vector3(-46.0, 0.35, 16.0), Vector3(2.0, 0.6, 2.0), "displaced_boot", "dining_salon", "on_table")
	_vm.call("shoerack_u02", Vector3(-27.0, 0.35, 10.5), Vector3(2.2, 0.7, 2.2), "shoe_rack", "dining_salon", "empty")
	_vm.call("sign_c03", Vector3(-56.0, 2.7, 16.0), Vector3(0.9, 0.9, 3.8), "literal_sign_c03", "dining_salon", "active")
	_vm.call("cart_c03", Vector3(-51.0, 1.1, 12.0), Vector3(2.2, 1.4, 2.2), "luggage_cart", "dining_salon", "ready")
	_vm.call("hearth_dining", Vector3(-92.0, 0.12, 22.0), Vector3(5.6, 0.24, 5.6), "warm_tile", "dining_salon", "warm")
	_vm.call("seal_1_dining", Vector3(-120.0, 1.3, 16.0), Vector3(2.4, 1.4, 2.4), "relay_seal_1", "dining_salon", "available")

	# --- Archive Vault (S-02 + I-05 + I-02) ---
	_vm.call("hearth_archive", Vector3(36.0, 0.12, 22.0), Vector3(5.4, 0.24, 5.4), "warm_tile", "archive_vault", "warm")
	_vm.call("anchor_desk_arc", Vector3(36.0, 1.3, 11.0), Vector3(2.4, 1.2, 2.0), "s02_anchor_desk", "archive_vault", "unanchored")
	_vm.call("antimeme_code", Vector3(58.0, 1.55, 10.0), Vector3(2.2, 1.4, 1.4), "antimeme_code", "archive_vault", "visible")
	_vm.call("antimeme_wall", Vector3(76.0, 1.55, 16.0), Vector3(1.6, 2.4, 3.6), "antimeme_door", "archive_vault", "erased")
	_vm.call("telegraph_i02", Vector3(106.0, 1.35, 10.0), Vector3(2.4, 1.4, 2.0), "i02_telegraph", "archive_vault", "ready")
	_vm.call("seal_2_archive", Vector3(120.0, 1.3, 16.0), Vector3(2.4, 1.4, 2.4), "relay_seal_2", "archive_vault", "available")

	# --- Waiting Concourse (I-04 + D-03 + P-04) ---
	_vm.call("stranger_w1", Vector3(-34.0, 1.4, 50.0), Vector3(2.2, 2.2, 2.2), "i04_stranger", "waiting_concourse", "active")
	_vm.call("stranger_w2", Vector3(-26.0, 1.4, 70.0), Vector3(2.2, 2.2, 2.2), "i04_stranger", "waiting_concourse", "inactive")
	_vm.call("stranger_e1", Vector3(34.0, 1.4, 50.0), Vector3(2.2, 2.2, 2.2), "i04_stranger", "waiting_concourse", "active")
	_vm.call("stranger_e2", Vector3(26.0, 1.4, 70.0), Vector3(2.2, 2.2, 2.2), "i04_stranger", "waiting_concourse", "inactive")
	_vm.call("lamp_wait_w", Vector3(-42.0, 2.8, 60.0), Vector3(2.6, 0.8, 2.6), "gas_lamp", "waiting_concourse", "normal")
	_vm.call("pipe_wait_w", Vector3(-68.0, 1.4, 60.0), Vector3(1.4, 2.0, 1.8), "copper_pipe", "waiting_concourse", "ready")
	_vm.call("hearth_wait_w", Vector3(-52.0, 0.12, 58.0), Vector3(5.6, 0.24, 5.6), "warm_tile", "waiting_concourse", "warm")
	_vm.call("tally_station", Vector3(-58.0, 1.3, 76.0), Vector3(2.4, 1.4, 2.4), "station_tally", "waiting_concourse", "available")

	# --- Revolving Lift Shortcut (S-05 + B-01) ---
	_vm.call("lift_entry", Vector3(0.0, 1.5, 38.0), Vector3(3.4, 2.2, 1.8), "s05_lift", "revolving_lift", "active")
	_vm.call("lift_mid", Vector3(0.0, 1.5, 60.0), Vector3(3.4, 2.2, 1.8), "s05_lift", "revolving_lift", "active")

	# --- Clocktower Front Desk (C-01 + T-02 + B-01) ---
	_vm.call("hearth_desk", Vector3(-12.0, 0.12, 102.0), Vector3(5.6, 0.24, 5.6), "warm_tile", "clocktower_desk", "warm")
	_vm.call("checkout_bell", Vector3(0.0, 1.35, 103.0), Vector3(2.8, 1.4, 2.2), "c01_checkout", "clocktower_desk", "pending")
	_vm.call("east_candlestick", Vector3(18.0, 1.4, 96.0), Vector3(1.8, 1.4, 1.8), "s06_candlestick", "clocktower_desk", "symmetric")
	_vm.call("causal_scale", Vector3(12.0, 1.35, 103.0), Vector3(2.4, 1.4, 2.2), "b01_scale", "clocktower_desk", "balanced")
	_vm.call("chime_desk", Vector3(0.0, 3.0, 94.0), Vector3(5.0, 0.9, 1.2), "t02_chime", "clocktower_desk", "quiet")

	# --- Platform Exit (T-01 + C-01) ---
	_vm.call("passenger_ledger", Vector3(-8.0, 1.35, 126.0), Vector3(2.2, 1.4, 2.0), "i01_ledger", "platform_exit", "unsigned")
	_vm.call("gate_exit_sign", Vector3(0.0, 2.7, 134.0), Vector3(4.2, 1.0, 1.2), "t01_exit_gate", "platform_exit", "locked")
	_vm.call("exit_threshold", Vector3(0.0, 0.2, 148.0), Vector3(8.0, 0.4, 2.4), "exit_zone", "platform_exit", "ready")

	# Brass visual accent strips
	_add_visual_strip(arch_root, "BrassHearth302", Vector3(0, 0.02, -166), Vector3(6.4, 0.04, 6.4), mat_brass)
	_add_visual_strip(arch_root, "BrassThreshA", Vector3(-4.5, 0.02, -119.0), Vector3(0.4, 0.04, 3.6), mat_brass)
	_add_visual_strip(arch_root, "BrassThreshB", Vector3(4.5, 0.02, -75.0), Vector3(0.4, 0.04, 3.6), mat_brass)
	_add_visual_strip(arch_root, "BrassThreshC", Vector3(-4.5, 0.02, -31.0), Vector3(0.4, 0.04, 3.6), mat_brass)

	return {"root": arch_root, "vision_nodes": vision_nodes}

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

static func _add_wall_seg(parent: Node3D, n: String, a: Vector3, b: Vector3, mat: Material) -> void:
	var diff := b - a
	var length := diff.length()
	if length < 0.05:
		return
	var mid := (a + b) * 0.5 + Vector3(0.0, WALL_HEIGHT * 0.5, 0.0)
	var sz := Vector3(length, WALL_HEIGHT, WALL_THICK) if absf(diff.x) >= absf(diff.z) else Vector3(WALL_THICK, WALL_HEIGHT, length)
	_add_solid_box(parent, n, mid, sz, mat, 1)

static func _add_wall_with_door(parent: Node3D, n: String, a: Vector3, b: Vector3, door_coord: float, mat: Material) -> void:
	var half := DOOR_WIDTH * 0.5
	if absf(b.x - a.x) >= absf(b.z - a.z):
		var z := a.z
		_add_wall_seg(parent, n + "_a", Vector3(a.x, 0, z), Vector3(door_coord - half, 0, z), mat)
		_add_wall_seg(parent, n + "_b", Vector3(door_coord + half, 0, z), Vector3(b.x, 0, z), mat)
	else:
		var x := a.x
		_add_wall_seg(parent, n + "_a", Vector3(x, 0, a.z), Vector3(x, 0, door_coord - half), mat)
		_add_wall_seg(parent, n + "_b", Vector3(x, 0, door_coord + half), Vector3(x, 0, b.z), mat)

static func _add_wall_with_doors_x(parent: Node3D, n: String, x0: float, x1: float, z: float, doors: Array, mat: Material) -> void:
	var sorted := doors.duplicate()
	sorted.sort()
	var cur := x0
	var idx := 0
	for d in sorted:
		var d0 := float(d) - DOOR_WIDTH * 0.5
		if d0 > cur + 0.05:
			_add_wall_seg(parent, "%s_%d" % [n, idx], Vector3(cur, 0, z), Vector3(d0, 0, z), mat)
			idx += 1
		cur = float(d) + DOOR_WIDTH * 0.5
	if x1 > cur + 0.05:
		_add_wall_seg(parent, "%s_%d" % [n, idx], Vector3(cur, 0, z), Vector3(x1, 0, z), mat)

static func _add_wall_with_doors_z(parent: Node3D, n: String, x: float, z0: float, z1: float, doors: Array, mat: Material) -> void:
	var sorted := doors.duplicate()
	sorted.sort()
	var cur := z0
	var idx := 0
	for d in sorted:
		var d0 := float(d) - DOOR_WIDTH * 0.5
		if d0 > cur + 0.05:
			_add_wall_seg(parent, "%s_%d" % [n, idx], Vector3(x, 0, cur), Vector3(x, 0, d0), mat)
			idx += 1
		cur = float(d) + DOOR_WIDTH * 0.5
	if z1 > cur + 0.05:
		_add_wall_seg(parent, "%s_%d" % [n, idx], Vector3(x, 0, cur), Vector3(x, 0, z1), mat)
