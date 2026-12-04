extends "res://framework/level/AcademyLevelBase.gd"
class_name Level0ThresholdLevel
## Backrooms Level 0 — "Threshold" (阈值 / 黄色大厅)
## Built strictly on AcademyLevelBase declarative pipeline.
## Features:
##   - Mono-yellow damp wallpaper maze with offset partitions, pillar grid & dead-ends
##   - Damp mildew-ridden carpet with water stains & specular puddles (procedural shaders)
##   - Drop-ceiling tile grid with inconsistently placed flickering fluorescent panels
##   - Non-Euclidean "Stairway to Nowhere" split-level platform
##   - Isolated Manila Room with survivor notes, peeling wallpaper crack & warm lighting
##   - Red Rooms threshold fringe corridor (psychological hazard warning boundary)

var _cam: Camera3D
var _flicker_lights: Array[Dictionary] = []
var _flicker_time := 0.0
var _arch_root: Node3D
var _ceiling_root: Node3D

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
				"pos": Vector3(0.0, 0.0, -5.0),
				"yaw": 0.0,
				"material_preset": "",
				"zone": "黄色大厅主体",
			},
			{
				"id": "l0_hall_bench",
				"kind": "recipe",
				"catalog_id": "bench",
				"pos": Vector3(-1.8, 0.0, -0.8),
				"yaw": 0.14,
				"params": {"width": 1.9},
				"material_preset": "oak_aged",
				"zone": "主大厅柱网区",
			},
			{
				"id": "l0_hall_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(4.6, 0.0, 1.8),
				"yaw": -0.35,
				"material_preset": "oak_aged",
				"zone": "主大厅东侧隔断",
			},
			{
				"id": "l0_corridor_desk",
				"kind": "recipe",
				"catalog_id": "reception_desk",
				"pos": Vector3(-10.8, 0.0, -4.2),
				"yaw": PI * 0.5,
				"params": {"width": 1.6},
				"material_preset": "walnut_varnish",
				"zone": "西侧错位走廊",
			},
			{
				"id": "l0_corridor_papers",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(-10.7, 1.06, -4.0),
				"yaw": 0.4,
				"material_preset": "linen_cream",
				"zone": "西侧错位走廊",
			},
			{
				"id": "l0_stair_lamp",
				"kind": "recipe",
				"catalog_id": "floor_lamp",
				"pos": Vector3(-3.6, 0.0, -9.8),
				"yaw": 0.0,
				"material_preset": "brass_antique",
				"zone": "盲梯错层平台",
			},
			{
				"id": "l0_manila_desk",
				"kind": "recipe",
				"catalog_id": "pedestal_desk",
				"pos": Vector3(8.2, 0.0, -16.8),
				"yaw": -0.12,
				"material_preset": "walnut_varnish",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_chair",
				"kind": "recipe",
				"catalog_id": "high_back_chair",
				"pos": Vector3(8.2, 0.0, -15.6),
				"yaw": PI - 0.18,
				"material_preset": "walnut_varnish",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_lamp",
				"kind": "recipe",
				"catalog_id": "banker_lamp",
				"pos": Vector3(8.85, 0.78, -16.95),
				"yaw": -0.4,
				"params": {"light_energy": 1.4},
				"material_preset": "brass_antique",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_papers",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(7.85, 0.78, -16.75),
				"yaw": 0.25,
				"material_preset": "linen_cream",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_booklet",
				"kind": "recipe",
				"catalog_id": "rules_booklet",
				"pos": Vector3(8.35, 0.78, -16.65),
				"yaw": -0.15,
				"material_preset": "leather_oxblood",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_shelf",
				"kind": "recipe",
				"catalog_id": "bookshelf",
				"pos": Vector3(10.6, 0.0, -16.2),
				"yaw": -PI * 0.5,
				"params": {"width": 2.0, "bays": 2, "shelves": 4},
				"material_preset": "oak_aged",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_board",
				"kind": "recipe",
				"catalog_id": "chalkboard",
				"pos": Vector3(5.45, 0.0, -16.4),
				"yaw": PI * 0.5,
				"material_preset": "slate_honed",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_manila_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(10.3, 0.0, -13.6),
				"yaw": 0.22,
				"material_preset": "oak_aged",
				"zone": "马尼拉房间",
			},
			{
				"id": "l0_red_fringe_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(-11.4, 0.0, -14.8),
				"yaw": 0.45,
				"material_preset": "oak_aged",
				"zone": "红房边缘通道",
			},
		],
		"interactables": [
			{
				"id": "l0_damp_carpet",
				"title": "潮湿霉斑地毯",
				"title_en": "Damp Mildew Carpet",
				"anchor_world": Vector3(1.4, 0.25, -2.6),
				"hotspots": [
					{
						"id": "l0_carpet_sample",
						"part_name": "深色水渍区",
						"part_name_en": "Dark Water Stain",
						"verb": "俯身取样检测潮湿液体",
						"verb_en": "Sample damp carpet fluid",
						"world_pos": Vector3(1.4, 0.12, -2.6),
						"action_id": "sample_damp_carpet",
						"dialogue_id": "dlg_l0_carpet_sample",
					},
				],
			},
			{
				"id": "l0_ballast_panel",
				"title": "荧光灯配电箱",
				"title_en": "Fluorescent Ballast Panel",
				"anchor_world": Vector3(-13.6, 1.45, -7.2),
				"hotspots": [
					{
						"id": "l0_ballast_inspect",
						"part_name": "过热镇流器",
						"part_name_en": "Overheated Ballast",
						"verb": "检查高频嗡鸣电路",
						"verb_en": "Inspect buzzing ballast",
						"world_pos": Vector3(-13.6, 1.45, -7.2),
						"action_id": "inspect_ballast",
						"dialogue_id": "dlg_l0_ballast_hum",
					},
					{
						"id": "l0_ballast_toggle",
						"part_name": "老旧拉闸开关",
						"part_name_en": "Breaker Switch",
						"verb": "尝试切断走廊荧光灯",
						"verb_en": "Attempt to cut corridor lights",
						"world_pos": Vector3(-13.6, 1.22, -7.2),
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
				"anchor_world": Vector3(-10.8, 1.18, -4.2),
				"hotspots": [
					{
						"id": "l0_radio_listen",
						"part_name": "短波对讲机",
						"part_name_en": "Shortwave Radio",
						"verb": "调频监听杂音回声",
						"verb_en": "Tune static frequency",
						"world_pos": Vector3(-10.75, 1.15, -4.35),
						"action_id": "listen_dead_radio",
						"dialogue_id": "dlg_l0_radio_echo",
					},
					{
						"id": "l0_compass_check",
						"part_name": "磁针指南针",
						"part_name_en": "Magnetic Compass",
						"verb": "核对磁场方位",
						"verb_en": "Check compass bearing",
						"world_pos": Vector3(-10.75, 1.12, -3.95),
						"action_id": "check_dead_compass",
						"dialogue_id": "dlg_l0_compass_spin",
					},
				],
			},
			{
				"id": "l0_manila_note",
				"title": "马尼拉房间留信与裂缝",
				"title_en": "Manila Room Notes & Wall Crack",
				"anchor_world": Vector3(8.2, 0.95, -16.7),
				"hotspots": [
					{
						"id": "l0_manila_read_letter",
						"part_name": "幸存者手写留信",
						"part_name_en": "Survivor Handwritten Note",
						"verb": "阅读关于马尼拉房间的记录",
						"verb_en": "Read survivor note",
						"world_pos": Vector3(8.05, 0.85, -16.72),
						"action_id": "read_manila_note",
						"dialogue_id": "dlg_l0_manila_letter",
					},
					{
						"id": "l0_manila_wall_crack",
						"part_name": "壁纸剥落裂缝",
						"part_name_en": "Peeling Wallpaper Crack",
						"verb": "贴近观察裸露灰墙缝隙",
						"verb_en": "Inspect peeling wall seam",
						"world_pos": Vector3(11.2, 1.35, -18.3),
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
				"anchor_world": Vector3(-11.4, 1.2, -15.2),
				"hotspots": [
					{
						"id": "l0_red_edge_observe",
						"part_name": "猩红反光墙角",
						"part_name_en": "Crimson Glare Corner",
						"verb": "停步观察深处红光（勿贸然踏入）",
						"verb_en": "Observe red corridor from edge",
						"world_pos": Vector3(-11.4, 1.2, -15.2),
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
				"condition": "沿直线穿过三道半隔墙并回头",
				"dialogue_id": "dlg_l0_loop_disorient",
				"effect": "提示空间非欧几里得错位：回头即迷失原路",
			},
			{
				"id": "trg_l0_isolation_radio",
				"how": "靠近西侧登记台触发",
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
				"condition": "进入东北侧马尼拉纸墙隔间",
				"dialogue_id": "dlg_l0_manila_enter",
				"effect": "外界刺耳嗡鸣衰减，发现幸存者留下的记录桌面",
			},
			{
				"id": "trg_l0_red_rooms_edge",
				"how": "逼近西北红光走廊触发",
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
				"text_zh": "指南针磁针缓慢而无规律地打转，每跨过一道半隔墙，所谓的“北方”就会偏折九十度。",
				"text_en": "The compass needle drifts in aimless circles; every half-partition I pass shifts 'north' by another ninety degrees.",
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
				"text_zh": "“如果你读到这页纸，先坐下来平复呼吸。不要相信直线，不要试图寻找同伴的呼喊，更不要走进西北角泛红的走廊。保持冷静，留意墙角剥落的缝隙。”",
				"text_en": "'If you read this sheet, sit down and steady your breath. Trust no straight line, chase no distant voice, and never enter the crimson corridor to the northwest. Stay calm and watch the peeling seams.'",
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
						"pos": Vector3(0.0, 0.0, 2.5),
						"action": "在黄色主大厅起点停步张望并记录柱网方向",
						"rule_tag": "L0-ORIENT",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_l0_entry_hum",
					},
					{
						"pos": Vector3(-10.2, 0.0, -4.2),
						"action": "在西侧走廊登记台反复拍打失真无线电",
						"rule_tag": "L0-ISOLATION",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_l0_radio_echo",
					},
					{
						"pos": Vector3(-11.2, 0.0, -14.2),
						"action": "被西北角红光误导，准备越过阻隔箱步入红房边缘（需及时止步）",
						"rule_tag": "L0-RED-EDGE",
						"is_rule_mistake": true,
						"foreshadow_sec": 4.5,
						"dialogue_id": "dlg_l0_red_mistake",
					},
					{
						"pos": Vector3(7.6, 0.0, -15.4),
						"action": "折返并躲入东北侧马尼拉房间写下留信",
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
	_arch_root = Node3D.new()
	_arch_root.name = "Level0Architecture"
	add_child(_arch_root)

	_ceiling_root = Node3D.new()
	_ceiling_root.name = "Level0Ceiling"
	add_child(_ceiling_root)

	_build_floors()
	_build_walls_and_partitions()
	_build_pillars()
	_build_stairway_to_nowhere()
	_build_ceiling_and_fluorescents()
	_build_custom_details()
	_build_lighting()

	_cam = Camera3D.new()
	_cam.name = "Level0Camera"
	_cam.fov = 68.0
	_cam.near = 0.08
	_cam.far = 90.0
	add_child(_cam)
	set_camera_view(Vector3(2.8, 1.58, 5.4), Vector3(-1.4, 1.38, -7.8))
	_cam.current = true

func _process(delta: float) -> void:
	_flicker_time += delta
	for entry in _flicker_lights:
		var light: Light3D = entry.light
		var panel: MeshInstance3D = entry.panel
		var base_e: float = entry.base_energy
		var phase: float = entry.phase
		var speed: float = entry.speed
		if not is_instance_valid(light):
			continue
		var wave := sin(_flicker_time * speed + phase) * sin(_flicker_time * (speed * 2.37) + phase * 1.7)
		var factor := 0.35 if wave > 0.72 else (0.78 if wave < -0.68 else 1.0)
		light.light_energy = base_e * factor
		if is_instance_valid(panel) and panel.material_override is StandardMaterial3D:
			var m := panel.material_override as StandardMaterial3D
			m.emission_energy_multiplier = 2.6 * factor

func get_level_camera() -> Camera3D:
	return _cam

func get_player_position() -> Vector3:
	return _cam.global_position if is_instance_valid(_cam) else Vector3.ZERO

func set_camera_view(eye: Vector3, target: Vector3, fov_deg := 68.0) -> void:
	if not is_instance_valid(_cam):
		return
	_cam.fov = fov_deg
	_cam.look_at_from_position(eye, target, Vector3.UP)
	_cam.current = true

func set_ceiling_visible(vis: bool) -> void:
	if is_instance_valid(_ceiling_root):
		_ceiling_root.visible = vis

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"inspect_ballast":
			unlocked_flags["ballast_inspected"] = true
		"read_manila_note":
			unlocked_flags["manila_note_read"] = true
		"toggle_ballast_breaker":
			_flicker_time += 1.7

func _tune_backrooms_environment() -> void:
	if RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		var vp := get_viewport()
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024
	var fill := get_node_or_null("CompatibilityFillLight") as DirectionalLight3D
	if fill != null:
		fill.light_color = Color("d7c87e")
		fill.light_energy = 0.14
		fill.rotation_degrees = Vector3(-68.0, -22.0, 0.0)

	var we := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null and we.environment != null:
		var e := we.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("2b2714")
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("bfa958")
		e.ambient_light_energy = 0.34
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 0.96
		e.tonemap_white = 4.0
		e.adjustment_enabled = true
		e.adjustment_contrast = 1.10
		e.adjustment_saturation = 1.06
		e.fog_enabled = true
		e.fog_light_color = Color("c9b868")
		e.fog_density = 0.015
		e.fog_aerial_perspective = 0.0
		e.glow_enabled = true
		e.glow_intensity = 0.55
		e.glow_strength = 0.95
		e.glow_bloom = 0.12
		e.glow_hdr_threshold = 1.02

# ---------------------------------------------------------------------------
# Procedural Shaders & PBR Materials (gl_compatibility / OpenGL3 safe)
# ---------------------------------------------------------------------------
func _make_wallpaper_material(base_col: Color, pattern_col: Color, stain_strength := 0.35, damp_bottom := 0.42) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.76, 0.70, 0.36);
uniform vec3 pattern_color : source_color = vec3(0.62, 0.56, 0.27);
uniform float stain_strength = 0.35;
uniform float damp_bottom = 0.42;

varying vec3 wpos;
varying vec3 wnrm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = abs(wnrm.x) > abs(wnrm.z) ? vec2(wpos.z, wpos.y) : vec2(wpos.x, wpos.y);

	// Classic Backrooms Level 0 vertical stripe + vintage arrow/diamond motif
	float stripe_x = fract(uv.x * 4.5);
	float stripe_band = smoothstep(0.04, 0.12, stripe_x) * (1.0 - smoothstep(0.42, 0.50, stripe_x));

	vec2 cell = fract(vec2(uv.x * 4.5, uv.y * 3.6)) - 0.5;
	float diamond = 1.0 - smoothstep(0.16, 0.21, abs(cell.x) + abs(cell.y) * 0.85);
	float chevron = 1.0 - smoothstep(0.03, 0.06, abs(abs(cell.x) * 1.15 - (cell.y + 0.18)));
	float motif = clamp(stripe_band * 0.35 + diamond * 0.45 + chevron * 0.35, 0.0, 1.0);

	// Wallpaper seam lines every 0.9m
	float seam = 1.0 - smoothstep(0.0, 0.015, abs(fract(uv.x * 1.11) - 0.5) * 2.0);

	// Damp stains & ceiling leaks
	float n1 = noise(uv * 1.15 + vec2(3.1, 1.7));
	float n2 = noise(uv * 3.4 + vec2(7.3, 2.9));
	float grime = clamp((n1 * 0.65 + n2 * 0.35 - 0.42) * 2.1, 0.0, 1.0) * stain_strength;
	float bottom_damp = (1.0 - smoothstep(0.08, 0.85, wpos.y)) * damp_bottom * (0.55 + 0.45 * n2);
	float top_shadow = smoothstep(2.65, 3.22, wpos.y) * 0.24;

	vec3 col = mix(base_color, pattern_color, motif * 0.58);
	col *= (1.0 - seam * 0.12);
	col = mix(col, base_color * vec3(0.54, 0.50, 0.34), clamp(grime + bottom_damp, 0.0, 0.72));
	col *= (1.0 - top_shadow);

	ALBEDO = col;
	ROUGHNESS = clamp(0.86 - bottom_damp * 0.22 + n2 * 0.08, 0.58, 0.95);
	METALLIC = 0.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("pattern_color", pattern_col)
	mat.set_shader_parameter("stain_strength", stain_strength)
	mat.set_shader_parameter("damp_bottom", damp_bottom)
	return mat

func _make_carpet_material(base_col: Color, wetness := 0.55) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.56, 0.49, 0.28);
uniform float wetness = 0.55;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 789.21));
	p += dot(p, p + 34.45);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	// Short-pile commercial carpet weave
	float fiber = noise(p * 34.0) * 0.5 + noise(p * 78.0) * 0.5;
	float tile_seam = step(0.985, fract(p.x * 0.5)) + step(0.985, fract(p.y * 0.5));

	// Large damp mildew stains
	float patch_n = noise(p * 0.38 + vec2(1.4, 5.2)) * 0.65 + noise(p * 1.15 + vec2(4.2, 1.9)) * 0.35;
	float stain = smoothstep(0.52, 0.78, patch_n) * wetness;

	vec3 col = base_color * (0.86 + fiber * 0.24);
	col *= (1.0 - clamp(tile_seam, 0.0, 1.0) * 0.14);
	col = mix(col, base_color * vec3(0.42, 0.38, 0.26), stain * 0.78);

	ALBEDO = col;
	ROUGHNESS = clamp(0.95 - stain * 0.42, 0.45, 0.96);
	METALLIC = 0.0;
	SPECULAR = 0.25 + stain * 0.35;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("wetness", wetness)
	return mat

func _make_ceiling_material(tint: Color) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 tile_color : source_color = vec3(0.76, 0.73, 0.58);

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(171.3, 319.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = fract(wpos.xz / 1.2);
	float grid_x = step(g.x, 0.045) + step(0.955, g.x);
	float grid_z = step(g.y, 0.045) + step(0.955, g.y);
	float rail = clamp(grid_x + grid_z, 0.0, 1.0);

	float speckle = noise(wpos.xz * 18.0);
	float water_ring = smoothstep(0.62, 0.84, noise(wpos.xz * 0.45 + vec2(2.3, 6.1)));

	vec3 panel = tile_color * (0.90 + speckle * 0.14);
	panel = mix(panel, tile_color * vec3(0.72, 0.65, 0.46), water_ring * 0.55);
	vec3 metal_grid = vec3(0.48, 0.46, 0.39);

	ALBEDO = mix(panel, metal_grid, rail);
	ROUGHNESS = mix(0.92, 0.55, rail);
	METALLIC = mix(0.0, 0.25, rail);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("tile_color", tint)
	return mat

func _make_std_mat(col: Color, rough := 0.78, metal := 0.0, emit_col := Color.BLACK, emit_e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m

# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------
func _add_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_y := 0.0, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_wall_with_baseboard(parent: Node3D, p0: Vector3, p1: Vector3, height: float, thickness: float, wall_mat: Material, base_mat: Material) -> void:
	var delta := p1 - p0
	var length := Vector2(delta.x, delta.z).length()
	if length < 0.05:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(delta.x, delta.z)
	_add_box(parent, Vector3(mid.x, height * 0.5, mid.z), Vector3(thickness, height, length), wall_mat, yaw)
	_add_box(parent, Vector3(mid.x, 0.075, mid.z), Vector3(thickness + 0.04, 0.15, length + 0.02), base_mat, yaw)
	_add_box(parent, Vector3(mid.x, height - 0.045, mid.z), Vector3(thickness + 0.03, 0.09, length + 0.02), base_mat, yaw)

# ---------------------------------------------------------------------------
# Architecture Builders
# ---------------------------------------------------------------------------
func _build_floors() -> void:
	# Partition floor into <= 8m tiles so OpenGL3 Compatibility (max 8 lights/mesh) never clips lights!
	var carpet_main := _make_carpet_material(Color("998649"), 0.62)
	var carpet_damp := _make_carpet_material(Color("87773e"), 0.82)
	var carpet_manila := _make_carpet_material(Color("9d8a62"), 0.18)
	var carpet_red := _make_carpet_material(Color("7a4938"), 0.74)

	for ix in range(-2, 2):
		for iz in range(-3, 1):
			var cx := ix * 8.0 + 4.0
			var cz := iz * 8.0 + 3.0
			var mat: Material = carpet_main
			if cx > 4.0 and cz < -11.5:
				mat = carpet_manila
			elif cx < -8.0 and cz < -12.5:
				mat = carpet_red
			elif ix < 0 and iz < 0:
				mat = carpet_damp
			_add_box(_arch_root, Vector3(cx, -0.08, cz), Vector3(8.02, 0.16, 8.02), mat, 0.0, "Floor_%d_%d" % [ix, iz])
	# Seamless dry manila carpet overlay spanning the entire Manila Room interior (X: 4.8..11.6, Z: -19.2..-12.4)
	_add_box(_arch_root, Vector3(8.2, 0.003, -15.8), Vector3(6.76, 0.008, 6.76), carpet_manila, 0.0, "Floor_Manila_Seamless")

func _build_walls_and_partitions() -> void:
	const H := 3.25
	var wp_main := _make_wallpaper_material(Color("cfc064"), Color("a89844"), 0.36, 0.44)
	var wp_sick := _make_wallpaper_material(Color("c2b858"), Color("99903d"), 0.48, 0.56)
	var wp_manila := _make_wallpaper_material(Color("cbb084"), Color("bfa275"), 0.14, 0.12)
	var wp_red := _make_wallpaper_material(Color("9b4539"), Color("6e2822"), 0.52, 0.58)
	var base_dark := _make_std_mat(Color("524328"), 0.72)
	var base_manila := _make_std_mat(Color("664f36"), 0.68)
	var base_red := _make_std_mat(Color("3a1916"), 0.74)

	# Outer perimeter (X: -15.5..15.5, Z: -20.5..9.5)
	_add_wall_with_baseboard(_arch_root, Vector3(-15.5, 0, 9.5), Vector3(15.5, 0, 9.5), H, 0.28, wp_main, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(15.5, 0, 9.5), Vector3(15.5, 0, -20.5), H, 0.28, wp_main, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(15.5, 0, -20.5), Vector3(-8.5, 0, -20.5), H, 0.28, wp_main, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(-8.5, 0, -20.5), Vector3(-15.5, 0, -20.5), H, 0.28, wp_red, base_red)
	_add_wall_with_baseboard(_arch_root, Vector3(-15.5, 0, -20.5), Vector3(-15.5, 0, -13.0), H, 0.28, wp_red, base_red)
	_add_wall_with_baseboard(_arch_root, Vector3(-15.5, 0, -13.0), Vector3(-15.5, 0, 9.5), H, 0.28, wp_sick, base_dark)

	# --- Main Hall Offset Partitions (creating layered depth & non-Euclidean sightlines) ---
	# Left-center offset wall with doorway gap
	_add_wall_with_baseboard(_arch_root, Vector3(-4.2, 0, 3.2), Vector3(-4.2, 0, -2.4), H, 0.24, wp_main, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(-4.2, 0, -2.4), Vector3(-1.2, 0, -2.4), H, 0.24, wp_main, base_dark)
	# Right-center offset L-partition
	_add_wall_with_baseboard(_arch_root, Vector3(3.6, 0, 2.8), Vector3(3.6, 0, -4.8), H, 0.24, wp_main, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(3.6, 0, -4.8), Vector3(7.4, 0, -4.8), H, 0.24, wp_main, base_dark)
	# Deep hall cross-partition creating staggered passageways
	_add_wall_with_baseboard(_arch_root, Vector3(-1.6, 0, -7.2), Vector3(4.2, 0, -7.2), H, 0.24, wp_sick, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(1.2, 0, -7.2), Vector3(1.2, 0, -12.6), H, 0.24, wp_main, base_dark)
	# Far east dead-end alcove
	_add_wall_with_baseboard(_arch_root, Vector3(9.8, 0, 4.5), Vector3(9.8, 0, -6.5), H, 0.24, wp_sick, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(9.8, 0, -1.2), Vector3(15.3, 0, -1.2), H, 0.24, wp_sick, base_dark)
	# Low half-partition divider in main hall (classic office/retail backroom feel)
	_add_wall_with_baseboard(_arch_root, Vector3(-0.6, 0, 1.4), Vector3(1.8, 0, 1.4), 1.45, 0.20, wp_main, base_dark)

	# --- West Corridor Maze & Ballast Alcove (X: -15.5..-8.0) ---
	_add_wall_with_baseboard(_arch_root, Vector3(-8.4, 0, 5.2), Vector3(-8.4, 0, -11.5), H, 0.24, wp_sick, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(-8.4, 0, -0.8), Vector3(-12.2, 0, -0.8), H, 0.24, wp_sick, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(-13.8, 0, -5.2), Vector3(-13.8, 0, -10.8), H, 0.24, wp_sick, base_dark)
	_add_wall_with_baseboard(_arch_root, Vector3(-12.2, 0, -7.8), Vector3(-8.4, 0, -7.8), H, 0.24, wp_sick, base_dark)
	# Dead-end baffle on west side
	_add_wall_with_baseboard(_arch_root, Vector3(-11.8, 0, 3.6), Vector3(-15.3, 0, 3.6), H, 0.24, wp_sick, base_dark)

	# --- Red Rooms Threshold Fringe Corridor (NW corner: X: -15.5..-8.4, Z: -20.5..-13.0) ---
	_add_wall_with_baseboard(_arch_root, Vector3(-8.4, 0, -13.0), Vector3(-8.4, 0, -20.5), H, 0.26, wp_red, base_red)
	_add_wall_with_baseboard(_arch_root, Vector3(-15.3, 0, -13.0), Vector3(-12.6, 0, -13.0), H, 0.24, wp_red, base_red)
	_add_wall_with_baseboard(_arch_root, Vector3(-10.0, 0, -13.0), Vector3(-8.4, 0, -13.0), H, 0.24, wp_red, base_red)
	# Angled warning baffle inside Red Rooms edge
	_add_wall_with_baseboard(_arch_root, Vector3(-13.6, 0, -16.8), Vector3(-10.6, 0, -16.2), 2.1, 0.20, wp_red, base_red)

	# --- Isolated Manila Room (NE chamber: X: 4.8..11.6, Z: -19.2..-12.4) ---
	# South wall with narrow doorway at X: 6.2..7.6
	_add_wall_with_baseboard(_arch_root, Vector3(4.8, 0, -12.4), Vector3(6.2, 0, -12.4), H, 0.26, wp_manila, base_manila)
	_add_wall_with_baseboard(_arch_root, Vector3(7.6, 0, -12.4), Vector3(11.6, 0, -12.4), H, 0.26, wp_manila, base_manila)
	# Door header lintel
	_add_box(_arch_root, Vector3(6.9, 2.82, -12.4), Vector3(1.44, 0.86, 0.26), wp_manila)
	# Door frame trim
	var trim_mat := _make_std_mat(Color("5c442d"), 0.65)
	_add_box(_arch_root, Vector3(6.2, 1.2, -12.4), Vector3(0.08, 2.4, 0.30), trim_mat)
	_add_box(_arch_root, Vector3(7.6, 1.2, -12.4), Vector3(0.08, 2.4, 0.30), trim_mat)
	_add_box(_arch_root, Vector3(6.9, 2.4, -12.4), Vector3(1.48, 0.08, 0.30), trim_mat)
	# West, North, East walls of Manila Room
	_add_wall_with_baseboard(_arch_root, Vector3(4.8, 0, -12.4), Vector3(4.8, 0, -19.2), H, 0.26, wp_manila, base_manila)
	_add_wall_with_baseboard(_arch_root, Vector3(4.8, 0, -19.2), Vector3(11.6, 0, -19.2), H, 0.26, wp_manila, base_manila)
	_add_wall_with_baseboard(_arch_root, Vector3(11.6, 0, -19.2), Vector3(11.6, 0, -12.4), H, 0.26, wp_manila, base_manila)

func _build_pillars() -> void:
	const H := 3.25
	var wp_pillar := _make_wallpaper_material(Color("d1c266"), Color("aa9a46"), 0.38, 0.48)
	var base_mat := _make_std_mat(Color("4e4026"), 0.72)

	var positions: Array[Vector3] = [
		Vector3(-1.4, 0, 3.8),
		Vector3(1.8, 0, -1.6),
		Vector3(-1.8, 0, -5.0),
		Vector3(5.8, 0, -1.2),
		Vector3(6.2, 0, -8.8),
		Vector3(-5.8, 0, -6.2),
		Vector3(-6.0, 0, 2.2),
		Vector3(-11.4, 0, -10.8),
	]
	for p in positions:
		_add_box(_arch_root, Vector3(p.x, H * 0.5, p.z), Vector3(0.68, H, 0.68), wp_pillar)
		_add_box(_arch_root, Vector3(p.x, 0.075, p.z), Vector3(0.73, 0.15, 0.73), base_mat)
		_add_box(_arch_root, Vector3(p.x, H - 0.045, p.z), Vector3(0.72, 0.09, 0.72), base_mat)

func _build_stairway_to_nowhere() -> void:
	# Non-Euclidean 4-step carpeted stair rising to a split-level landing sealed by a blank yellow wall
	var carpet_stair := _make_carpet_material(Color("917e43"), 0.58)
	var wp_blind := _make_wallpaper_material(Color("cfc064"), Color("a89844"), 0.42, 0.35)
	var base_dark := _make_std_mat(Color("524328"), 0.72)
	var rail_mat := _make_std_mat(Color("6c6348"), 0.52, 0.35)

	# 4 steps going North (-Z) from Z=-10.2 to Z=-11.8, centered at X=-5.4, width 2.4m
	for i in 4:
		var step_h := (i + 1) * 0.22
		var sz_z := -10.2 - i * 0.38
		_add_box(_arch_root, Vector3(-5.4, step_h * 0.5, sz_z), Vector3(2.4, step_h, 0.40), carpet_stair)
	# Elevated split-level platform (Y=0.88) from Z=-11.8 to Z=-14.2
	_add_box(_arch_root, Vector3(-5.4, 0.44, -13.0), Vector3(2.8, 0.88, 2.4), carpet_stair)
	# Blank yellow wall sealing the end of the landing
	_add_wall_with_baseboard(_arch_root, Vector3(-6.9, 0.0, -14.25), Vector3(-3.9, 0.0, -14.25), 3.25, 0.26, wp_blind, base_dark)
	# Side parapet walls flanking the blind stair
	_add_wall_with_baseboard(_arch_root, Vector3(-6.9, 0.0, -10.0), Vector3(-6.9, 0.0, -14.25), 3.25, 0.24, wp_blind, base_dark)
	_add_box(_arch_root, Vector3(-4.05, 1.38, -12.8), Vector3(0.08, 0.08, 2.5), rail_mat)
	for rz in [-11.8, -13.0, -14.0]:
		_add_box(_arch_root, Vector3(-4.05, 1.12, rz), Vector3(0.06, 0.52, 0.06), rail_mat)

func _build_ceiling_and_fluorescents() -> void:
	const H := 3.25
	var ceil_main := _make_ceiling_material(Color("c9c298"))
	var ceil_manila := _make_ceiling_material(Color("c7b38b"))
	var ceil_red := _make_ceiling_material(Color("8a554c"))

	# Partition ceiling into 8x8m blocks matching floor grid
	for ix in range(-2, 2):
		for iz in range(-3, 1):
			var cx := ix * 8.0 + 4.0
			var cz := iz * 8.0 + 3.0
			var mat: Material = ceil_main
			if cx > 4.0 and cz < -11.5:
				mat = ceil_manila
			elif cx < -8.0 and cz < -12.5:
				mat = ceil_red
			_add_box(_ceiling_root, Vector3(cx, H + 0.06, cz), Vector3(8.02, 0.12, 8.02), mat, 0.0, "Ceil_%d_%d" % [ix, iz])

	# Inconsistently placed fluorescent light panels (signature Level 0 irregular layout)
	var housing_mat := _make_std_mat(Color("5c594b"), 0.55, 0.3)
	var tube_bright := _make_std_mat(Color("fff8dc"), 0.2, 0.0, Color("fff4c2"), 3.0)
	var tube_sick := _make_std_mat(Color("f4f8cf"), 0.22, 0.0, Color("ebf2b0"), 2.4)
	var tube_dim := _make_std_mat(Color("7d7a64"), 0.45, 0.0, Color("8a8255"), 0.35)
	var tube_red := _make_std_mat(Color("ff6050"), 0.25, 0.0, Color("e82b20"), 2.2)

	# [pos_x, pos_z, rot_y, style ("bright"|"sick"|"dim"|"flicker"|"red")]
	var fixtures := [
		[0.2, 3.4, 0.0, "bright"],
		[-2.2, 0.6, 0.0, "sick"],
		[2.4, -0.4, PI * 0.5, "bright"],
		[-0.6, -4.2, 0.0, "flicker"],
		[5.2, -2.6, 0.0, "bright"],
		[-5.4, -2.2, PI * 0.5, "sick"],
		[0.4, -9.6, 0.0, "bright"],
		[-5.4, -11.6, 0.08, "flicker"],   # slightly crooked above stairway to nowhere
		[5.8, -8.2, PI * 0.5, "dim"],
		[-11.0, 1.4, 0.0, "sick"],
		[-11.2, -3.6, 0.0, "bright"],
		[-11.8, -8.8, PI * 0.5, "flicker"],
		[-12.2, -14.8, 0.0, "red"],
		[-11.8, -18.2, 0.0, "red"],
		[8.2, -15.8, 0.0, "bright"],      # Manila Room single calm overhead fixture
	]

	for fi in fixtures.size():
		var f: Array = fixtures[fi]
		var fx := float(f[0])
		var fz := float(f[1])
		var rot := float(f[2])
		var kind := str(f[3])
		_add_box(_ceiling_root, Vector3(fx, H - 0.02, fz), Vector3(1.26, 0.05, 0.62), housing_mat, rot)
		var pmat: StandardMaterial3D
		match kind:
			"bright":
				pmat = tube_bright
			"sick":
				pmat = tube_sick
			"dim":
				pmat = tube_dim
			"red":
				pmat = tube_red
			_:
				pmat = tube_bright.duplicate() as StandardMaterial3D
		var panel := _add_box(_ceiling_root, Vector3(fx, H - 0.048, fz), Vector3(1.16, 0.02, 0.52), pmat, rot)
		if kind == "flicker":
			var fl := OmniLight3D.new()
			fl.position = Vector3(fx, H - 0.35, fz)
			fl.light_color = Color("f6f2b4")
			fl.light_energy = 1.65
			fl.omni_range = 8.5
			fl.omni_attenuation = 1.45
			_ceiling_root.add_child(fl)
			_flicker_lights.append({
				"light": fl,
				"panel": panel,
				"base_energy": 1.65,
				"phase": float(fi) * 1.9,
				"speed": 9.5 + float(fi) * 1.3,
			})

func _build_custom_details() -> void:
	# 1. Overheated Ballast Electrical Box on west corridor wall (-13.6, 1.45, -7.2)
	var box_mat := _make_std_mat(Color("5d615a"), 0.55, 0.55)
	var hazard_mat := _make_std_mat(Color("d6a429"), 0.5, 0.1)
	var red_led := _make_std_mat(Color("ff3b24"), 0.2, 0.0, Color("ff3018"), 2.8)
	_add_box(_arch_root, Vector3(-13.62, 1.45, -7.2), Vector3(0.16, 0.68, 0.52), box_mat)
	_add_box(_arch_root, Vector3(-13.53, 1.58, -7.2), Vector3(0.02, 0.14, 0.24), hazard_mat)
	_add_box(_arch_root, Vector3(-13.53, 1.32, -7.32), Vector3(0.03, 0.05, 0.05), red_led)
	# Conduit pipes rising to ceiling
	var pipe_mat := _make_std_mat(Color("4a4d47"), 0.45, 0.65)
	_add_box(_arch_root, Vector3(-13.64, 2.52, -7.12), Vector3(0.05, 1.46, 0.05), pipe_mat)
	_add_box(_arch_root, Vector3(-13.64, 2.52, -7.28), Vector3(0.05, 1.46, 0.05), pipe_mat)

	# 2. Distorted Shortwave Radio & Compass on west corridor reception desk (-10.8, 1.08, -4.2)
	var radio_mat := _make_std_mat(Color("282b2e"), 0.52, 0.35)
	var dial_mat := _make_std_mat(Color("9ee6a8"), 0.2, 0.0, Color("70d884"), 1.6)
	var brass_mat := _make_std_mat(Color("bfa054"), 0.35, 0.78)
	_add_box(_arch_root, Vector3(-10.72, 1.13, -4.38), Vector3(0.22, 0.14, 0.30), radio_mat, 0.25)
	_add_box(_arch_root, Vector3(-10.61, 1.14, -4.36), Vector3(0.02, 0.05, 0.12), dial_mat, 0.25)
	_add_box(_arch_root, Vector3(-10.75, 1.32, -4.44), Vector3(0.015, 0.34, 0.015), brass_mat)
	# Compass body
	_add_box(_arch_root, Vector3(-10.72, 1.08, -3.92), Vector3(0.11, 0.03, 0.11), brass_mat, 0.6)

	# 3. Peeling Wallpaper Crack in Manila Room corner (X=11.44, Z=-18.3)
	var concrete_mat := _make_std_mat(Color("5b5d5a"), 0.92, 0.0)
	var crack_dark := _make_std_mat(Color("1c1d1b"), 0.96, 0.0)
	var curl_paper := _make_std_mat(Color("d6be93"), 0.85, 0.0)
	_add_box(_arch_root, Vector3(11.45, 1.35, -18.3), Vector3(0.03, 1.35, 0.62), concrete_mat)
	_add_box(_arch_root, Vector3(11.43, 1.35, -18.32), Vector3(0.03, 1.12, 0.08), crack_dark)
	_add_box(_arch_root, Vector3(11.41, 1.42, -17.98), Vector3(0.04, 1.18, 0.12), curl_paper, 0.32)

	# 4. Damp puddle sheen patch in Main Hall (visual anchor for carpet sampling hotspot)
	var puddle_mat := _make_std_mat(Color("453c20"), 0.14, 0.08)
	_add_box(_arch_root, Vector3(1.4, 0.004, -2.6), Vector3(1.55, 0.008, 1.15), puddle_mat, 0.3)

	# 5. Subtle wall signage plaque outside Manila Room doorway
	var plaque_mat := _make_std_mat(Color("87724d"), 0.65, 0.15)
	_add_box(_arch_root, Vector3(5.65, 1.68, -12.25), Vector3(0.42, 0.16, 0.02), plaque_mat)

func _build_lighting() -> void:
	# Carefully budgeted lights so every 8m floor/ceiling block stays under GLES3 8-light cap
	var lights := [
		# Main Hall fluorescent pools (warm sickly yellow-white)
		{"pos": Vector3(0.2, 2.85, 3.2), "col": Color("fff2b8"), "e": 2.35, "r": 12.0},
		{"pos": Vector3(2.8, 2.85, -1.2), "col": Color("f6eaa6"), "e": 2.15, "r": 11.5},
		{"pos": Vector3(-2.6, 2.85, -5.0), "col": Color("f0e8a0"), "e": 1.95, "r": 11.0},
		{"pos": Vector3(5.8, 2.85, -7.8), "col": Color("ebdf98"), "e": 1.75, "r": 10.5},
		{"pos": Vector3(0.4, 2.85, -10.0), "col": Color("f4eaad"), "e": 1.85, "r": 10.5},
		# West Corridor Maze
		{"pos": Vector3(-11.2, 2.85, -3.5), "col": Color("edf2b8"), "e": 2.05, "r": 10.0},
		{"pos": Vector3(-11.4, 2.85, 2.2), "col": Color("e2e5a2"), "e": 1.55, "r": 9.0},
		# Manila Room (distinct calm warm amber-ivory island)
		{"pos": Vector3(8.2, 2.85, -15.8), "col": Color("ffe2b2"), "e": 2.25, "r": 9.5},
		{"pos": Vector3(8.85, 1.18, -16.8), "col": Color("ffc878"), "e": 1.35, "r": 4.5},
		# Red Rooms Threshold Fringe (ominous crimson bleed)
		{"pos": Vector3(-12.2, 2.75, -15.4), "col": Color("e82c22"), "e": 2.65, "r": 9.5},
		{"pos": Vector3(-11.8, 2.45, -18.8), "col": Color("b81612"), "e": 2.40, "r": 8.5},
	]
	for cfg in lights:
		var l := OmniLight3D.new()
		l.position = cfg.pos
		l.light_color = cfg.col
		l.light_energy = cfg.e
		l.omni_range = cfg.r
		l.omni_attenuation = 1.35
		l.shadow_enabled = false
		_arch_root.add_child(l)

	# Key shadow-casting directional/spot accents for dramatic depth in main hall & Manila Room
	var hall_spot := SpotLight3D.new()
	hall_spot.position = Vector3(0.4, 3.10, 2.4)
	hall_spot.look_at_from_position(Vector3(0.4, 3.10, 2.4), Vector3(-1.2, 0.0, -4.8), Vector3.UP)
	hall_spot.light_color = Color("fff5c8")
	hall_spot.light_energy = 2.6
	hall_spot.spot_range = 16.0
	hall_spot.spot_angle = 58.0
	hall_spot.shadow_enabled = true
	_arch_root.add_child(hall_spot)

	var manila_spot := SpotLight3D.new()
	manila_spot.position = Vector3(8.2, 3.05, -15.8)
	manila_spot.look_at_from_position(Vector3(8.2, 3.05, -15.8), Vector3(8.2, 0.75, -16.8), Vector3.UP)
	manila_spot.light_color = Color("ffdca0")
	manila_spot.light_energy = 2.4
	manila_spot.spot_range = 8.0
	manila_spot.spot_angle = 52.0
	manila_spot.shadow_enabled = true
	_arch_root.add_child(manila_spot)
