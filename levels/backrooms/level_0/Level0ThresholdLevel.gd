extends "res://framework/level/AcademyLevelBase.gd"
class_name Level0ThresholdLevel
## Backrooms Level 0 — "Threshold" (阈值 / 黄色大厅)
## Modular scene-first architecture built on AcademyLevelBase declarative pipeline.
## All architectural geometry is authored in `level_0.tscn` (via modular `rooms/*.tscn`,
## `parts/*.tscn`, and editor-live `@tool` `Level0ProceduralWing3D`). This script only
## declares the level manifest, resolves the Visitor camera, and runs lightweight
## runtime atmosphere effects (subtle fluorescent flicker & environment tuning).

var _visitor: CharacterBody3D
var _override_cam: Camera3D
var _flicker_lights: Array[Dictionary] = []
var _flicker_time := 0.0

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_0",
		"title": "Level 0 · Threshold（阈值）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			{
				"id": "l0_arch_shell",
				"kind": "architectural",
				"catalog_id": "threshold_maze_shell",
				"pos": Vector3(0.0, 0.0, -16.0),
				"yaw": 0.0,
				"material_preset": "",
				"zone": "黄色大厅模块化主区",
			},
			{
				"id": "l0_hall_bench",
				"kind": "recipe",
				"catalog_id": "bench",
				"pos": Vector3(-3.6, 0.0, -1.6),
				"yaw": 0.14,
				"params": {"width": 1.9},
				"material_preset": "oak_aged",
				"zone": "主大厅门厅区",
			},
			{
				"id": "l0_hall_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(4.2, 0.0, 3.6),
				"yaw": -0.35,
				"material_preset": "oak_aged",
				"zone": "主大厅东南角",
			},
			{
				"id": "l0_archway_lamp",
				"kind": "recipe",
				"catalog_id": "floor_lamp",
				"pos": Vector3(-3.6, 0.0, -13.6),
				"yaw": 0.0,
				"material_preset": "brass_antique",
				"zone": "拱门变体大厅",
			},
			{
				"id": "l0_corridor_desk",
				"kind": "recipe",
				"catalog_id": "reception_desk",
				"pos": Vector3(-4.2, 0.0, -19.2),
				"yaw": PI * 0.5,
				"params": {"width": 1.6},
				"material_preset": "walnut_varnish",
				"zone": "柱网迷宫西侧",
			},
			{
				"id": "l0_corridor_papers",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(-4.1, 1.06, -19.0),
				"yaw": 0.4,
				"material_preset": "linen_cream",
				"zone": "柱网迷宫西侧",
			},
			{
				"id": "l0_blackout_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(-9.2, 0.0, -18.2),
				"yaw": 0.28,
				"material_preset": "oak_aged",
				"zone": "断电积水区边缘",
			},
			{
				"id": "l0_manila_lamp",
				"kind": "recipe",
				"catalog_id": "banker_lamp",
				"pos": Vector3(10.0, 0.78, -22.5),
				"yaw": -0.4,
				"params": {"light_energy": 1.3},
				"material_preset": "brass_antique",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_papers",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(9.2, 0.78, -22.3),
				"yaw": 0.25,
				"material_preset": "linen_cream",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_booklet",
				"kind": "recipe",
				"catalog_id": "rules_booklet",
				"pos": Vector3(9.65, 0.78, -22.25),
				"yaw": -0.15,
				"material_preset": "leather_oxblood",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_shelf",
				"kind": "recipe",
				"catalog_id": "bookshelf",
				"pos": Vector3(12.2, 0.0, -21.2),
				"yaw": -PI * 0.5,
				"params": {"width": 1.8, "bays": 2, "shelves": 4},
				"material_preset": "oak_aged",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_red_fringe_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(-2.6, 0.0, -29.6),
				"yaw": 0.42,
				"material_preset": "oak_aged",
				"zone": "红房边缘通道",
			},
		],
		"interactables": [
			{
				"id": "l0_damp_carpet",
				"title": "潮湿霉斑地毯",
				"title_en": "Damp Mildew Carpet",
				"anchor_world": Vector3(1.6, 0.25, -2.4),
				"hotspots": [
					{
						"id": "l0_carpet_sample",
						"part_name": "深色水渍区",
						"part_name_en": "Dark Water Stain",
						"verb": "俯身取样检测潮湿液体",
						"verb_en": "Sample damp carpet fluid",
						"world_pos": Vector3(1.6, 0.12, -2.4),
						"action_id": "sample_damp_carpet",
						"dialogue_id": "dlg_l0_carpet_sample",
					},
				],
			},
			{
				"id": "l0_ballast_panel",
				"title": "荧光灯配电箱",
				"title_en": "Fluorescent Ballast Panel",
				"anchor_world": Vector3(-5.75, 1.42, -2.8),
				"hotspots": [
					{
						"id": "l0_ballast_inspect",
						"part_name": "过热镇流器",
						"part_name_en": "Overheated Ballast",
						"verb": "检查高频嗡鸣电路",
						"verb_en": "Inspect buzzing ballast",
						"world_pos": Vector3(-5.75, 1.42, -2.8),
						"action_id": "inspect_ballast",
						"dialogue_id": "dlg_l0_ballast_hum",
					},
					{
						"id": "l0_ballast_toggle",
						"part_name": "老旧拉闸开关",
						"part_name_en": "Breaker Switch",
						"verb": "尝试切断走廊荧光灯",
						"verb_en": "Attempt to cut corridor lights",
						"world_pos": Vector3(-5.75, 1.22, -2.8),
						"action_id": "toggle_ballast_breaker",
						"unlock_when": "ballast_inspected",
						"dialogue_id": "dlg_l0_ballast_fail",
					},
				],
			},
			{
				"id": "l0_dead_radio",
				"title": "失真无线电与指南针",
				"title_en": "Distorted Radio & Compass",
				"anchor_world": Vector3(-4.2, 1.18, -19.2),
				"hotspots": [
					{
						"id": "l0_radio_listen",
						"part_name": "短波对讲机",
						"part_name_en": "Shortwave Radio",
						"verb": "调频监听杂音回声",
						"verb_en": "Tune static frequency",
						"world_pos": Vector3(-4.15, 1.15, -19.35),
						"action_id": "listen_dead_radio",
						"dialogue_id": "dlg_l0_radio_echo",
					},
					{
						"id": "l0_compass_check",
						"part_name": "磁针指南针",
						"part_name_en": "Magnetic Compass",
						"verb": "核对磁场方位",
						"verb_en": "Check compass bearing",
						"world_pos": Vector3(-4.15, 1.12, -18.95),
						"action_id": "check_dead_compass",
						"dialogue_id": "dlg_l0_compass_spin",
					},
				],
			},
			{
				"id": "l0_manila_note",
				"title": "马尼拉房间留信与裂缝",
				"title_en": "Manila Room Notes & Wall Crack",
				"anchor_world": Vector3(9.5, 0.95, -22.35),
				"hotspots": [
					{
						"id": "l0_manila_read_letter",
						"part_name": "幸存者手写留信",
						"part_name_en": "Survivor Handwritten Note",
						"verb": "阅读关于马尼拉房间的记录",
						"verb_en": "Read survivor note",
						"world_pos": Vector3(9.35, 0.85, -22.35),
						"action_id": "read_manila_note",
						"dialogue_id": "dlg_l0_manila_letter",
					},
					{
						"id": "l0_manila_wall_crack",
						"part_name": "壁纸剥落裂缝",
						"part_name_en": "Peeling Wallpaper Crack",
						"verb": "贴近观察裸露灰墙缝隙",
						"verb_en": "Inspect peeling wall seam",
						"world_pos": Vector3(12.5, 1.35, -25.0),
						"action_id": "inspect_wall_crack",
						"unlock_when": "manila_note_read",
						"dialogue_id": "dlg_l0_wall_crack",
					},
				],
			},
			{
				"id": "l0_red_fringe_warn",
				"title": "红光通道边缘标记",
				"title_en": "Red Fringe Warning Boundary",
				"anchor_world": Vector3(0.0, 1.2, -30.5),
				"hotspots": [
					{
						"id": "l0_red_edge_observe",
						"part_name": "猩红反光墙角",
						"part_name_en": "Crimson Glare Corner",
						"verb": "停步观察深处红光（勿贸然踏入）",
						"verb_en": "Observe red corridor from edge",
						"world_pos": Vector3(0.0, 1.2, -30.5),
						"action_id": "observe_red_fringe",
						"dialogue_id": "dlg_l0_red_warning",
					},
				],
			},
		],
		"triggers": [
			{
				"id": "trg_l0_entry_hum",
				"how": "进入主大厅自动触发",
				"source_id": "l0_entry_threshold",
				"condition": "首次进入黄色大厅",
				"dialogue_id": "dlg_l0_entry_hum",
				"effect": "建立 60Hz 荧光灯嗡鸣压迫感与隔离效应基调",
			},
			{
				"id": "trg_l0_non_euclidean_loop",
				"how": "错位柱网折返触发",
				"source_id": "l0_center_pillars",
				"condition": "沿直线穿过拱门厅与柱网迷宫并回头",
				"dialogue_id": "dlg_l0_loop_disorient",
				"effect": "提示空间非欧几里得错位：回头即迷失原路",
			},
			{
				"id": "trg_l0_isolation_radio",
				"how": "靠近柱网西侧登记台触发",
				"source_id": "l0_corridor_desk",
				"condition": "接近失真无线电 2.5m 内",
				"dialogue_id": "dlg_l0_radio_echo",
				"effect": "短波对讲机回放延迟三秒的自身脚步回声",
			},
			{
				"id": "trg_l0_ballast_flicker",
				"how": "操作配电箱拉闸触发",
				"source_id": "l0_ballast_panel",
				"condition": "尝试切断走廊荧光灯电源",
				"dialogue_id": "dlg_l0_ballast_fail",
				"effect": "闸刀弹回，整段走廊荧光灯高频频闪 4 秒",
			},
			{
				"id": "trg_l0_manila_sanctuary",
				"how": "跨入马尼拉房间门洞触发",
				"source_id": "l0_manila_doorway",
				"condition": "进入东侧马尼拉纸墙隔间",
				"dialogue_id": "dlg_l0_manila_enter",
				"effect": "外界刺耳嗡鸣衰减，发现幸存者留下的记录桌面",
			},
			{
				"id": "trg_l0_red_rooms_edge",
				"how": "逼近北侧红光通道触发",
				"source_id": "l0_red_fringe_zone",
				"condition": "跨过木箱阻隔逼近红光区",
				"dialogue_id": "dlg_l0_red_warning",
				"effect": "空气骤热且嗡鸣变调，警示不可深入 Red Rooms 边缘",
			},
		],
		"dialogues": [
			{
				"id": "dlg_l0_entry_hum",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "泛黄的暗纹壁纸一路延伸到视野尽头。头顶的荧光灯以最大功率持续嗡鸣，脚下地毯踩上去湿冷发黏。",
				"text_en": "Mono-yellow patterned wallpaper stretches out of sight. Fluorescent tubes hum at full buzz overhead while damp carpet squelches underfoot.",
			},
			{
				"id": "dlg_l0_carpet_sample",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "指尖按进深色水渍，渗出的液体冰凉浑浊，带着陈旧霉味——既不是纯水，也不像任何常见清洁剂，绝对不能饮用。",
				"text_en": "Pressing into the dark stain yields cold, murky liquid reeking of old mildew—neither clean water nor solvent. Do not drink it.",
			},
			{
				"id": "dlg_l0_ballast_hum",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "铁皮配电箱烫得惊人，里面的镇流器正剧烈震颤，却找不到任何通往外部主干线的进线缆。",
				"text_en": "The sheet-metal box radiates dry heat as its ballast shudders violently, yet no incoming main cable connects it to any outside grid.",
			},
			{
				"id": "dlg_l0_ballast_fail",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "拉下闸刀的瞬间，头顶灯管剧烈闪烁了两下，随即又自己亮回满功率——这里的照明压根不受开关控制。",
				"text_en": "The moment the breaker drops, overhead tubes strobe twice and snap right back to full brightness—these lights ignore the switch.",
			},
			{
				"id": "dlg_l0_radio_echo",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "无线电里只有刺耳的白噪，夹杂着三秒前我自己踩在湿毯上的脚步回声。隔离效应下，这里收不到任何他人的信号。",
				"text_en": "Only harsh static fills the receiver, folding back my own footsteps from three seconds ago. Under the isolation effect, no one else comes through.",
			},
			{
				"id": "dlg_l0_compass_spin",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "指南针磁针缓慢而无规律地打转，每跨过一道拱门隔墙，所谓的“北方”就会偏折九十度。",
				"text_en": "The compass needle drifts in aimless circles; every archway partition I pass shifts 'north' by another ninety degrees.",
			},
			{
				"id": "dlg_l0_loop_disorient",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "明明一直沿直线往前走，回头看去，身后那道半隔墙与旧长椅的摆位却和五分钟前完全不同。",
				"text_en": "I walked in a dead straight line, yet glancing back reveals the partition and bench arranged nothing like five minutes ago.",
			},
			{
				"id": "dlg_l0_manila_enter",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "墙面忽然变成了干燥的牛皮纸色，刺耳的荧光灯嗡鸣退到门外。这大概就是传闻中偶发出现的马尼拉房间。",
				"text_en": "The walls abruptly turn dry manila-folder tan and the harsh fluorescent buzz recedes outside. This must be the elusive Manila Room.",
			},
			{
				"id": "dlg_l0_manila_letter",
				"speaker": "前人留信",
				"voice_profile": "resident",
				"text_zh": "“如果你读到这页纸，先坐下来平复呼吸。不要相信直线，不要试图寻找同伴的呼喊，更不要走进北侧泛红的走廊。保持冷静，留意墙角剥落的缝隙。”",
				"text_en": "'If you read this sheet, sit down and steady your breath. Trust no straight line, chase no distant voice, and never enter the crimson corridor to the north. Stay calm and watch the peeling seams.'",
			},
			{
				"id": "dlg_l0_wall_crack",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "马尼拉纸壁纸在墙角卷边剥落，露出后面毫无接缝的灰冷混凝土，缝隙里透出一丝干燥的微风，仿佛通往另一层空间。",
				"text_en": "Manila wallpaper curls away at the corner, exposing seamless cold concrete and a faint dry draft that hints at a boundary beyond.",
			},
			{
				"id": "dlg_l0_red_warning",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "走廊尽头的黄壁纸被不自然的猩红光线浸染，荧光灯的嗡鸣变得低沉扭曲。直觉在疯狂拉响警报——绝对不能再往前踏出一步。",
				"text_en": "Unnatural crimson light bleeds across the yellow wallpaper ahead while the hum warps into a low drone. Every instinct screams to stop right here.",
			},
			{
				"id": "dlg_l0_red_mistake",
				"speaker": "失联勘测员残影",
				"voice_profile": "resident",
				"text_zh": "“那边好像有不一样的红光……是不是出口的应急指示灯？我过去看一眼……”",
				"text_en": "'There's a different red glow down there... could it be an emergency exit sign? Let me step closer and check...'",
			},
		],
		"ai_routes": [
			{
				"actor_id": "wanderer_echo",
				"actor_name": "失联勘测员残影 (Echo)",
				"role": "echo_guide",
				"waypoints": [
					{
						"pos": Vector3(0.0, 0.0, 0.5),
						"action": "在黄色主大厅起点停步张望并记录门洞方向",
						"rule_tag": "L0-ORIENT",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_l0_entry_hum",
					},
					{
						"pos": Vector3(0.0, 0.0, -11.0),
						"action": "穿过拱门变体大厅并反复核对指南针偏折",
						"rule_tag": "L0-ISOLATION",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_l0_compass_spin",
					},
					{
						"pos": Vector3(0.0, 0.0, -30.5),
						"action": "被北侧红光误导，准备越过阻隔箱步入红房边缘（需及时止步）",
						"rule_tag": "L0-RED-EDGE",
						"is_rule_mistake": true,
						"foreshadow_sec": 4.5,
						"dialogue_id": "dlg_l0_red_mistake",
					},
					{
						"pos": Vector3(8.5, 0.0, -22.0),
						"action": "折返并躲入东侧马尼拉房间写下留信",
						"rule_tag": "L0-MANILA",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_l0_manila_letter",
					},
				],
			},
		],
	}

func _on_level_ready() -> void:
	_tune_backrooms_environment()
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	_register_scene_flicker_lights()

func _process(delta: float) -> void:
	if _flicker_lights.is_empty():
		return
	_flicker_time += delta
	for entry in _flicker_lights:
		var light: Light3D = entry.light
		if not is_instance_valid(light):
			continue
		var base_e: float = entry.base_energy
		var phase: float = entry.phase
		var speed: float = entry.speed
		var wave := sin(_flicker_time * speed + phase) * sin(_flicker_time * (speed * 2.37) + phase * 1.7)
		var factor := 0.58 if wave > 0.78 else (0.86 if wave < -0.72 else 1.0)
		light.light_energy = base_e * factor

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

func set_camera_view(eye: Vector3, target: Vector3, fov_deg := 68.0) -> void:
	if not is_instance_valid(_override_cam):
		_override_cam = Camera3D.new()
		_override_cam.name = "Level0PreviewCamera"
		_override_cam.near = 0.08
		_override_cam.far = 110.0
		add_child(_override_cam)
	_override_cam.fov = fov_deg
	_override_cam.look_at_from_position(eye, target, Vector3.UP)
	_override_cam.current = true

func restore_visitor_camera() -> void:
	if is_instance_valid(_override_cam):
		_override_cam.current = false
	var cam := get_level_camera()
	if is_instance_valid(cam):
		cam.current = true

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"inspect_ballast":
			unlocked_flags["ballast_inspected"] = true
		"read_manila_note":
			unlocked_flags["manila_note_read"] = true
		"toggle_ballast_breaker":
			_flicker_time += 1.7

func _resolve_visitor() -> CharacterBody3D:
	if is_instance_valid(_visitor):
		return _visitor
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	return _visitor

func _register_scene_flicker_lights() -> void:
	_flicker_lights.clear()
	var arch_root := get_node_or_null("ArchRoot")
	if arch_root == null:
		return
	var idx := 0
	for n in arch_root.find_children("*", "OmniLight3D", true, false):
		var light := n as OmniLight3D
		if light == null or light.light_energy <= 0.05:
			continue
		if idx % 3 == 0:
			_flicker_lights.append({
				"light": light,
				"base_energy": light.light_energy,
				"phase": float(idx) * 1.37,
				"speed": 6.5 + float(idx % 5) * 1.4,
			})
		idx += 1

func _tune_backrooms_environment() -> void:
	if RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		var vp := get_viewport()
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024

	var we := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null and we.environment != null:
		var e := we.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("2a2513")
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("d8c47a")
		e.ambient_light_energy = 0.42
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 1.02
		e.tonemap_white = 4.0
		e.adjustment_enabled = true
		e.adjustment_contrast = 1.08
		e.adjustment_saturation = 1.04
		e.fog_enabled = true
		e.fog_light_color = Color("c9b86c")
		e.fog_density = 0.012
		e.fog_aerial_perspective = 0.0
		e.glow_enabled = true
		e.glow_intensity = 0.45
		e.glow_strength = 0.85
		e.glow_bloom = 0.10
		e.glow_hdr_threshold = 1.05
