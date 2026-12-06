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
var visual_refs: Dictionary = {}
var _fallback_cam: Camera3D
var _anim_t := 0.0

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "opening_15m_standard",
		"title": "大都会中转站与百年饭店 · 15分钟标准开局",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			{"id": "o15_bed_302", "kind": "recipe", "catalog_id": "bed_turned_down", "pos": Vector3(-4.2, 0.0, -51.5), "yaw": PI * 0.5, "zone": "302客房"},
			{"id": "o15_desk_302", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(-4.4, 0.0, -47.0), "yaw": PI * 0.5, "params": {"width": 1.6}, "zone": "302客房"},
			{"id": "o15_lamp_302", "kind": "recipe", "catalog_id": "banker_lamp", "pos": Vector3(-4.4, 1.08, -47.0), "yaw": 0.0, "params": {"light_energy": 1.1}, "zone": "302客房"},
			{"id": "o15_watch_304", "kind": "recipe", "catalog_id": "pocket_watch", "pos": Vector3(-3.2, 0.88, -60.0), "yaw": 0.0, "zone": "304焦黑室"},
			{"id": "o15_dining_table", "kind": "recipe", "catalog_id": "dining_table", "pos": Vector3(-33.0, 0.0, 2.0), "yaw": 0.0, "zone": "百年餐厅"},
			{"id": "o15_archive_shelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(34.0, 0.0, 8.8), "yaw": PI, "params": {"width": 2.2, "bays": 2, "shelves": 4}, "zone": "旧阅览室"},
			{"id": "o15_front_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(0.0, 0.0, 50.0), "yaw": 0.0, "params": {"width": 2.4}, "zone": "钟楼前台"},
		],
		"interactables": [
			{
				"id": "o15_guest_notice",
				"title": "门背《夜间住客与同行旅客安全须知》",
				"anchor_world": Vector3(2.4, 1.55, -53.5),
				"hotspots": [{
					"id": "o15_read_notice", "part_name": "官僚告示", "verb": "阅读五条须知",
					"world_pos": Vector3(2.4, 1.55, -53.5), "action_id": "read_notice", "dialogue_id": "dlg_notice_302",
				}],
			},
			{
				"id": "o15_page_304",
				"title": "304 室焦黑残页",
				"anchor_world": Vector3(-3.2, 0.85, -60.0),
				"hotspots": [{
					"id": "o15_read_304", "part_name": "焦黑纸页", "verb": "对照证伪并拾取怀表",
					"world_pos": Vector3(-3.2, 0.85, -60.0), "action_id": "read_304_page", "dialogue_id": "dlg_page_304",
				}],
			},
			{
				"id": "o15_checkout_bell",
				"title": "前台铜盘与退房铃",
				"anchor_world": Vector3(0.0, 1.15, 50.0),
				"hotspots": [{
					"id": "o15_ring_bell", "part_name": "退房铃", "verb": "归还全员房钥并摇铃",
					"world_pos": Vector3(0.0, 1.15, 50.0), "action_id": "ring_checkout", "dialogue_id": "dlg_checkout_done",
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
					{"pos": Vector3(0.0, 0.0, -48.0), "action": "在 302 室壁炉铜边暖砖内醒来", "rule_tag": "P-02", "foreshadow_sec": 0.0, "dialogue_id": "dlg_notice_302"},
					{"pos": Vector3(2.4, 0.0, -58.5), "action": "在 304 室受铁路派规矩驱使准备拧大青焰煤气阀（需玩家制止）", "rule_tag": "P-04", "is_rule_mistake": true, "foreshadow_sec": 4.0, "dialogue_id": "dlg_hale_valve_warn"},
					{"pos": Vector3(0.0, 0.0, 0.0), "action": "在傅科摆中庭协助报时与校验铁闸相位", "rule_tag": "T-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_pendulum_sync"},
					{"pos": Vector3(0.0, 0.0, 49.0), "action": "在钟楼前台归还房钥并配合摇响退房铃", "rule_tag": "C-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_checkout_done"},
				],
			},
		],
	}

func _on_level_ready() -> void:
	var built := Rooms.build_world(self)
	vision_nodes = built.get("vision_nodes", {})
	visual_refs = built.get("visual_refs", {})

	# Ensure manifest furniture objects also have solid Layer-1 colliders
	var manifest_col_sizes := {
		"o15_bed_302": Vector3(1.25, 0.9, 2.0),
		"o15_desk_302": Vector3(1.65, 1.05, 0.8),
		"o15_dining_table": Vector3(1.75, 0.85, 1.05),
		"o15_archive_shelf": Vector3(2.2, 2.3, 0.55),
		"o15_front_desk": Vector3(2.45, 1.08, 0.85),
	}
	for oid in manifest_col_sizes:
		if spawned_objects.has(oid) and is_instance_valid(spawned_objects[oid]):
			_attach_solid_collider(spawned_objects[oid], manifest_col_sizes[oid])

	sim = RuleSim.new()
	sim.setup(run_seed)

	player = PlayerScene.instantiate()
	player.first_person = true
	add_child(player)
	player.spawn_at(Vector3(0.0, 0.05, -48.0), 0.0, 0.0)

	_fallback_cam = player.camera()

static func _attach_solid_collider(node: Node3D, sz: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "ManifestSolidCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(0.0, sz.y * 0.5, 0.0)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	node.add_child(body)

func get_level_camera() -> Camera3D:
	if is_instance_valid(player):
		return player.camera()
	return _fallback_cam

func get_player_position() -> Vector3:
	if is_instance_valid(player):
		return player.global_position
	return Vector3.ZERO

func _process(delta: float) -> void:
	_anim_t += delta
	if sim == null or visual_refs.is_empty():
		return

	# 1. Animate Foucault Pendulum swing + resonance halo (green=safe, red=double_tick)
	if visual_refs.has("pendulum_bob"):
		var pend: Dictionary = visual_refs["pendulum_bob"]
		var pivot: Node3D = pend.get("pivot")
		if is_instance_valid(pivot):
			var dtick := sim.is_double_tick(0.0)
			var freq := 2.9 if dtick else 1.45
			pivot.rotation.z = sin(_anim_t * freq) * (0.48 if dtick else 0.36)
			var pcol := Color("ff2838") if dtick else Color("33ff88")
			var plight: OmniLight3D = pend.get("light")
			if is_instance_valid(plight):
				plight.light_color = pcol
				plight.light_energy = 2.8 if dtick else 1.9
			var hmat: StandardMaterial3D = pend.get("halo_mat")
			if hmat != null:
				hmat.albedo_color = pcol
				hmat.emission = pcol

	# 2. Animate Cyan Gas Lamps (#22ffbb when cyan, warm amber #ffbf70 when normal)
	for lid in ["lamp_304", "lamp_nc_1", "lamp_nc_2", "lamp_wait_w"]:
		if visual_refs.has(lid):
			var lref: Dictionary = visual_refs[lid]
			var is_cyan := sim.is_lamp_cyan(lid)
			var col := Color("22ffbb") if is_cyan else Color("ffbf70")
			var light: OmniLight3D = lref.get("light")
			if is_instance_valid(light):
				light.light_color = col
				light.light_energy = (2.8 + sin(_anim_t * 10.0) * 0.35) if is_cyan else 1.3
			var mmat: StandardMaterial3D = lref.get("mantle_mat")
			if mmat != null:
				mmat.albedo_color = col
				mmat.emission = col
				mmat.emission_energy_multiplier = 3.4 if is_cyan else 1.7

	# 3. Animate Gate Phase Lanterns (green=open, amber=phase_locked/locked, red=double_tick)
	for gid in ["gate_west_sign", "gate_east_sign", "gate_exit_sign"]:
		if visual_refs.has(gid) and vision_nodes.has(gid):
			var gref: Dictionary = visual_refs[gid]
			var st := str(vision_nodes[gid].get_meta("vision_state", "locked"))
			var gcol := Color("ffaa22")
			if st == "open":
				gcol = Color("33ff88")
			elif st == "double_tick":
				gcol = Color("ff2233")
			var glight: OmniLight3D = gref.get("light")
			if is_instance_valid(glight):
				glight.light_color = gcol
			var lmat: StandardMaterial3D = gref.get("lantern_mat")
			if lmat != null:
				lmat.albedo_color = gcol
				lmat.emission = gcol

	# 4. Animate Antimeme Wall sliding open when anchored
	if visual_refs.has("antimeme_wall"):
		var aw: Dictionary = visual_refs["antimeme_wall"]
		var panel: Node3D = aw.get("panel")
		if is_instance_valid(panel):
			var target: Vector3 = aw["open_pos"] if sim.antimeme_opened else aw["closed_pos"]
			panel.position = panel.position.lerp(target, clampf(delta * 4.5, 0.0, 1.0))
		var blocker: StaticBody3D = aw.get("blocker")
		if is_instance_valid(blocker):
			blocker.collision_layer = 0 if sim.antimeme_opened else 1

	# 5. Update Displaced Boot visibility (table vs. returned on shoe rack)
	if visual_refs.has("boot_u02") and is_instance_valid(visual_refs["boot_u02"]):
		visual_refs["boot_u02"].visible = (not sim.carrying_boot) and (not sim.boot_returned)
	if visual_refs.has("returned_boot") and is_instance_valid(visual_refs["returned_boot"]):
		visual_refs["returned_boot"].visible = sim.boot_returned

	# 6. Animate East Candlestick tilt (35 deg when symmetry broken)
	if visual_refs.has("east_candlestick") and is_instance_valid(visual_refs["east_candlestick"]):
		var c_pivot: Node3D = visual_refs["east_candlestick"]
		var target_rot := deg_to_rad(35.0) if sim.symmetry_broken else 0.0
		c_pivot.rotation.z = lerpf(c_pivot.rotation.z, target_rot, clampf(delta * 6.0, 0.0, 1.0))

	# 7. Animate Causal Scale beam tilt, Telegraph blink, Seals, Strangers & Hearth flicker
	if visual_refs.has("causal_scale") and is_instance_valid(visual_refs["causal_scale"]):
		var beam: Node3D = visual_refs["causal_scale"]
		var tilt := clampf(float(sim.causal_deficit) * 0.14, 0.0, 0.45)
		beam.rotation.z = lerpf(beam.rotation.z, tilt, clampf(delta * 4.0, 0.0, 1.0))

	if visual_refs.has("telegraph_i02"):
		var tg: Dictionary = visual_refs["telegraph_i02"]
		var blank := sim.is_telegraph_blank_dots()
		var blink := 0.25 if (blank and sin(_anim_t * 14.0) < 0.0) else 2.2
		var tcol := Color("ff4444") if blank else Color("44ddff")
		var tl: OmniLight3D = tg.get("light")
		if is_instance_valid(tl):
			tl.light_color = tcol
			tl.light_energy = blink
		var tb: StandardMaterial3D = tg.get("bulb_mat")
		if tb != null:
			tb.emission = tcol
			tb.emission_energy_multiplier = blink

	if visual_refs.has("seal_1_dining") and is_instance_valid(visual_refs["seal_1_dining"]):
		visual_refs["seal_1_dining"].visible = not sim.seal_1_dining
	if visual_refs.has("seal_2_archive") and is_instance_valid(visual_refs["seal_2_archive"]):
		visual_refs["seal_2_archive"].visible = not sim.seal_2_archive

	for sid in ["stranger_w1", "stranger_w2", "stranger_e1", "stranger_e2"]:
		if visual_refs.has(sid):
			var sr: Dictionary = visual_refs[sid]
			var sroot: Node3D = sr.get("root")
			if is_instance_valid(sroot):
				sroot.visible = sid in sim.active_strangers

	var hlights: Array = visual_refs.get("hearth_lights", [])
	for i in hlights.size():
		var hl: OmniLight3D = hlights[i]
		if is_instance_valid(hl):
			hl.light_energy = 1.85 + sin(_anim_t * 7.2 + float(i) * 1.3) * 0.22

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
	# Snappy, tactile interaction durations (2.5s - 6.0s)
	var dur := 3.5
	match action_id:
		"read_notice": dur = 9.0
		"read_304_page": dur = 9.5
		"stop_hale": dur = 2.5
		"damp_and_pipe": dur = 6.5
		"anchor_302": dur = 6.5
		"pickup_boot": dur = 4.5
		"return_boot": dur = 4.5
		"board_cart": dur = 4.0
		"collect_seal_1": dur = 6.5
		"anchor_archive": dur = 6.5
		"transcribe_code": dur = 7.5
		"reanchor_wall": dur = 7.0
		"copy_telegraph": dur = 9.5
		"collect_seal_2": dur = 6.5
		"collect_tally": dur = 6.5
		"calibrate_watch": dur = 9.5
		"break_symmetry": dur = 6.5
		"sign_ledger": dur = 7.5
		"seal_gas_main": dur = 7.5
		"confirm_telegraph": dur = 9.5
		"ring_checkout": dur = 9.0
		"balance_scale": dur = 6.0
		"use_bandage": dur = 3.0
	return sim.start_action(action_id, dur, target_marker_id)

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	try_player_interact(action_id)
