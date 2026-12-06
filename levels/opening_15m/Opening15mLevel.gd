extends "res://framework/level/AcademyLevelBase.gd"
class_name Opening15mLevel
## Modular 15-minute standard opening level built strictly on AcademyLevelBase & 1900 World-OS rules.

const Rooms := preload("res://levels/opening_15m/Opening15mRooms.gd")
const RuleSim := preload("res://levels/opening_15m/Opening15mRuleSim.gd")
const PlayerScene := preload("res://gameplay/player/RoguePlayer.tscn")

var run_seed := 1
var player: CharacterBody3D
var sim: Opening15mRuleSim
var vision_nodes: Dictionary = {}
var _fallback_cam: Camera3D

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "opening_15m_standard",
		"title": "大都会中转站与百年饭店 · 15分钟标准开局",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			{"id": "o15_bed_302", "kind": "recipe", "catalog_id": "bed_turned_down", "pos": Vector3(-6.0, 0.0, -170.0), "yaw": 0.0, "zone": "302客房"},
			{"id": "o15_desk_302", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(-6.0, 0.0, -164.0), "yaw": PI * 0.5, "params": {"width": 1.6}, "zone": "302客房"},
			{"id": "o15_lamp_302", "kind": "recipe", "catalog_id": "banker_lamp", "pos": Vector3(-6.0, 1.08, -164.0), "yaw": 0.0, "params": {"light_energy": 1.1}, "zone": "302客房"},
			{"id": "o15_watch_304", "kind": "recipe", "catalog_id": "pocket_watch", "pos": Vector3(-3.0, 0.72, -184.0), "yaw": 0.0, "zone": "304焦黑室"},
			{"id": "o15_dining_table", "kind": "recipe", "catalog_id": "dining_table", "pos": Vector3(-46.0, 0.0, 16.0), "yaw": 0.0, "zone": "百年餐厅"},
			{"id": "o15_archive_shelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(58.0, 0.0, 9.0), "yaw": 0.0, "params": {"width": 2.2, "bays": 2, "shelves": 4}, "zone": "旧档案库"},
			{"id": "o15_front_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(0.0, 0.0, 103.0), "yaw": 0.0, "params": {"width": 2.4}, "zone": "钟楼前台"},
		],
		"interactables": [
			{
				"id": "o15_guest_notice",
				"title": "门背《夜间住客与同行旅客安全须知》",
				"anchor_world": Vector3(2.2, 1.55, -173.2),
				"hotspots": [{
					"id": "o15_read_notice", "part_name": "官僚告示", "verb": "阅读五条须知",
					"world_pos": Vector3(2.2, 1.55, -173.2), "action_id": "read_notice", "dialogue_id": "dlg_notice_302",
				}],
			},
			{
				"id": "o15_page_304",
				"title": "304 室焦黑残页",
				"anchor_world": Vector3(-3.0, 0.55, -184.0),
				"hotspots": [{
					"id": "o15_read_304", "part_name": "焦黑纸页", "verb": "对照证伪并拾取怀表",
					"world_pos": Vector3(-3.0, 0.55, -184.0), "action_id": "read_304_page", "dialogue_id": "dlg_page_304",
				}],
			},
			{
				"id": "o15_checkout_bell",
				"title": "前台铜盘与退房铃",
				"anchor_world": Vector3(0.0, 1.15, 103.0),
				"hotspots": [{
					"id": "o15_ring_bell", "part_name": "退房铃", "verb": "归还全员房钥并摇铃",
					"world_pos": Vector3(0.0, 1.15, 103.0), "action_id": "ring_checkout", "dialogue_id": "dlg_checkout_done",
				}],
			},
		],
		"triggers": [
			{"id": "trg_o15_p02_wake", "how": "开局暖砖教学", "source_id": "hearth_302", "condition": "在 302 壁炉花砖内醒来", "dialogue_id": "dlg_notice_302", "effect": "建立 P-02 铜边暖砖边界意识"},
			{"id": "trg_o15_p04_hale", "how": "304 室青焰前摇", "source_id": "lamp_304", "condition": "进入 304 室且霍铎未受说服", "dialogue_id": "dlg_hale_valve_warn", "effect": "4.0s 可视前摇：玩家制止霍铎拧阀并湿布蒙灯握铜管"},
			{"id": "trg_o15_t01_gate", "how": "中庭傅科摆相位校验", "source_id": "pendulum_bob", "condition": "通过东西翼或站台铁闸", "dialogue_id": "dlg_pendulum_sync", "effect": "相位不对或双跳时迫使绕行备选翼或等待"},
		],
		"dialogues": [
			{"id": "dlg_notice_302", "speaker": "", "voice_profile": "resident", "text_zh": "门背贴着管理处须知：暖砖勿越铜边；青火开大阀；离房压铜元留微火；离馆必摇退房铃；遇角落怪客低头看报。", "text_en": "Door notice: stay inside brass hearth tiles; open valve on cyan flame; leave coin and pilot flame; ring checkout bell; read paper past odd strangers."},
			{"id": "dlg_page_304", "speaker": "", "voice_profile": "resident", "text_zh": "焦黑残页警告：别信门背第二条！见青火须湿布蒙灯握铜管；长廊墙纸发抖找铜门槛侧室；钟鸣前十息禁药。", "text_en": "Charred page: ignore clause 2! Smother cyan flame with damp cloth and grip copper pipe; reset corridor jitter at brass thresholds; no healing ten breaths before chime."},
			{"id": "dlg_hale_valve_warn", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "灯焰发青了，按铁路局规矩该把阀门拧到最大排沼气——我这就去拧！", "text_en": "Flame turned cyan—railroad manual says open the valve wide to burn off marsh gas. Reaching for it now!"},
			{"id": "dlg_pendulum_sync", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "盯紧大厅傅科摆和怀表秒针，双跳时别推铁门，相位不对就先去另一翼做准备。", "text_en": "Watch the pendulum against your pocket watch—never push on a double-tick; divert to the open wing if phase is off."},
			{"id": "dlg_checkout_done", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "钥匙都丢进铜盘、铃也摇响了。现在去站台铁闸卡准发车窗。", "text_en": "Both keys are in the brass tray and the bell has rung. Time the final platform gate now."},
		],
		"ai_routes": [
			{
				"actor_id": "hale",
				"actor_name": "霍铎 (Hale)",
				"role": "partner",
				"waypoints": [
					{"pos": Vector3(0.0, 0.0, -166.0), "action": "在 302 室壁炉铜边暖砖内醒来", "rule_tag": "P-02", "foreshadow_sec": 0.0, "dialogue_id": "dlg_notice_302"},
					{"pos": Vector3(3.0, 0.0, -182.0), "action": "在 304 室受铁路派规矩驱使准备拧大青焰煤气阀（需玩家制止）", "rule_tag": "P-04", "is_rule_mistake": true, "foreshadow_sec": 4.0, "dialogue_id": "dlg_hale_valve_warn"},
					{"pos": Vector3(0.0, 0.0, 14.0), "action": "在傅科摆中庭协助报时与校验铁闸相位", "rule_tag": "T-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_pendulum_sync"},
					{"pos": Vector3(0.0, 0.0, 102.0), "action": "在钟楼前台归还房钥并配合摇响退房铃", "rule_tag": "C-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_checkout_done"},
				],
			},
		],
	}

func _on_level_ready() -> void:
	var built := Rooms.build_world(self)
	vision_nodes = built.get("vision_nodes", {})

	sim = RuleSim.new()
	sim.setup(run_seed)

	player = PlayerScene.instantiate()
	player.first_person = true
	add_child(player)
	player.spawn_at(Vector3(0.0, 0.05, -166.0), 0.0, 0.0)

	_fallback_cam = player.camera()

func get_level_camera() -> Camera3D:
	if is_instance_valid(player):
		return player.camera()
	return _fallback_cam

func get_player_position() -> Vector3:
	if is_instance_valid(player):
		return player.global_position
	return Vector3.ZERO

func _physics_process(delta: float) -> void:
	if sim == null or not is_instance_valid(player) or sim.finished:
		return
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

func try_player_interact(action_id: String, target_marker_id: String = "") -> bool:
	if sim == null or sim.finished or not sim.busy_action.is_empty():
		return false
	if not target_marker_id.is_empty() and vision_nodes.has(target_marker_id):
		var mpos: Vector3 = vision_nodes[target_marker_id].global_position
		var d := Vector2(player.global_position.x - mpos.x, player.global_position.z - mpos.z).length()
		if d > 5.0:
			return false
	var dur := 8.0
	match action_id:
		"read_notice": dur = 22.0
		"read_304_page": dur = 24.0
		"stop_hale": dur = 6.0
		"damp_and_pipe": dur = 16.0
		"anchor_302": dur = 16.0
		"pickup_boot": dur = 7.0
		"return_boot": dur = 8.0
		"board_cart": dur = 5.0
		"collect_seal_1": dur = 16.0
		"anchor_archive": dur = 16.0
		"transcribe_code": dur = 20.0
		"reanchor_wall": dur = 18.0
		"copy_telegraph": dur = 24.0
		"collect_seal_2": dur = 16.0
		"collect_tally": dur = 16.0
		"calibrate_watch": dur = 24.0
		"break_symmetry": dur = 18.0
		"sign_ledger": dur = 20.0
		"ring_checkout": dur = 22.0
		"balance_scale": dur = 12.0
		"use_bandage": dur = 6.0
	return sim.start_action(action_id, dur, target_marker_id)

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	try_player_interact(action_id)
