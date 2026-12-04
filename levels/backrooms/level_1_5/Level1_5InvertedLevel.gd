extends "res://framework/level/AcademyLevelBase.gd"
class_name Level1_5InvertedLevel
## Backrooms Level 1.5 — "Inverted" (反转地).
## Modular scene-first architecture built on AcademyLevelBase declarative pipeline.
## All architectural geometry is authored in `level_1_5.tscn` (via modular `rooms/*.tscn`,
## `parts/*.tscn`, and editor-live `@tool` `Level1_5ProceduralMirrors3D`). This script
## declares the level manifest (including Log 1/3/5/7 distorted terminals and False Window
## trap interactables), resolves the Visitor camera, synchronizes `Level1_5AssimilationController`,
## applies lightweight monochrome styling to manifest recipe props, and tunes OpenGL
## Compatibility atmosphere settings.

const InverseAudioManagerScript := preload("res://levels/backrooms/level_1_5/Level1_5InverseAudioManager.gd")

var _visitor: CharacterBody3D
var _override_cam: Camera3D
var _assimilation: Node
var _inverse_audio: Node3D


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_1_5",
		"title": "Level 1.5 · Inverted（反转地）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Modular architectural landmarks (aligned to level_1_5.tscn ArchRoot rooms)
			{"id": "l15_arch_entry_corridor", "kind": "architectural", "catalog_id": "inverted_entry_corridor", "pos": Vector3(0.0, 0.0, 0.0), "yaw": 0.0, "zone": "反转入口厅"},
			{"id": "l15_arch_living_hall", "kind": "architectural", "catalog_id": "upside_down_house_hall", "pos": Vector3(0.0, 0.0, -13.0), "yaw": 0.0, "zone": "倒悬居家厅"},
			{"id": "l15_arch_monochrome_halls", "kind": "architectural", "catalog_id": "monochrome_house_hallway", "pos": Vector3(0.0, 0.0, -26.0), "yaw": 0.0, "zone": "黑白镜像廊道"},
			{"id": "l15_arch_radio_logs", "kind": "architectural", "catalog_id": "inverted_radio_station", "pos": Vector3(0.0, 0.0, -38.0), "yaw": 0.0, "zone": "失真电台日志室"},
			{"id": "l15_arch_core_door", "kind": "architectural", "catalog_id": "inverted_core_door", "pos": Vector3(0.0, 0.0, -51.0), "yaw": 0.0, "zone": "深处核心门扉圣殿"},

			# Restrained catalog recipe props placed cleanly in modular rooms
			{"id": "l15_log1_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(-4.95, 0.56, 0.0), "yaw": 0.3, "zone": "反转入口厅"},
			{"id": "l15_log3_desk", "kind": "recipe", "catalog_id": "pedestal_desk", "pos": Vector3(4.3, 0.0, -16.8), "yaw": -0.45, "zone": "倒悬居家厅（地面观察点）"},
			{"id": "l15_log3_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(4.3, 0.78, -16.8), "yaw": 0.25, "zone": "倒悬居家厅（地面观察点）"},
			{"id": "l15_log5_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(0.35, 0.90, -36.8), "yaw": 0.15, "zone": "失真电台日志室"},
			{"id": "l15_log7_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-2.6, 0.16, -54.95), "yaw": 0.35, "params": {"width": 1.5}, "zone": "深处核心门扉圣殿"},
			{"id": "l15_log7_book", "kind": "recipe", "catalog_id": "rules_booklet", "pos": Vector3(-2.6, 0.64, -54.95), "yaw": -0.2, "zone": "深处核心门扉圣殿"},
		],
		"interactables": [
			{
				"id": "l15_log1_lamp",
				"title": "Log 1 · 入口故障中继终端与黑灯泡便笺",
				"anchor_world": Vector3(-4.95, 0.85, 0.0),
				"hotspots": [
					{
						"id": "l15_hs_log1_read",
						"part_name": "u/Chaosraider98 · Log 1 终端",
						"verb": "读取失真日志（Log 1 · 偶数缺失起点）",
						"world_pos": Vector3(-4.95, 0.65, 0.0),
						"action_id": "read_log_1",
						"dialogue_id": "dlg_log_1",
					},
				],
			},
			{
				"id": "l15_false_window_trap",
				"title": "伪窗陷阱 · 反常负片窗格",
				"anchor_world": Vector3(3.95, 1.85, -2.02),
				"hotspots": [
					{
						"id": "l15_hs_false_window_inspect",
						"part_name": "反转伪窗（False Window）",
						"verb": "观察窗内异常反光与低语（远离勿触）",
						"world_pos": Vector3(3.95, 1.75, -1.85),
						"action_id": "inspect_false_window",
						"dialogue_id": "dlg_false_window_trap",
					},
				],
			},
			{
				"id": "l15_log3_living",
				"title": "Log 3 · 倒悬起居室家具与跳序终端",
				"anchor_world": Vector3(4.3, 1.0, -16.8),
				"hotspots": [
					{
						"id": "l15_hs_log3_read",
						"part_name": "u/Chaosraider98 · Log 3 终端",
						"verb": "核对跳序日志（缺失 Log 2）",
						"world_pos": Vector3(4.3, 0.85, -16.8),
						"action_id": "read_log_3",
						"dialogue_id": "dlg_log_3",
					},
				],
			},
			{
				"id": "l15_log5_comm",
				"title": "Log 5 · 失真无线电中继与 CRT 通讯台",
				"anchor_world": Vector3(0.0, 1.05, -36.8),
				"hotspots": [
					{
						"id": "l15_hs_log5_listen",
						"part_name": "故障 CRT 无线电中继台",
						"verb": "调频回放断续语音（Log 5 · 缺失 Log 4）",
						"world_pos": Vector3(0.0, 1.0, -36.8),
						"action_id": "read_log_5",
						"dialogue_id": "dlg_log_5",
					},
				],
			},
			{
				"id": "l15_log7_core_door",
				"title": "Log 7 · 核心圣所同化终端与倒置黑门",
				"anchor_world": Vector3(0.0, 1.7, -56.85),
				"hotspots": [
					{
						"id": "l15_hs_log7_read",
						"part_name": "圣所祭坛终端与便笺（Log 7）",
						"verb": "读取最后的柔和劝诱（缺失 Log 6）",
						"world_pos": Vector3(-2.6, 0.75, -54.95),
						"action_id": "read_log_7",
						"dialogue_id": "dlg_log_7",
					},
					{
						"id": "l15_hs_core_door_resist",
						"part_name": "倒置黑门门把",
						"verb": "克制推门冲动并抵抗精神同化",
						"world_pos": Vector3(0.0, 2.2, -57.15),
						"action_id": "resist_core_door",
						"unlock_when": "log_7_read",
						"dialogue_id": "dlg_core_door_resist",
					},
				],
			},
		],
		"triggers": [
			{
				"id": "trg_l15_entry",
				"how": "进入反转入口厅自动触发",
				"source_id": "l15_arch_entry_corridor",
				"condition": "首次踏入黑白负片空间",
				"dialogue_id": "dlg_entry_monochrome",
				"effect": "提示头顶黑色灯泡正在向外散播黑暗而非光亮，并启动阶段 1 信号干扰",
			},
			{
				"id": "trg_l15_false_window",
				"how": "靠近走廊或圣所伪窗距离触发",
				"source_id": "l15_arch_entry_corridor",
				"condition": "距离伪窗（False Window）小于 4.0m",
				"dialogue_id": "dlg_false_window_trap",
				"effect": "触发射频干扰尖峰与反向衰减低语静音悖论提示",
			},
			{
				"id": "trg_l15_gravity_vertigo",
				"how": "跨入倒悬居家厅视野触发",
				"source_id": "l15_arch_living_hall",
				"condition": "抬头目视天花板倒置沙发、茶几与书架",
				"dialogue_id": "dlg_living_vertigo",
				"effect": "强化上下颠倒的重力错位眩晕提示",
			},
			{
				"id": "trg_l15_mother_whisper",
				"how": "逼近深处核心门扉距离触发",
				"source_id": "l15_arch_core_door",
				"condition": "距离核心黑门小于 4.5m",
				"dialogue_id": "dlg_mother_lure",
				"effect": "触发阶段 3 精神同化漂移与门后柔和诱劝低语（4.5s 前摇，需保持清醒后撤）",
			},
		],
		"dialogues": [
			{
				"id": "dlg_entry_monochrome",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "四周褪成了刺眼的黑白负片。头顶纯黑的灯泡没有发光，反而在朝走廊下方倾泻浓稠的暗影——墙面本身却惨白得像在自发光，空气里弥漫着高频射频嘶鸣。",
				"text_en": "Everything has inverted into stark monochrome. The pitch-black bulbs overhead radiate darkness downward while the walls glow pale on their own, accompanied by high-frequency RF static.",
			},
			{
				"id": "dlg_false_window_trap",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "这扇嵌在实墙里的伪窗透出违背透视的负片反光。在远处时你分明听见窗框里传出“别走、留下来”的低语，可当你真正走近，声音却像被切断电源般骤然归零——绝不能伸手触碰。",
				"text_en": "The false window set into solid masonry glows with an impossible negative horizon. From afar it whispered 'stay', yet the instant you step close it drops to dead silence—do not touch it.",
			},
			{
				"id": "dlg_log_1",
				"speaker": "u/Chaosraider98 · Log 1",
				"voice_profile": "resident",
				"text_zh": "【Log 1】我掉进层级夹缝了。这里只有黑与白，灯泡是全黑的，站在灯下反而更暗。墙上嵌着几扇根本不该通向户外的伪窗——如果有人看到这条记录，别盯着黑灯和伪窗看太久。",
				"text_en": "[Log 1] I slipped between levels. Everything is inverted black-and-white—the bulbs radiate darkness instead of light. False windows are embedded in solid walls—do not stare at them.",
			},
			{
				"id": "dlg_living_vertigo",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "整间住宅起居室完好无损地倒悬在头顶天花板上：沙发、茶几、书架与落地灯全部脚朝上紧贴顶面，而吊灯竟倒立生长在脚下地板正中。",
				"text_en": "An entire domestic living room hangs upside down from the ceiling—sofa, coffee table, bookshelf, and floor lamp bolted overhead while a chandelier grows upward from the floor.",
			},
			{
				"id": "dlg_log_3",
				"speaker": "u/Chaosraider98 · Log 3",
				"voice_profile": "resident",
				"text_zh": "【Log 3】Log 2 去哪了？我明明写过。屋子开始像我家了，只是全翻了个个儿，全黑全白。远处的低语在叫我留下来，可我走过去找声源时，那里什么声音都没有。",
				"text_en": "[Log 3] Where did Log 2 go? I swore I wrote it. The hallway looks like a real house now, only flipped upside down in monochrome. Distant whispers beg me to stay, yet go completely silent when I approach.",
			},
			{
				"id": "dlg_log_5",
				"speaker": "u/Chaosraider98 · Log 5",
				"voice_profile": "resident",
				"text_zh": "【Log 5】门在尽头……不对，尽头是门我一直在走回来。Log 4 也被雪花噪点吞掉了。语序、我的、句子拼不齐了。黑暗很暖和？不，灯是黑的，她在门后叫我的名字，声音轻得像回到家里。",
				"text_en": "[Log 5] The door at the end... no, end is door I keep walking back to. Log 4 vanished into RF static. Words won't stay in order. Is the darkness warm? She is calling my name from behind the door.",
			},
			{
				"id": "dlg_log_7",
				"speaker": "u/Chaosraider98 · Log 7",
				"voice_profile": "resident",
				"text_zh": "【Log 7】别害怕了，刚才那些慌张的记录都是我太累写错的。其实这里非常安静、非常安全。门后很温暖……进来吧……告诉其他人也进来，来见见 Mother 吧。",
				"text_en": "[Log 7] Don't be afraid anymore—my earlier panic was just exhaustion. It is warm behind the door... come inside... tell the others to come in and meet Mother.",
			},
			{
				"id": "dlg_mother_lure",
				"speaker": "残影低语",
				"voice_profile": "resident",
				"text_zh": "“门后很温暖……进来吧……告诉其他人也进来。不用再找出口了，她一直在门后等着拥抱你。”",
				"text_en": "'It is warm behind the door... come inside... tell the others to come in. Stop looking for an exit; she has been waiting.'",
			},
			{
				"id": "dlg_core_door_resist",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "Log 1 到 Log 7 缺失了所有偶数编号，最后一段温柔得绝不正常。你强行压下脑海里翻涌的同化念头，从门缝渗出的冷白反光晕中一步步退回长廊。",
				"text_en": "Every even-numbered log is missing, and the sudden calm of Log 7 feels deeply wrong. You resist the creeping assimilation drift and step back from the cold negative halo.",
			},
		],
		"ai_routes": [
			{
				"actor_id": "chaosraider_echo",
				"actor_name": "探索者残影 (u/Chaosraider98)",
				"role": "echo",
				"waypoints": [
					{"pos": Vector3(0.0, 0.0, 0.0), "action": "在黑色灯泡暗影与伪窗边缘急促记下 Log 1", "rule_tag": "Rule-Inverted-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_1"},
					{"pos": Vector3(3.2, 0.0, -15.5), "action": "仰望倒悬沙发、茶几与书架，留下一份跳序的 Log 3", "rule_tag": "Rule-Inverted-03", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_3"},
					{"pos": Vector3(0.0, 0.0, -35.8), "action": "在电台日志室 CRT 通讯台前语序失真地录制 Log 5", "rule_tag": "Rule-Inverted-05", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_5"},
					{"pos": Vector3(0.0, 0.16, -54.8), "action": "受柔和低语同化诱惑伸手去够倒置黑门门把（需保持清醒撤离）", "rule_tag": "Rule-Inverted-07", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_mother_lure"},
				],
			},
		],
	}


func _on_level_ready() -> void:
	_tune_inverted_environment()
	_style_manifest_props_monochrome()
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	_assimilation = get_node_or_null("AssimilationController")
	_setup_inverse_audio_manager()


func get_level_camera() -> Camera3D:
	if is_instance_valid(_override_cam) and _override_cam.current:
		return _override_cam
	var visitor := _resolve_visitor()
	if visitor != null:
		if "camera" in visitor and visitor.camera is Camera3D and is_instance_valid(visitor.camera):
			return visitor.camera as Camera3D
		var child_cam := visitor.find_child("Camera3D", true, false) as Camera3D
		if child_cam != null:
			return child_cam
		for child in visitor.get_children():
			if child is Camera3D:
				return child as Camera3D
	return get_viewport().get_camera_3d()


func get_player_position() -> Vector3:
	var visitor := _resolve_visitor()
	if visitor != null:
		return visitor.global_position
	var cam := get_level_camera()
	return cam.global_position if is_instance_valid(cam) else Vector3.ZERO


func set_camera_view(from_pos: Vector3, target_pos: Vector3, roll_deg := 0.0, fov_deg := 68.0) -> void:
	if not is_instance_valid(_override_cam):
		_override_cam = Camera3D.new()
		_override_cam.name = "Level1_5PreviewCamera"
		_override_cam.near = 0.08
		_override_cam.far = 160.0
		add_child(_override_cam)
	_override_cam.fov = fov_deg
	_override_cam.look_at_from_position(from_pos, target_pos, Vector3.UP)
	if absf(roll_deg) > 0.01:
		_override_cam.rotate_object_local(Vector3.FORWARD, deg_to_rad(roll_deg))
	_override_cam.current = true
	if is_instance_valid(_assimilation) and _assimilation.has_method("set_observer_override"):
		_assimilation.call("set_observer_override", from_pos)
	if is_instance_valid(_inverse_audio) and _inverse_audio.has_method("set_observer_override"):
		_inverse_audio.call("set_observer_override", from_pos)


func restore_visitor_camera() -> void:
	if is_instance_valid(_override_cam):
		_override_cam.current = false
	var cam := get_level_camera()
	if is_instance_valid(cam):
		cam.current = true
	if is_instance_valid(_assimilation) and _assimilation.has_method("clear_observer_override"):
		_assimilation.call("clear_observer_override")
	if is_instance_valid(_inverse_audio) and _inverse_audio.has_method("clear_observer_override"):
		_inverse_audio.call("clear_observer_override")


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"read_log_1":
			unlocked_flags["log_1_read"] = true
			_pulse_assimilation_interference(0.45)
		"inspect_false_window":
			unlocked_flags["inspected_false_window"] = true
			_pulse_assimilation_interference(0.75)
		"read_log_3":
			unlocked_flags["log_3_read"] = true
			_pulse_assimilation_interference(0.55)
		"read_log_5":
			unlocked_flags["log_5_read"] = true
			_pulse_assimilation_interference(0.70)
		"read_log_7":
			unlocked_flags["log_7_read"] = true
			_pulse_assimilation_interference(0.85)
		"resist_core_door":
			unlocked_flags["resisted_mother"] = true
			_pulse_assimilation_interference(0.35)


func _pulse_assimilation_interference(strength: float) -> void:
	if is_instance_valid(_assimilation) and _assimilation.has_method("trigger_interference_spike"):
		_assimilation.call("trigger_interference_spike", strength)


func _resolve_visitor() -> CharacterBody3D:
	if is_instance_valid(_visitor):
		return _visitor
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	return _visitor


func _tune_inverted_environment() -> void:
	if RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		var vp := get_viewport()
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024

	var world_env := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var e := world_env.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.05, 0.055, 0.065)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.62, 0.66, 0.72)
		e.ambient_light_energy = 0.34
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 0.94
		e.tonemap_white = 3.2
		e.adjustment_enabled = true
		e.adjustment_brightness = 0.98
		e.adjustment_contrast = 1.12
		e.adjustment_saturation = 0.02
		e.fog_enabled = true
		e.fog_light_color = Color(0.68, 0.73, 0.80)
		e.fog_density = 0.015
		e.fog_aerial_perspective = 0.0

	var compat_fill := find_child("InvertedColdFillLight", true, false) as DirectionalLight3D
	if compat_fill == null:
		compat_fill = find_child("CompatibilityFillLight", true, false) as DirectionalLight3D
	if compat_fill != null:
		compat_fill.light_color = Color(0.84, 0.89, 0.96)
		compat_fill.light_energy = 0.14


func _style_manifest_props_monochrome() -> void:
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.14, 0.145, 0.16)
	mat_dark.roughness = 0.56
	mat_dark.rim_enabled = true
	mat_dark.rim = 0.42
	mat_dark.rim_tint = 0.0

	var mat_pale := StandardMaterial3D.new()
	mat_pale.albedo_color = Color(0.76, 0.79, 0.83)
	mat_pale.roughness = 0.72
	mat_pale.emission_enabled = true
	mat_pale.emission = Color(0.42, 0.44, 0.48)
	mat_pale.emission_energy_multiplier = 0.06

	var pale_ids := ["l15_log1_papers", "l15_log3_papers", "l15_log5_papers", "l15_log7_book"]
	for oid in spawned_objects:
		var node: Node3D = spawned_objects[oid]
		if not is_instance_valid(node):
			continue
		var mat := mat_pale if (oid in pale_ids) else mat_dark
		_apply_monochrome_recursive(node, mat)


func _apply_monochrome_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_apply_monochrome_recursive(child, mat)

func get_inverse_audio_manager() -> Node3D:
	return _inverse_audio


func _setup_inverse_audio_manager() -> void:
	var existing := get_node_or_null("InverseAudioManager") as Node3D
	if existing != null:
		_inverse_audio = existing
		return
	var mgr := InverseAudioManagerScript.new() as Node3D
	mgr.name = "InverseAudioManager"
	mgr.set("max_concurrent_voices", 3)
	mgr.set("master_gain_ceiling_db", -12.0)
	add_child(mgr)
	if mgr.has_method("register_default_level_sources"):
		mgr.call("register_default_level_sources")
	_inverse_audio = mgr
