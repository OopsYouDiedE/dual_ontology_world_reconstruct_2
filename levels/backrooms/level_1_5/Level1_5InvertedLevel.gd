extends "res://framework/level/AcademyLevelBase.gd"
class_name Level1_5InvertedLevel
## Backrooms Level 1.5 — "Inverted" (反转地).
## Modular scene-first architecture built on AcademyLevelBase declarative pipeline.
## All architectural geometry is authored in `level_1_5.tscn` (via modular `rooms/*.tscn`,
## `parts/*.tscn`, and editor-live `@tool` `Level1_5ProceduralMirrors3D`). This script only
## declares the level manifest, resolves the Visitor camera, applies lightweight monochrome
## styling to manifest recipe props, and tunes OpenGL Compatibility atmosphere settings.

var _visitor: CharacterBody3D
var _override_cam: Camera3D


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
				"title": "Log 1 · 散播黑暗的黑灯泡与便笺",
				"anchor_world": Vector3(-4.95, 0.85, 0.0),
				"hotspots": [
					{
						"id": "l15_hs_log1_read",
						"part_name": "u/Chaosraider98 · Log 1",
						"verb": "阅读残缺日志（Log 1）",
						"world_pos": Vector3(-4.95, 0.65, 0.0),
						"action_id": "read_log_1",
						"dialogue_id": "dlg_log_1",
					},
				],
			},
			{
				"id": "l15_log3_living",
				"title": "Log 3 · 倒悬起居室家具与失序笔记",
				"anchor_world": Vector3(4.3, 1.0, -16.8),
				"hotspots": [
					{
						"id": "l15_hs_log3_read",
						"part_name": "u/Chaosraider98 · Log 3",
						"verb": "核对跳序日志（缺失 Log 2）",
						"world_pos": Vector3(4.3, 0.85, -16.8),
						"action_id": "read_log_3",
						"dialogue_id": "dlg_log_3",
					},
				],
			},
			{
				"id": "l15_log5_comm",
				"title": "Log 5 · 语序失真通讯台",
				"anchor_world": Vector3(0.0, 1.05, -36.8),
				"hotspots": [
					{
						"id": "l15_hs_log5_listen",
						"part_name": "失真通讯终端",
						"verb": "回放断续语音（Log 5）",
						"world_pos": Vector3(0.0, 1.0, -36.8),
						"action_id": "read_log_5",
						"dialogue_id": "dlg_log_5",
					},
				],
			},
			{
				"id": "l15_log7_core_door",
				"title": "Log 7 · 深处核心门扉",
				"anchor_world": Vector3(0.0, 1.7, -56.85),
				"hotspots": [
					{
						"id": "l15_hs_log7_read",
						"part_name": "门前遗留便笺（Log 7）",
						"verb": "阅读最后的柔和劝诱",
						"world_pos": Vector3(-2.6, 0.75, -54.95),
						"action_id": "read_log_7",
						"dialogue_id": "dlg_log_7",
					},
					{
						"id": "l15_hs_core_door_resist",
						"part_name": "倒置黑门门把",
						"verb": "克制推门冲动并后退",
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
				"effect": "提示头顶黑色灯泡正在向外散播黑暗而非光亮",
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
				"effect": "触发门后柔和诱劝低语（4.5s 前摇，需保持清醒后撤）",
			},
		],
		"dialogues": [
			{
				"id": "dlg_entry_monochrome",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "四周褪成了刺眼的黑白负片。头顶纯黑的灯泡没有发光，反而在朝走廊下方倾泻浓稠的暗影——墙面本身却惨白得像在自发光。",
				"text_en": "Everything has inverted into stark monochrome. The pitch-black bulbs overhead radiate darkness downward while the walls glow pale on their own.",
			},
			{
				"id": "dlg_log_1",
				"speaker": "u/Chaosraider98 · Log 1",
				"voice_profile": "resident",
				"text_zh": "【Log 1】我掉进层级夹缝了。这里只有黑与白，灯泡是全黑的，站在灯下反而更暗。门框全倒着钉在天花板边缘——如果有人看到这条记录，别盯着黑灯看太久。",
				"text_en": "[Log 1] I slipped between levels. Everything is inverted black-and-white—the bulbs radiate darkness instead of light. Doorframes are mounted upside down against the ceiling.",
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
				"text_zh": "【Log 3】Log 2 去哪了？我明明写过。屋子开始像我家了，只是全翻了个个儿，全黑全白。天花板上的家具刚才是不是动了一下？走廊变长了，我记不清自己走了几个小时。",
				"text_en": "[Log 3] Where did Log 2 go? I swore I wrote it. The hallway looks like a real house now, only flipped upside down in monochrome. Did that furniture on the ceiling just shift?",
			},
			{
				"id": "dlg_log_5",
				"speaker": "u/Chaosraider98 · Log 5",
				"voice_profile": "resident",
				"text_zh": "【Log 5】门在尽头……不对，尽头是门我一直在走回来。语序、我的、句子拼不齐了。黑暗很暖和？不，灯是黑的，她在门后叫我的名字，声音轻得像回到家里。",
				"text_en": "[Log 5] The door at the end... no, end is door I keep walking back to. Words won't stay in order. Is the darkness warm? She is calling my name from behind the door.",
			},
			{
				"id": "dlg_log_7",
				"speaker": "u/Chaosraider98 · Log 7",
				"voice_profile": "resident",
				"text_zh": "【Log 7】别害怕了，刚才那些慌张的记录都是我太累写错的。其实这里非常安静、非常安全。你走到走廊尽头了吗？推开那扇倒置的黑门进来吧——她就在核心后面等你，来见见 Mother 吧。",
				"text_en": "[Log 7] Don't be afraid anymore—my earlier panic was just exhaustion. It is peaceful and safe here. Reach the end of the hall and open the inverted door. Come inside and meet her—meet Mother.",
			},
			{
				"id": "dlg_mother_lure",
				"speaker": "残影低语",
				"voice_profile": "resident",
				"text_zh": "“门把就在上方……伸手就能回家。不用再找出口了，她一直在门后等着拥抱你。”",
				"text_en": "'The handle is right above... reach up and come home. Stop looking for an exit; she has been waiting behind the door.'",
			},
			{
				"id": "dlg_core_door_resist",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "Log 1 到 Log 7 缺失了所有偶数编号，最后一段温柔得绝不正常。你强行移开视线，从门缝渗出的冷白反光晕中一步步退回长廊。",
				"text_en": "Every even-numbered log is missing, and the sudden calm of Log 7 feels deeply wrong. You tear your gaze from the inverted handle and step back from the cold negative halo.",
			},
		],
		"ai_routes": [
			{
				"actor_id": "chaosraider_echo",
				"actor_name": "探索者残影 (u/Chaosraider98)",
				"role": "echo",
				"waypoints": [
					{"pos": Vector3(0.0, 0.0, 0.0), "action": "在黑色灯泡暗影边缘急促记下 Log 1", "rule_tag": "Rule-Inverted-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_1"},
					{"pos": Vector3(3.2, 0.0, -15.5), "action": "仰望倒悬沙发、茶几与书架，留下一份跳序的 Log 3", "rule_tag": "Rule-Inverted-03", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_3"},
					{"pos": Vector3(0.0, 0.0, -35.8), "action": "在电台日志室通讯台前语序失真地录制 Log 5", "rule_tag": "Rule-Inverted-05", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_5"},
					{"pos": Vector3(0.0, 0.16, -54.8), "action": "受柔和低语诱惑伸手去够倒置黑门门把（需保持清醒撤离）", "rule_tag": "Rule-Inverted-07", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_mother_lure"},
				],
			},
		],
	}


func _on_level_ready() -> void:
	_tune_inverted_environment()
	_style_manifest_props_monochrome()
	_visitor = get_node_or_null("Visitor") as CharacterBody3D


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


func restore_visitor_camera() -> void:
	if is_instance_valid(_override_cam):
		_override_cam.current = false
	var cam := get_level_camera()
	if is_instance_valid(cam):
		cam.current = true


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"read_log_1":
			unlocked_flags["log_1_read"] = true
		"read_log_3":
			unlocked_flags["log_3_read"] = true
		"read_log_5":
			unlocked_flags["log_5_read"] = true
		"read_log_7":
			unlocked_flags["log_7_read"] = true
		"resist_core_door":
			unlocked_flags["resisted_mother"] = true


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
		e.background_color = Color(0.08, 0.085, 0.095)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.86, 0.88, 0.91)
		e.ambient_light_energy = 0.68
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 0.96
		e.tonemap_white = 3.5
		e.adjustment_enabled = true
		e.adjustment_brightness = 1.02
		e.adjustment_contrast = 1.18
		e.adjustment_saturation = 0.04
		e.fog_enabled = true
		e.fog_light_color = Color(0.82, 0.84, 0.88)
		e.fog_density = 0.008
		e.fog_aerial_perspective = 0.0

	var compat_fill := find_child("CompatibilityFillLight", true, false) as DirectionalLight3D
	if compat_fill != null:
		compat_fill.light_color = Color(0.94, 0.96, 1.0)
		compat_fill.light_energy = 0.36


func _style_manifest_props_monochrome() -> void:
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color(0.14, 0.145, 0.16)
	mat_dark.roughness = 0.56
	mat_dark.rim_enabled = true
	mat_dark.rim = 0.42
	mat_dark.rim_tint = 0.0

	var mat_pale := StandardMaterial3D.new()
	mat_pale.albedo_color = Color(0.88, 0.89, 0.92)
	mat_pale.roughness = 0.72
	mat_pale.emission_enabled = true
	mat_pale.emission = Color(0.42, 0.44, 0.48)
	mat_pale.emission_energy_multiplier = 0.24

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
