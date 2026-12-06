extends "res://framework/level/AcademyLevelBase.gd"
class_name Opening15mLevel
## Multi-storey 1900 opening level (Metropolitan transit station & grand hotel).
## The architecture is authored in opening_15m_structure.tscn (this node is its "Level" child);
## catalog furniture comes from the manifest, the rules from Opening15mRuleSim.
## Player display: visible 6.5-head detective on a low shoulder camera, carried lantern,
## and a compact English objective list.

const Rooms := preload("res://levels/opening_15m/Opening15mRooms.gd")
const RuleSim := preload("res://levels/opening_15m/Opening15mRuleSim.gd")
const Layout := preload("res://levels/opening_15m/Opening15mLayout.gd")
const Hud := preload("res://levels/opening_15m/Opening15mHud.gd")
const PlayerScene := preload("res://gameplay/player/RoguePlayer.tscn")
const SCENE_PATH := "res://levels/opening_15m/opening_15m_structure.tscn"

## Seconds each physical action locks the player (reading and handling, kept short on purpose).
const ACTION_SEC := {
	"read_notice": 6.0, "read_304_page": 6.0, "read_lecture": 4.0, "stop_hale": 3.0, "damp_and_pipe": 5.0,
	"anchor_302": 4.0, "pickup_boot": 2.0, "return_boot": 3.0, "board_cart": 2.0, "collect_seal_1": 4.0,
	"anchor_archive": 4.0, "transcribe_code": 6.0, "reanchor_wall": 5.0, "copy_telegraph": 6.0,
	"collect_seal_2": 4.0, "collect_tally": 4.0, "calibrate_watch": 6.0, "break_symmetry": 5.0,
	"sign_ledger": 5.0, "ring_checkout": 6.0, "balance_scale": 4.0, "use_bandage": 3.0,
	"russell_unseal": 8.0, "ride_lift": 5.5,
}

## action -> default marker (range check); per-hotspot markers come from the interaction context.
const HOTSPOTS := [
	["o15_read_notice", "o15_guest_notice", "Door-back notice", "Notice", "Read the five rules", "read_notice", "notice_302", "dlg_notice_302"],
	["o15_read_304", "o15_page_304", "Charred page", "Page", "Compare it with the notice", "read_304_page", "page_304", "dlg_page_304"],
	["o15_read_lecture", "o15_lecture", "Red-cross lecture leaf", "Leaf", "Take the lecture leaf", "read_lecture", "lecture_304", ""],
	["o15_stop_hale", "o15_hale", "Hale at the valve", "Hale", "Stop him turning the valve", "stop_hale", "hale_actor", "dlg_hale_valve_warn"],
	["o15_pipe_304", "o15_pipe_304", "Copper pipe", "Pipe", "Damp cloth and grip it", "damp_and_pipe", "pipe_304", ""],
	["o15_pipe_nc_1", "o15_pipe_nc_1", "Copper pipe", "Pipe", "Damp cloth and grip it", "damp_and_pipe", "pipe_nc_1", ""],
	["o15_pipe_nc_2", "o15_pipe_nc_2", "Copper pipe", "Pipe", "Damp cloth and grip it", "damp_and_pipe", "pipe_nc_2", ""],
	["o15_pipe_wait", "o15_pipe_wait", "Copper pipe", "Pipe", "Damp cloth and grip it", "damp_and_pipe", "pipe_wait_w", ""],
	["o15_anchor_302", "o15_anchor_302", "Room desk", "Desk", "Press a coin, leave a pilot flame", "anchor_302", "anchor_desk_302", ""],
	["o15_calibrate", "o15_pendulum", "Foucault pendulum", "Pendulum", "Time your watch to the swing", "calibrate_watch", "pendulum_bob", "dlg_pendulum_sync"],
	["o15_pickup_boot", "o15_boot", "Muddy boot", "Boot", "Pick up the boot", "pickup_boot", "boot_u02", ""],
	["o15_return_boot", "o15_shoerack", "Shoe rack", "Rack", "Put the boot back", "return_boot", "shoerack_u02", ""],
	["o15_board_cart", "o15_cart", "Luggage cart", "Cart", "Ride the cart past the marble sign", "board_cart", "cart_c03", ""],
	["o15_seal_1", "o15_seal_1", "First seal", "Seal", "Lift the seal", "collect_seal_1", "seal_1_dining", ""],
	["o15_anchor_arc", "o15_anchor_arc", "Archive desk", "Desk", "Press a coin, leave a pilot flame", "anchor_archive", "anchor_desk_arc", ""],
	["o15_code", "o15_code", "Chalk numerals", "Board", "Copy the numerals", "transcribe_code", "antimeme_code", ""],
	["o15_wall", "o15_wall", "Blank wall", "Wall", "Anchor the hidden door", "reanchor_wall", "antimeme_wall", ""],
	["o15_telegraph", "o15_telegraph", "Telegraph", "Key", "Send the copied message", "copy_telegraph", "telegraph_i02", ""],
	["o15_seal_2", "o15_seal_2", "Second seal", "Seal", "Lift the seal", "collect_seal_2", "seal_2_archive", ""],
	["o15_tally", "o15_tally_w", "Ticket spike", "Tally", "Take the tally ticket", "collect_tally", "tally_station", ""],
	["o15_tally_up", "o15_tally_u", "Ticket spike", "Tally", "Take the tally ticket", "collect_tally", "tally_upper", ""],
	["o15_lift", "o15_lift", "Freight lift", "Lever", "Ride the lift down", "ride_lift", "lift_panel", ""],
	["o15_candle", "o15_candle", "Candlestick", "Candlestick", "Knock it out of line", "break_symmetry", "east_candlestick", ""],
	["o15_scale", "o15_scale", "Brass scale", "Scale", "Square the books", "balance_scale", "causal_scale", ""],
	["o15_catalogue", "o15_catalogue", "Master catalogue", "Catalogue", "Write the catalogue into itself", "russell_unseal", "catalog_ledger", ""],
	["o15_ring_bell", "o15_checkout_bell", "Front desk bell", "Bell", "Return both keys and ring", "ring_checkout", "checkout_bell", "dlg_checkout_done"],
	["o15_ledger", "o15_ledger", "Passenger ledger", "Ledger", "Sign out", "sign_ledger", "passenger_ledger", ""],
]

## Catalog furniture (AcademyFurnitureCatalog recipes / GLB, PBR-refined at spawn).
const FURNITURE := [
	["o15_bed_302", "bed_turned_down", Vector3(-6.0, 0.0, -170.0), 0.0, {}, "302"],
	["o15_desk_302", "reception_desk", Vector3(-6.0, 0.0, -164.0), PI * 0.5, {"width": 1.6}, "302"],
	["o15_lamp_302", "banker_lamp", Vector3(-6.0, 1.08, -164.0), 0.0, {"light_energy": 1.1}, "302"],
	["o15_stove_302", "stove", Vector3(-8.6, 0.0, -157.8), PI, {}, "302"],
	["o15_chest_302", "foot_chest", Vector3(-6.0, 0.0, -173.0), 0.0, {}, "302"],
	["o15_watch_304", "pocket_watch", Vector3(-3.0, 0.72, -185.4), 0.0, {}, "304"],
	["o15_bookshelf_304", "bookshelf", Vector3(-9.4, 0.0, -187.0), PI * 0.5, {"width": 2.2, "bays": 2, "shelves": 4}, "304"],
	["o15_papers_304", "loose_papers", Vector3(-3.0, 0.02, -184.8), 0.0, {}, "304"],
	["o15_books_304", "book_stack", Vector3(4.5, 0.02, -189.4), 0.0, {}, "304"],
	["o15_dining_table", "dining_table", Vector3(-46.0, 0.0, 16.0), 0.0, {}, "dining"],
	["o15_dining_table_b", "dining_table", Vector3(-70.0, 0.0, 8.0), 0.0, {}, "dining"],
	["o15_dining_bench_a", "bench", Vector3(-46.0, 0.0, 19.6), 0.0, {}, "dining"],
	["o15_dining_bench_b", "bench", Vector3(-46.0, 0.0, 12.4), PI, {}, "dining"],
	["o15_crockery", "crockery_shelf", Vector3(-100.0, 0.0, 5.0), 0.0, {}, "dining"],
	["o15_cellar_crates", "crates", Vector3(-124.0, -4.8, 9.0), 0.0, {}, "cellar"],
	["o15_cellar_chest", "foot_chest", Vector3(-124.0, -4.8, 23.0), PI * 0.5, {}, "cellar"],
	["o15_archive_shelf", "bookshelf", Vector3(58.0, 0.0, 9.0), 0.0, {"width": 2.2, "bays": 2, "shelves": 4}, "archive"],
	["o15_archive_shelf_b", "bookshelf", Vector3(44.0, 0.0, 27.4), PI, {"width": 2.2, "bays": 2, "shelves": 4}, "archive"],
	["o15_archive_shelf_c", "bookshelf", Vector3(66.0, 0.0, 27.4), PI, {"width": 2.2, "bays": 2, "shelves": 4}, "archive"],
	["o15_archive_desk", "reception_desk", Vector3(36.0, 0.0, 11.0), PI * 0.5, {"width": 1.6}, "archive"],
	["o15_loft_counter", "work_counter", Vector3(106.0, 4.8, 6.9), 0.0, {}, "loft"],
	["o15_loft_shelf", "bookshelf", Vector3(120.0, 4.8, 6.6), 0.0, {"width": 2.2, "bays": 2, "shelves": 4}, "loft"],
	["o15_conc_bench_a", "bench", Vector3(-30.0, 0.0, 42.0), 0.0, {}, "concourse"],
	["o15_conc_bench_b", "bench", Vector3(30.0, 0.0, 42.0), 0.0, {}, "concourse"],
	["o15_conc_bench_c", "bench", Vector3(-30.0, 0.0, 80.0), PI, {}, "concourse"],
	["o15_conc_bench_d", "bench", Vector3(30.0, 0.0, 80.0), PI, {}, "concourse"],
	["o15_tally_counter", "work_counter", Vector3(-58.0, 0.0, 78.4), PI, {}, "concourse"],
	["o15_conc_crates", "crates", Vector3(60.0, 0.0, 60.0), 0.0, {}, "concourse"],
	["o15_floor_lamp_w", "floor_lamp", Vector3(-20.0, 0.0, 60.0), 0.0, {}, "concourse"],
	["o15_floor_lamp_e", "floor_lamp", Vector3(20.0, 0.0, 60.0), 0.0, {}, "concourse"],
	["o15_front_desk", "reception_desk", Vector3(9.0, 0.0, 108.4), PI, {"width": 2.4}, "clock hall"],
	["o15_catalogue_desk", "pedestal_desk", Vector3(-9.0, 0.0, 108.4), PI, {}, "clock hall"],
	["o15_clock_chair", "high_back_chair", Vector3(-9.0, 0.0, 110.4), PI, {}, "clock hall"],
	["o15_mezz_counter", "work_counter", Vector3(10.0, 4.8, 94.4), PI, {}, "mezzanine"],
	["o15_ledger_desk", "pedestal_desk", Vector3(-8.0, 0.0, 127.4), PI, {}, "platform"],
	["o15_ledger_ink", "inkwell_quill", Vector3(-8.0, 1.0, 127.4), 0.0, {}, "platform"],
	["o15_platform_bench", "bench", Vector3(10.0, 0.0, 124.0), 0.0, {}, "platform"],
]

var run_seed := 1
var third_person := true
var player: CharacterBody3D
var sim: Opening15mRuleSim
var vision_nodes: Dictionary = {}

var _structure: Node
var _lift: Node
var _ride_t := -1.0
var _lantern: OmniLight3D
var _objective: Label
var _hud
var _shake := 0.0
var _feel_t := 0.0
var _objective_t := 0.0

func define_level_manifest() -> Dictionary:
	var objects := []
	for f in FURNITURE:
		objects.append({"id": f[0], "kind": "recipe", "catalog_id": f[1], "pos": f[2], "yaw": f[3], "params": f[4], "zone": f[5]})
	var interactables := []
	for h in HOTSPOTS:
		var mpos: Vector3 = Layout.MARKERS[h[6]].pos
		var spot := {"id": h[0], "part_name": h[3], "verb": h[4], "world_pos": mpos, "action_id": h[5]}
		if h[7] != "":
			spot["dialogue_id"] = h[7]
		interactables.append({"id": h[1], "title": h[2], "anchor_world": mpos, "hotspots": [spot]})
	return {
		"level_id": "opening_15m_standard",
		"title": "Metropolitan Transit Station and Grand Hotel - Standard Opening",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": objects,
		"interactables": interactables,
		"triggers": [
			{"id": "trg_o15_p02_wake", "how": "Hearth tile teaching", "source_id": "hearth_302", "condition": "Wake inside the brass hearth tiles of room 302", "dialogue_id": "dlg_notice_302", "effect": "Teaches the brass edge of warm tiles"},
			{"id": "trg_o15_p04_hale", "how": "Cyan flame telegraph", "source_id": "lamp_304", "condition": "Enter room 304 while Hale is not yet persuaded", "dialogue_id": "dlg_hale_valve_warn", "effect": "A visible wind-up: stop Hale, then smother the lamp and grip the copper pipe"},
			{"id": "trg_o15_t01_gate", "how": "Pendulum phase check", "source_id": "pendulum_bob", "condition": "Pass a gate", "dialogue_id": "dlg_pendulum_sync", "effect": "A double tick sends you round by the other wing or makes you wait"},
			{"id": "trg_o15_s06_wind", "how": "Winding stair", "source_id": "spiral_302_top", "condition": "Climb the stair in room 302 for one and a half turns", "effect": "Lets you out on the atrium gallery and skips the north corridor"},
		],
		"dialogues": [
			{"id": "dlg_notice_302", "speaker": "", "voice_profile": "resident", "text_zh": "门背贴着管理处须知：暖砖勿越铜边；青火开大阀；离房压铜元留微火；离馆必摇退房铃；遇角落怪客低头看报。", "text_en": "Door notice: stay inside brass hearth tiles; open valve on cyan flame; leave coin and pilot flame; ring checkout bell; read paper past odd strangers."},
			{"id": "dlg_page_304", "speaker": "", "voice_profile": "resident", "text_zh": "焦黑残页警告：别信门背第二条！见青火须湿布蒙灯握铜管；长廊墙纸发抖找铜门槛侧室；钟鸣前十息禁药。", "text_en": "Charred page: ignore clause 2! Smother cyan flame with damp cloth and grip copper pipe; reset corridor jitter at brass thresholds; no healing ten breaths before chime."},
			{"id": "dlg_hale_valve_warn", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "灯焰发青了，按铁路局规矩该把阀门拧到最大排沼气——我这就去拧！", "text_en": "Flame turned cyan - railroad manual says open the valve wide to burn off marsh gas. Reaching for it now!"},
			{"id": "dlg_pendulum_sync", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "盯紧大厅傅科摆和怀表秒针，双跳时别推铁门，相位不对就先去另一翼做准备。", "text_en": "Watch the pendulum against your pocket watch - never push on a double-tick; divert to the open wing if phase is off."},
			{"id": "dlg_checkout_done", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "钥匙都丢进铜盘、铃也摇响了。现在去站台铁闸卡准发车窗。", "text_en": "Both keys are in the brass tray and the bell has rung. Time the final platform gate now."},
		],
		"ai_routes": [
			{
				"actor_id": "hale", "actor_name": "霍铎 (Hale)", "role": "partner",
				"waypoints": [
					{"pos": Vector3(0.0, 0.0, -166.0), "action": "Wakes inside the brass hearth tiles of room 302", "rule_tag": "P-02", "foreshadow_sec": 0.0, "dialogue_id": "dlg_notice_302"},
					{"pos": Vector3(3.0, 0.0, -182.0), "action": "Prepares to open the big cyan gas valve in room 304 (needs stopping)", "rule_tag": "P-04", "is_rule_mistake": true, "foreshadow_sec": 4.0, "dialogue_id": "dlg_hale_valve_warn"},
					{"pos": Vector3(0.0, 0.0, 14.0), "action": "Calls the pendulum phase in the atrium", "rule_tag": "T-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_pendulum_sync"},
					{"pos": Vector3(9.0, 0.0, 106.0), "action": "Returns the room keys and rings the checkout bell", "rule_tag": "C-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_checkout_done"},
				],
			},
		],
	}

func _on_level_ready() -> void:
	_structure = content_root()
	for n in _structure.find_children("*", "StaticBody3D", true, false):
		if n.has_method("set_vision_state") and str(n.get("vision_id")) != "":
			vision_nodes[str(n.get("vision_id"))] = n
	_lift = _structure.find_child("FreightLift", true, false)

	sim = RuleSim.new()
	sim.setup(run_seed)

	player = PlayerScene.instantiate()
	player.first_person = not third_person
	add_child(player)
	player.spawn_at(Vector3(0.0, 0.05, -166.0), 0.0, 0.0)
	if third_person:
		player._distance = 3.9
		player._distance_smooth = 3.9
		player._pitch = 0.36
	_lantern = OmniLight3D.new()
	_lantern.name = "PlayerLantern"
	_lantern.light_color = Color(1.0, 0.84, 0.62)
	_lantern.light_energy = 1.0
	_lantern.omni_range = 7.5
	_lantern.position = Vector3(0.25, 1.7, 0.1)
	player.add_child(_lantern)

	_objective = Label.new()
	_objective.position = Vector2(14, 10)
	_objective.add_theme_font_size_override("font_size", 15)
	_objective.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
	_objective.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_objective.add_theme_constant_override("outline_size", 5)
	ui_layer.add_child(_objective)
	_hud = Hud.new()
	_hud.name = "Opening15mHud"
	ui_layer.add_child(_hud)
	_hud.bind(sim)

func get_level_camera() -> Camera3D:
	if is_instance_valid(player):
		return player.camera()
	return null

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

## Mouse-look gain of the active camera (the pilot steers through player.orbit_by).
func look_gain() -> float:
	return 0.008 if third_person else 0.0022

func _physics_process(delta: float) -> void:
	if sim == null or not is_instance_valid(player) or sim.finished:
		return
	if _ride_t >= 0.0:
		# the player rides the car: centred on the deck, y follows the moving car
		_ride_t += delta
		var p := player.global_position
		p.x = lerpf(p.x, 0.0, minf(1.0, delta * 4.0))
		p.z = lerpf(p.z, 34.5, minf(1.0, delta * 4.0))
		p.y = (_lift.global_position.y if _lift != null else p.y) + 0.05
		player.global_position = p
		player.velocity = Vector3.ZERO
		if _ride_t >= 5.6:
			_ride_t = -1.0
	if not sim.busy_action.is_empty():
		player.set_controls_enabled(false)
	else:
		player.set_controls_enabled(true)
		if sim.riding_cart:
			player.set_pace_limit(1.45)
		elif sim.reading_paper:
			player.set_pace_limit(player.CAREFUL_SPEED)
		else:
			player.set_pace_limit(INF)

	var horiz_speed := Vector2(player.velocity.x, player.velocity.z).length()
	sim.step(delta, player.global_position, horiz_speed, vision_nodes)
	if sim.pending_teleport != Vector3.INF:
		player.global_position = sim.pending_teleport
		player.velocity = Vector3.ZERO
		sim.pending_teleport = Vector3.INF
	_objective_t += delta
	if _objective_t > 0.25:
		_objective_t = 0.0
		_objective.text = sim.objective_text()
	_apply_feel(delta)

## Camera feel: a faint rumble on the freight lift and a slow sway on the catwalk (real display only).
func _apply_feel(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam: Camera3D = player.camera()
	if cam == null:
		return
	var amp := 0.0
	if _ride_t >= 0.0:
		amp = 0.045
	elif sim.current_room == "catwalk":
		amp = 0.012
	_shake = lerpf(_shake, amp, minf(1.0, delta * 3.0))
	_feel_t += delta
	cam.h_offset = sin(_feel_t * 31.0) * _shake + sin(_feel_t * 13.0) * _shake * 0.5
	cam.v_offset = sin(_feel_t * 27.0 + 1.3) * _shake

func try_player_interact(action_id: String, target_marker_id: String = "") -> bool:
	if sim == null or sim.finished or not sim.busy_action.is_empty():
		return false
	if not target_marker_id.is_empty() and vision_nodes.has(target_marker_id):
		var mpos: Vector3 = (vision_nodes[target_marker_id] as Node3D).global_position
		var d := Vector2(player.global_position.x - mpos.x, player.global_position.z - mpos.z).length()
		if d > 5.0 or absf(player.global_position.y - (mpos.y - 1.0)) > 3.2:
			return false
	if not sim.can_start(action_id):
		return false
	if action_id == "ride_lift":
		if _lift == null or bool(_lift.get("is_open")):
			return false
		var pp := player.global_position
		if absf(pp.x) > 2.6 or pp.z < 32.3 or pp.z > 36.7 or pp.y > 0.5:
			return false  # not standing on the car deck
		_lift.call("open")
		_ride_t = 0.0
	return sim.start_action(action_id, float(ACTION_SEC.get(action_id, 5.0)), target_marker_id)

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	var marker := ""
	var hid := str(ctx.get("hotspot_id", ""))
	for h in HOTSPOTS:
		if h[0] == hid:
			marker = h[6]
	try_player_interact(action_id, marker)
