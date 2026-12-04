extends "res://framework/level/AcademyLevelBase.gd"
class_name Level1_5InvertedLevel
## Backrooms Level 1.5 — "Inverted" (反转地)
## Strictly grounded in Backrooms Wikidot Level 1.5 canon:
##   - High-contrast inverted black-and-white monochrome sub-layer between levels.
##   - Black fluorescent tubes radiating darkness instead of light; walls & surroundings naturally self-lit.
##   - Upside-down architecture & gravity-inverted domestic living room suspended from the ceiling.
##   - Monochromatic residential hallway terminating at the inverted dark Core Door.
##   - Explorer u/Chaosraider98's disordered odd-numbered logs (Log 1, Log 3, Log 5, Log 7)
##     sliding from panic to syntax collapse and finally a chillingly gentle invitation to meet "She / Mother".

const CORRIDOR_H := 3.8
const LIVING_H := 4.4
const HALL_H := 3.9

var _cam: Camera3D
var _world_root: Node3D
var _mat_wall_lit: StandardMaterial3D
var _mat_floor_lit: StandardMaterial3D
var _mat_ceil_lit: StandardMaterial3D
var _mat_ink_black: StandardMaterial3D
var _mat_tube_void: StandardMaterial3D
var _mat_tube_frame: StandardMaterial3D
var _mat_dark_halo_inner: StandardMaterial3D
var _mat_dark_halo_outer: StandardMaterial3D
var _mat_furniture_dark: StandardMaterial3D
var _mat_furniture_pale: StandardMaterial3D
var _mat_core_rim: StandardMaterial3D
var _mat_silver_metal: StandardMaterial3D

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_1_5",
		"title": "Level 1.5 · Inverted（反转地）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Architectural landmarks
			{"id": "l15_arch_entry_corridor", "kind": "architectural", "catalog_id": "inverted_entry_corridor", "pos": Vector3(0.0, 0.0, -6.0), "yaw": 0.0, "zone": "反转入口长廊"},
			{"id": "l15_arch_living_hall", "kind": "architectural", "catalog_id": "upside_down_house_hall", "pos": Vector3(0.0, 0.0, -21.0), "yaw": 0.0, "zone": "倒悬居家厅"},
			{"id": "l15_arch_house_hallway", "kind": "architectural", "catalog_id": "monochrome_house_hallway", "pos": Vector3(0.0, 0.0, -35.5), "yaw": 0.0, "zone": "黑白居家廊道"},
			{"id": "l15_arch_core_door", "kind": "architectural", "catalog_id": "inverted_core_door", "pos": Vector3(0.0, 0.0, -43.2), "yaw": 0.0, "zone": "深处核心门扉"},

			# Zone 1: Entry Inverted Corridor (Log 1)
			{"id": "l15_log1_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-1.75, 0.0, -6.0), "yaw": PI * 0.5, "params": {"width": 1.8}, "zone": "反转入口长廊"},
			{"id": "l15_log1_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(-1.75, 0.48, -6.0), "yaw": 0.3, "zone": "反转入口长廊"},
			{"id": "l15_entry_inv_cabinet", "kind": "recipe", "catalog_id": "bedside_cabinet", "pos": Vector3(1.95, 0.0, -10.4), "yaw": -PI * 0.5, "zone": "反转入口长廊（倒悬）"},

			# Zone 2: Upside-Down House Living Room (Log 3 + ceiling-inverted domestic furniture)
			{"id": "l15_log3_desk", "kind": "recipe", "catalog_id": "pedestal_desk", "pos": Vector3(-2.6, 0.0, -18.8), "yaw": 0.45, "zone": "倒悬居家厅（地面观察点）"},
			{"id": "l15_log3_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(-2.55, 0.78, -18.75), "yaw": 0.25, "zone": "倒悬居家厅（地面观察点）"},
			{"id": "l15_inv_dining_table", "kind": "recipe", "catalog_id": "dining_table", "pos": Vector3(0.2, 0.0, -21.2), "yaw": 0.0, "params": {"width": 2.4, "depth": 1.15}, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_chair_w", "kind": "recipe", "catalog_id": "high_back_chair", "pos": Vector3(-1.35, 0.0, -21.2), "yaw": PI * 0.5, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_chair_e", "kind": "recipe", "catalog_id": "high_back_chair", "pos": Vector3(1.75, 0.0, -21.2), "yaw": -PI * 0.5, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_chair_n", "kind": "recipe", "catalog_id": "high_back_chair", "pos": Vector3(0.2, 0.0, -22.35), "yaw": 0.0, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_bookshelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(-4.55, 0.0, -21.6), "yaw": PI * 0.5, "params": {"width": 2.2, "bays": 2, "shelves": 4}, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_floor_lamp", "kind": "recipe", "catalog_id": "floor_lamp", "pos": Vector3(2.9, 0.0, -19.4), "yaw": 0.0, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(3.9, 0.0, -22.8), "yaw": -PI * 0.5, "params": {"width": 2.0}, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_plant", "kind": "recipe", "catalog_id": "potted_plant", "pos": Vector3(-3.7, 0.0, -17.2), "yaw": 0.4, "zone": "倒悬居家厅（天花板倒置）"},
			{"id": "l15_inv_bedside", "kind": "recipe", "catalog_id": "bedside_cabinet", "pos": Vector3(4.3, 0.0, -17.6), "yaw": -PI * 0.5, "zone": "倒悬居家厅（天花板倒置）"},

			# Zone 3: Monochromatic House Hallway & The Core Door (Log 5 & Log 7)
			{"id": "l15_log5_counter", "kind": "recipe", "catalog_id": "work_counter", "pos": Vector3(1.65, 0.0, -33.5), "yaw": -PI * 0.5, "params": {"width": 1.6}, "zone": "黑白居家廊道"},
			{"id": "l15_log5_lamp", "kind": "recipe", "catalog_id": "banker_lamp", "pos": Vector3(1.65, 0.92, -33.2), "yaw": -0.4, "params": {"light_energy": 0.0}, "zone": "黑白居家廊道"},
			{"id": "l15_log5_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(1.62, 0.92, -33.7), "yaw": 0.15, "zone": "黑白居家廊道"},
			{"id": "l15_hall_inv_shelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": Vector3(-1.85, 0.0, -37.2), "yaw": PI * 0.5, "params": {"width": 1.8, "bays": 2, "shelves": 3}, "zone": "黑白居家廊道（倒悬）"},
			{"id": "l15_log7_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-1.55, 0.0, -41.4), "yaw": PI * 0.5, "params": {"width": 1.5}, "zone": "深处核心门扉"},
			{"id": "l15_log7_book", "kind": "recipe", "catalog_id": "rules_booklet", "pos": Vector3(-1.55, 0.48, -41.4), "yaw": -0.2, "zone": "深处核心门扉"},
		],
		"interactables": [
			{
				"id": "l15_log1_lamp",
				"title": "Log 1 · 散播黑暗的荧光灯与便笺",
				"anchor_world": Vector3(-1.75, 0.9, -6.0),
				"hotspots": [
					{
						"id": "l15_hs_log1_read",
						"part_name": "u/Chaosraider98 · Log 1",
						"verb": "阅读残缺日志（Log 1）",
						"world_pos": Vector3(-1.75, 0.55, -6.0),
						"action_id": "read_log_1",
						"dialogue_id": "dlg_log_1",
					},
				],
			},
			{
				"id": "l15_log3_living",
				"title": "Log 3 · 倒悬起居室家具与失序笔记",
				"anchor_world": Vector3(-2.55, 1.0, -18.75),
				"hotspots": [
					{
						"id": "l15_hs_log3_read",
						"part_name": "u/Chaosraider98 · Log 3",
						"verb": "核对跳序日志（缺失 Log 2）",
						"world_pos": Vector3(-2.55, 0.85, -18.75),
						"action_id": "read_log_3",
						"dialogue_id": "dlg_log_3",
					},
				],
			},
			{
				"id": "l15_log5_comm",
				"title": "Log 5 · 语序失真通讯器",
				"anchor_world": Vector3(1.65, 1.05, -33.5),
				"hotspots": [
					{
						"id": "l15_hs_log5_listen",
						"part_name": "失真通讯终端",
						"verb": "回放断续语音（Log 5）",
						"world_pos": Vector3(1.65, 1.0, -33.5),
						"action_id": "read_log_5",
						"dialogue_id": "dlg_log_5",
					},
				],
			},
			{
				"id": "l15_log7_core_door",
				"title": "Log 7 · 深处核心门扉",
				"anchor_world": Vector3(0.0, 1.7, -42.8),
				"hotspots": [
					{
						"id": "l15_hs_log7_read",
						"part_name": "门前遗留便笺（Log 7）",
						"verb": "阅读最后的柔和劝诱",
						"world_pos": Vector3(-1.55, 0.6, -41.4),
						"action_id": "read_log_7",
						"dialogue_id": "dlg_log_7",
					},
					{
						"id": "l15_hs_core_door_resist",
						"part_name": "倒置黑门门把",
						"verb": "克制推门冲动并后退",
						"world_pos": Vector3(-0.55, 2.55, -43.0),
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
				"how": "进入反转入口长廊自动触发",
				"source_id": "l15_arch_entry_corridor",
				"condition": "首次踏入黑白负片空间",
				"dialogue_id": "dlg_entry_monochrome",
				"effect": "提示头顶黑色荧光灯正在向外散播黑暗而非光亮",
			},
			{
				"id": "trg_l15_gravity_vertigo",
				"how": "跨入倒悬居家厅视野触发",
				"source_id": "l15_arch_living_hall",
				"condition": "抬头目视天花板倒置餐桌与书架",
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
				"text_zh": "四周褪成了刺眼的黑白负片。头顶纯黑的荧光灯管没有发光，反而在朝走廊下方倾泻浓稠的暗影——墙面本身却惨白得像在自发光。",
				"text_en": "Everything has inverted into stark monochrome. The pitch-black fluorescent tubes overhead radiate darkness downward while the walls glow pale on their own.",
			},
			{
				"id": "dlg_log_1",
				"speaker": "u/Chaosraider98 · Log 1",
				"voice_profile": "resident",
				"text_zh": "【Log 1】我掉进层级夹缝了。这里只有黑与白，灯管是全黑的，站在灯下反而更暗。门框全倒着钉在天花板边缘——如果有人看到这条记录，别盯着黑灯管看太久。",
				"text_en": "[Log 1] I slipped between levels. Everything is inverted black-and-white—the fluorescent tubes radiate darkness instead of light. Doorframes are mounted upside down against the ceiling.",
			},
			{
				"id": "dlg_living_vertigo",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "整间住宅起居室完好无损地倒悬在头顶天花板上：餐桌、高背椅、书架与落地灯全部脚朝上紧贴顶面，仿佛只要一松神就会朝上方坠落。",
				"text_en": "An entire domestic living room hangs upside down from the ceiling—dining table, chairs, bookshelf, and floor lamp bolted overhead as if gravity might flip any second.",
			},
			{
				"id": "dlg_log_3",
				"speaker": "u/Chaosraider98 · Log 3",
				"voice_profile": "resident",
				"text_zh": "【Log 3】Log 2 去哪了？我明明写过。屋子开始像我家了，只是全翻了个个儿，全黑全白。天花板上的椅子刚才是不是动了一下？走廊变长了，我记不清自己走了几个小时。",
				"text_en": "[Log 3] Where did Log 2 go? I swore I wrote it. The hallway looks like a real house now, only flipped upside down in monochrome. Did that chair on the ceiling just shift?",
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
				"text_zh": "Log 1 到 Log 7 缺失了所有偶数编号，最后一段温柔得绝不正常。你强行移开视线，从门缝渗出的黑色反光晕中一步步退回长廊。",
				"text_en": "Every even-numbered log is missing, and the sudden calm of Log 7 feels deeply wrong. You tear your gaze from the inverted handle and step back from the dark halo.",
			},
		],
		"ai_routes": [
			{
				"actor_id": "chaosraider_echo",
				"actor_name": "探索者残影 (u/Chaosraider98)",
				"role": "echo",
				"waypoints": [
					{"pos": Vector3(0.0, 0.0, -5.8), "action": "在黑色荧光灯暗影边缘急促记下 Log 1", "rule_tag": "Rule-Inverted-01", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_1"},
					{"pos": Vector3(-1.8, 0.0, -18.8), "action": "仰望倒悬餐桌与书架，留下一份跳序的 Log 3", "rule_tag": "Rule-Inverted-03", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_3"},
					{"pos": Vector3(0.8, 0.0, -33.5), "action": "在居家廊道通讯器前语序失真地录制 Log 5", "rule_tag": "Rule-Inverted-05", "foreshadow_sec": 0.0, "dialogue_id": "dlg_log_5"},
					{"pos": Vector3(0.0, 0.0, -41.6), "action": "受柔和低语诱惑伸手去够倒置黑门门把（需保持清醒撤离）", "rule_tag": "Rule-Inverted-07", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_mother_lure"},
				],
			},
		],
	}

func _on_level_ready() -> void:
	_setup_inverted_environment()
	_init_monochrome_materials()

	_world_root = Node3D.new()
	_world_root.name = "InvertedArchitecture"
	add_child(_world_root)

	_build_zone1_entry_corridor()
	_build_zone2_upside_down_living_room()
	_build_zone3_house_hallway_and_core_door()
	_style_and_invert_manifest_objects()

	_cam = Camera3D.new()
	_cam.name = "Level1_5Camera"
	_cam.fov = 66.0
	_cam.far = 120.0
	add_child(_cam)
	set_camera_view(Vector3(0.0, 1.58, 0.6), Vector3(0.0, 1.75, -13.5))
	_cam.current = true

func set_camera_view(from_pos: Vector3, target_pos: Vector3, roll_deg := 0.0) -> void:
	if not is_instance_valid(_cam):
		return
	_cam.look_at_from_position(from_pos, target_pos, Vector3.UP)
	if absf(roll_deg) > 0.01:
		_cam.rotate_object_local(Vector3.FORWARD, deg_to_rad(roll_deg))

func get_level_camera() -> Camera3D:
	return _cam

func get_player_position() -> Vector3:
	return _cam.global_position if is_instance_valid(_cam) else Vector3.ZERO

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

# ------------------------------------------------------------------------------
# Monochrome Inverted Environment & Materials
# ------------------------------------------------------------------------------

func _setup_inverted_environment() -> void:
	var world_env := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var e := world_env.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.05, 0.05, 0.055)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.86, 0.86, 0.88)
		e.ambient_light_energy = 0.72
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 0.92
		e.tonemap_white = 3.2
		e.adjustment_enabled = true
		e.adjustment_brightness = 1.0
		e.adjustment_contrast = 1.24
		e.adjustment_saturation = 0.0
		e.fog_enabled = true
		e.fog_light_color = Color(0.86, 0.87, 0.89)
		e.fog_density = 0.014
		e.fog_aerial_perspective = 0.0

	# Neutralize any blue tint on CompatibilityFillLight so monochrome stays pure B&W
	var compat_fill := find_child("CompatibilityFillLight", true, false) as DirectionalLight3D
	if compat_fill != null:
		compat_fill.light_color = Color(0.95, 0.95, 0.96)
		compat_fill.light_energy = 0.48

func _init_monochrome_materials() -> void:
	# Pale self-illuminated walls (surroundings naturally illuminated in inverted space)
	_mat_wall_lit = StandardMaterial3D.new()
	_mat_wall_lit.albedo_color = Color(0.90, 0.90, 0.92)
	_mat_wall_lit.roughness = 0.88
	_mat_wall_lit.emission_enabled = true
	_mat_wall_lit.emission = Color(0.76, 0.77, 0.79)
	_mat_wall_lit.emission_energy_multiplier = 0.42

	# Pale silver-white floor with slightly lower self-glow so negative darkness pools pop strongly
	_mat_floor_lit = StandardMaterial3D.new()
	_mat_floor_lit.albedo_color = Color(0.82, 0.82, 0.84)
	_mat_floor_lit.roughness = 0.72
	_mat_floor_lit.emission_enabled = true
	_mat_floor_lit.emission = Color(0.56, 0.57, 0.59)
	_mat_floor_lit.emission_energy_multiplier = 0.28

	# Luminous pale ceiling
	_mat_ceil_lit = StandardMaterial3D.new()
	_mat_ceil_lit.albedo_color = Color(0.92, 0.92, 0.94)
	_mat_ceil_lit.roughness = 0.90
	_mat_ceil_lit.emission_enabled = true
	_mat_ceil_lit.emission = Color(0.78, 0.79, 0.81)
	_mat_ceil_lit.emission_energy_multiplier = 0.46

	# Stark ink-black architectural trim, molding, inverted doors & frames
	_mat_ink_black = StandardMaterial3D.new()
	_mat_ink_black.albedo_color = Color(0.035, 0.035, 0.04)
	_mat_ink_black.roughness = 0.55
	_mat_ink_black.metallic = 0.08

	# Pure pitch-black unshaded void for darkness-radiating fluorescent tubes
	_mat_tube_void = StandardMaterial3D.new()
	_mat_tube_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_tube_void.albedo_color = Color(0.0, 0.0, 0.0)

	# Crisp stark-white fixture casing around the black tubes
	_mat_tube_frame = StandardMaterial3D.new()
	_mat_tube_frame.albedo_color = Color(0.96, 0.96, 0.98)
	_mat_tube_frame.roughness = 0.35
	_mat_tube_frame.emission_enabled = true
	_mat_tube_frame.emission = Color(0.92, 0.92, 0.95)
	_mat_tube_frame.emission_energy_multiplier = 0.75

	# Semi-transparent dark "anti-light" halo shells radiating from black fluorescent tubes
	_mat_dark_halo_inner = StandardMaterial3D.new()
	_mat_dark_halo_inner.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_dark_halo_inner.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_dark_halo_inner.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_dark_halo_inner.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_dark_halo_inner.albedo_color = Color(0.0, 0.0, 0.0, 0.34)

	_mat_dark_halo_outer = StandardMaterial3D.new()
	_mat_dark_halo_outer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_dark_halo_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_dark_halo_outer.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_dark_halo_outer.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_dark_halo_outer.albedo_color = Color(0.0, 0.0, 0.0, 0.11)

	# Negative monochrome furniture materials
	_mat_furniture_dark = StandardMaterial3D.new()
	_mat_furniture_dark.albedo_color = Color(0.11, 0.11, 0.12)
	_mat_furniture_dark.roughness = 0.58
	_mat_furniture_dark.metallic = 0.06
	_mat_furniture_dark.rim_enabled = true
	_mat_furniture_dark.rim = 0.45
	_mat_furniture_dark.rim_tint = 0.0

	_mat_furniture_pale = StandardMaterial3D.new()
	_mat_furniture_pale.albedo_color = Color(0.86, 0.86, 0.88)
	_mat_furniture_pale.roughness = 0.78
	_mat_furniture_pale.emission_enabled = true
	_mat_furniture_pale.emission = Color(0.45, 0.45, 0.48)
	_mat_furniture_pale.emission_energy_multiplier = 0.25

	# Blinding white negative fissure rim around the Core Door
	_mat_core_rim = StandardMaterial3D.new()
	_mat_core_rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_core_rim.albedo_color = Color(1.0, 1.0, 1.0)

	# Stark silver-white metal for inverted door handles & hinges
	_mat_silver_metal = StandardMaterial3D.new()
	_mat_silver_metal.albedo_color = Color(0.95, 0.95, 0.98)
	_mat_silver_metal.metallic = 0.75
	_mat_silver_metal.roughness = 0.22
	_mat_silver_metal.emission_enabled = true
	_mat_silver_metal.emission = Color(0.85, 0.85, 0.90)
	_mat_silver_metal.emission_energy_multiplier = 0.55

# ------------------------------------------------------------------------------
# Architectural Helpers
# ------------------------------------------------------------------------------

func _add_box(parent: Node3D, bname: String, size: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_label(parent: Node3D, text: String, pos: Vector3, rot_deg := Vector3.ZERO, font_size := 28, color := Color(0.02, 0.02, 0.02), outline_color := Color(0.96, 0.96, 0.98)) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = font_size
	lbl.pixel_size = 0.0042
	lbl.modulate = color
	lbl.outline_modulate = outline_color
	lbl.outline_size = 8
	lbl.position = pos
	lbl.rotation_degrees = rot_deg
	parent.add_child(lbl)
	return lbl

## Iconic Level 1.5 Black Fluorescent Fixture: pitch-black tubes radiating negative darkness + dark shadow halo
func _add_black_fluorescent_fixture(parent: Node3D, fname: String, pos: Vector3, length := 1.85, pointing_down := true, neg_energy := 4.8) -> Node3D:
	var root := Node3D.new()
	root.name = fname
	root.position = pos
	if not pointing_down:
		root.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	parent.add_child(root)

	# Pale luminous reflector casing
	_add_box(root, "ReflectorCasing", Vector3(0.46, 0.07, length + 0.16), Vector3(0.0, -0.035, 0.0), _mat_tube_frame)
	_add_box(root, "InnerRecess", Vector3(0.36, 0.04, length + 0.04), Vector3(0.0, -0.06, 0.0), _mat_ink_black)

	# Twin pitch-black unshaded fluorescent tubes
	for tx: float in [-0.10, 0.10]:
		var tube := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.034
		cm.bottom_radius = 0.034
		cm.height = length
		cm.radial_segments = 12
		tube.mesh = cm
		tube.material_override = _mat_tube_void
		tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		tube.position = Vector3(tx, -0.09, 0.0)
		root.add_child(tube)

	# Layered dark anti-light halo & shadow veil radiating downward from the black tubes
	_add_box(root, "DarkHaloInner", Vector3(0.54, 0.24, length + 0.22), Vector3(0.0, -0.18, 0.0), _mat_dark_halo_inner)
	var cone := MeshInstance3D.new()
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.34
	cone_mesh.bottom_radius = 1.75
	cone_mesh.height = 3.55
	cone_mesh.radial_segments = 20
	cone.mesh = cone_mesh
	cone.material_override = _mat_dark_halo_outer
	cone.position = Vector3(0.0, -1.88, 0.0)
	root.add_child(cone)

	# Real-time negative light subtracting illumination directly beneath the black fixture
	var neg_spot := SpotLight3D.new()
	neg_spot.name = "DarknessEmitter"
	neg_spot.light_negative = true
	neg_spot.light_color = Color(1.0, 1.0, 1.0)
	neg_spot.light_energy = neg_energy
	neg_spot.spot_range = 6.2
	neg_spot.spot_angle = 52.0
	neg_spot.spot_attenuation = 0.85
	neg_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	neg_spot.position = Vector3(0.0, -0.14, 0.0)
	root.add_child(neg_spot)

	return root

## Upside-down doorframe mounted flush against the ceiling, handle placed near the top
func _add_upside_down_door(parent: Node3D, dname: String, pos: Vector3, rot_y_deg: float, ceiling_y: float) -> Node3D:
	var door_w := 1.25
	var door_h := 2.35
	var root := Node3D.new()
	root.name = dname
	root.position = Vector3(pos.x, ceiling_y, pos.z)
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(root)

	# Outer pale-white inverted frame casing flush to ceiling
	_add_box(root, "FrameLeft", Vector3(0.11, door_h, 0.14), Vector3(-door_w * 0.5 - 0.055, -door_h * 0.5, 0.0), _mat_ink_black)
	_add_box(root, "FrameRight", Vector3(0.11, door_h, 0.14), Vector3(door_w * 0.5 + 0.055, -door_h * 0.5, 0.0), _mat_ink_black)
	# Bottom header (inverted lintel hangs at bottom edge)
	_add_box(root, "InvertedLintel", Vector3(door_w + 0.28, 0.14, 0.16), Vector3(0.0, -door_h - 0.07, 0.0), _mat_ink_black)
	# Dark recessed door leaf
	_add_box(root, "DoorLeaf", Vector3(door_w, door_h, 0.07), Vector3(0.0, -door_h * 0.5, -0.02), _mat_furniture_dark)
	# Crisp white recessed panel lines (inverted proportions: tall lower panel, small upper panel)
	_add_box(root, "PanelTop", Vector3(door_w * 0.72, 0.72, 0.09), Vector3(0.0, -0.52, 0.01), _mat_wall_lit)
	_add_box(root, "PanelBot", Vector3(door_w * 0.72, 1.05, 0.09), Vector3(0.0, -1.62, 0.01), _mat_wall_lit)
	# Inverted silver handle near the TOP of the door (near ceiling!)
	_add_box(root, "InvertedHandlePlate", Vector3(0.06, 0.22, 0.05), Vector3(door_w * 0.36, -0.92, 0.04), _mat_silver_metal)
	_add_box(root, "InvertedHandleLever", Vector3(0.18, 0.04, 0.08), Vector3(door_w * 0.29, -0.90, 0.07), _mat_silver_metal)

	return root

# ------------------------------------------------------------------------------
# Zone 1: Inverted Entry Corridor (Z: +2.0 -> -14.0)
# ------------------------------------------------------------------------------

func _build_zone1_entry_corridor() -> void:
	var z1 := Node3D.new()
	z1.name = "Zone1_InvertedEntryCorridor"
	_world_root.add_child(z1)

	var w := 5.2
	var l := 16.0
	var cz := -6.0

	# Pale self-illuminated shell
	_add_box(z1, "Floor", Vector3(w, 0.14, l), Vector3(0.0, -0.07, cz), _mat_floor_lit)
	_add_box(z1, "Ceiling", Vector3(w, 0.14, l), Vector3(0.0, CORRIDOR_H + 0.07, cz), _mat_ceil_lit)
	_add_box(z1, "WallLeft", Vector3(0.18, CORRIDOR_H, l), Vector3(-w * 0.5 - 0.09, CORRIDOR_H * 0.5, cz), _mat_wall_lit)
	_add_box(z1, "WallRight", Vector3(0.18, CORRIDOR_H, l), Vector3(w * 0.5 + 0.09, CORRIDOR_H * 0.5, cz), _mat_wall_lit)
	_add_box(z1, "BackSealWall", Vector3(w + 0.4, CORRIDOR_H + 0.3, 0.22), Vector3(0.0, CORRIDOR_H * 0.5, 2.1), _mat_wall_lit)

	# Inverted architectural trim: thick black baseboard runs along the CEILING, thin lines along floor
	for sx: float in [-w * 0.5 + 0.03, w * 0.5 - 0.03]:
		_add_box(z1, "InvertedCeilingBaseboard", Vector3(0.06, 0.24, l), Vector3(sx, CORRIDOR_H - 0.12, cz), _mat_ink_black)
		_add_box(z1, "InvertedChairRail", Vector3(0.05, 0.08, l), Vector3(sx, CORRIDOR_H - 1.15, cz), _mat_ink_black)
		_add_box(z1, "FloorTrimLine", Vector3(0.04, 0.06, l), Vector3(sx, 0.03, cz), _mat_ink_black)

	# Repeating stark black pilasters & floor/ceiling perspective grid strips
	for zi in range(8):
		var zp := 1.0 - float(zi) * 2.0
		_add_box(z1, "FloorStrip_%d" % zi, Vector3(w, 0.012, 0.06), Vector3(0.0, 0.006, zp), _mat_ink_black)
		_add_box(z1, "CeilStrip_%d" % zi, Vector3(w, 0.018, 0.07), Vector3(0.0, CORRIDOR_H - 0.009, zp), _mat_ink_black)
		for sx: float in [-w * 0.5 + 0.06, w * 0.5 - 0.06]:
			_add_box(z1, "WallRib_%d" % zi, Vector3(0.10, CORRIDOR_H, 0.12), Vector3(sx, CORRIDOR_H * 0.5, zp), _mat_ink_black)

	# Longitudinal black floor guidelines
	for lx: float in [-1.3, 1.3]:
		_add_box(z1, "FloorGuide", Vector3(0.05, 0.012, l), Vector3(lx, 0.006, cz), _mat_ink_black)

	# Signature Black Darkness-Radiating Fluorescent Fixtures on the ceiling
	_add_black_fluorescent_fixture(z1, "BlackFluoro_01", Vector3(0.0, CORRIDOR_H, -2.4), 1.9, true, 5.0)
	_add_black_fluorescent_fixture(z1, "BlackFluoro_02", Vector3(0.0, CORRIDOR_H, -6.4), 1.9, true, 5.4)
	_add_black_fluorescent_fixture(z1, "BlackFluoro_03", Vector3(0.0, CORRIDOR_H, -10.6), 1.9, true, 5.0)

	# One inverted floor-recessed black fluorescent trough radiating darkness UPWARD
	_add_black_fluorescent_fixture(z1, "BlackFluoro_FloorInv", Vector3(0.85, 0.0, -8.5), 1.45, false, 3.6)

	# Upside-down doorframes mounted flush to the ceiling on alternating walls
	_add_upside_down_door(z1, "InvDoor_L1", Vector3(-w * 0.5 + 0.06, 0.0, -4.4), 90.0, CORRIDOR_H)
	_add_upside_down_door(z1, "InvDoor_R1", Vector3(w * 0.5 - 0.06, 0.0, -8.8), -90.0, CORRIDOR_H)
	_add_upside_down_door(z1, "InvDoor_L2", Vector3(-w * 0.5 + 0.06, 0.0, -12.2), 90.0, CORRIDOR_H)

	# Subtle wall self-illumination fill lights (so the pale walls glow while black tubes carve dark pools)
	for lz: float in [-2.0, -7.0, -12.0]:
		var wall_glow := OmniLight3D.new()
		wall_glow.light_color = Color(0.96, 0.96, 0.98)
		wall_glow.light_energy = 1.65
		wall_glow.omni_range = 9.5
		wall_glow.position = Vector3(0.0, 1.85, lz)
		z1.add_child(wall_glow)

	# Log 1 Monochrome Wall Plaque
	_add_box(z1, "Log1PlaqueBg", Vector3(0.05, 0.54, 1.48), Vector3(-w * 0.5 + 0.06, 1.55, -6.0), _mat_ink_black)
	_add_label(z1, "LOG 01 // u/Chaosraider98\n黑色荧光灯正在散播黑暗", Vector3(-w * 0.5 + 0.11, 1.56, -6.0), Vector3(0.0, 90.0, 0.0), 22, Color(0.98, 0.98, 1.0), Color(0.0, 0.0, 0.0))

# ------------------------------------------------------------------------------
# Zone 2: Upside-Down Monochrome House Living Room (Z: -14.0 -> -28.0)
# ------------------------------------------------------------------------------

func _build_zone2_upside_down_living_room() -> void:
	var z2 := Node3D.new()
	z2.name = "Zone2_UpsideDownHouseHall"
	_world_root.add_child(z2)

	var w := 10.6
	var l := 14.0
	var cz := -21.0

	# Entry & Exit partition walls framing the wide room
	for side_x: float in [-3.95, 3.95]:
		_add_box(z2, "NorthPartition", Vector3(2.7, LIVING_H, 0.26), Vector3(side_x, LIVING_H * 0.5, -14.0), _mat_wall_lit)
		_add_box(z2, "SouthPartition", Vector3(2.9, LIVING_H, 0.26), Vector3(side_x, LIVING_H * 0.5, -28.0), _mat_wall_lit)
	_add_box(z2, "EntryHeader", Vector3(5.4, LIVING_H - CORRIDOR_H + 0.15, 0.28), Vector3(0.0, CORRIDOR_H + (LIVING_H - CORRIDOR_H) * 0.5, -14.0), _mat_ink_black)
	_add_box(z2, "ExitHeader", Vector3(5.0, LIVING_H - HALL_H + 0.15, 0.28), Vector3(0.0, HALL_H + (LIVING_H - HALL_H) * 0.5, -28.0), _mat_ink_black)

	# Room shell
	_add_box(z2, "Floor", Vector3(w, 0.14, l), Vector3(0.0, -0.07, cz), _mat_floor_lit)
	_add_box(z2, "Ceiling", Vector3(w, 0.14, l), Vector3(0.0, LIVING_H + 0.07, cz), _mat_ceil_lit)
	_add_box(z2, "WallLeft", Vector3(0.2, LIVING_H, l), Vector3(-w * 0.5 - 0.1, LIVING_H * 0.5, cz), _mat_wall_lit)
	_add_box(z2, "WallRight", Vector3(0.2, LIVING_H, l), Vector3(w * 0.5 + 0.1, LIVING_H * 0.5, cz), _mat_wall_lit)

	# Inverted domestic living room rug bolted to the CEILING under the upside-down dining set
	_add_box(z2, "InvertedCeilingRugBorder", Vector3(5.4, 0.03, 4.4), Vector3(0.2, LIVING_H - 0.015, -21.2), _mat_ink_black)
	_add_box(z2, "InvertedCeilingRugInner", Vector3(4.8, 0.038, 3.8), Vector3(0.2, LIVING_H - 0.019, -21.2), _mat_wall_lit)
	_add_box(z2, "InvertedCeilingRugCore", Vector3(3.8, 0.044, 2.8), Vector3(0.2, LIVING_H - 0.022, -21.2), _mat_furniture_dark)

	# Floor plank grid lines (stark monochrome perspective)
	for xi in range(-4, 5):
		_add_box(z2, "FloorPlank_%d" % xi, Vector3(0.04, 0.012, l), Vector3(float(xi) * 1.15, 0.006, cz), _mat_ink_black)

	# Inverted baseboards along the CEILING of the living room
	for sx: float in [-w * 0.5 + 0.04, w * 0.5 - 0.04]:
		_add_box(z2, "LivingInvBaseboard", Vector3(0.07, 0.28, l), Vector3(sx, LIVING_H - 0.14, cz), _mat_ink_black)
		_add_box(z2, "LivingInvWainscotRail", Vector3(0.06, 0.10, l), Vector3(sx, LIVING_H - 1.28, cz), _mat_ink_black)

	# Upside-down domestic windows on both walls (pure black panes with stark white mullions)
	for sx: float in [-w * 0.5 + 0.05, w * 0.5 - 0.05]:
		for wz: float in [-18.2, -24.0]:
			var win := Node3D.new()
			win.position = Vector3(sx, LIVING_H - 1.65, wz)
			win.rotation_degrees = Vector3(0.0, 90.0 if sx < 0.0 else -90.0, 0.0)
			z2.add_child(win)
			_add_box(win, "WinVoidPane", Vector3(1.85, 1.95, 0.06), Vector3.ZERO, _mat_tube_void)
			_add_box(win, "WinFrameTop", Vector3(2.05, 0.12, 0.12), Vector3(0.0, 0.98, 0.03), _mat_ink_black)
			_add_box(win, "WinFrameBot", Vector3(2.15, 0.16, 0.16), Vector3(0.0, -0.98, 0.04), _mat_ink_black)
			_add_box(win, "WinMullionV", Vector3(0.07, 1.95, 0.09), Vector3(0.0, 0.0, 0.04), _mat_tube_frame)
			_add_box(win, "WinMullionH", Vector3(1.85, 0.07, 0.09), Vector3(0.0, 0.15, 0.04), _mat_tube_frame)

	# Floor-mounted upside-down chandelier / black light pillar rising from the center of the floor!
	_add_box(z2, "FloorChandelierStem", Vector3(0.14, 0.85, 0.14), Vector3(0.2, 0.425, -21.2), _mat_ink_black)
	_add_black_fluorescent_fixture(z2, "FloorInvertedFixture", Vector3(0.2, 0.85, -21.2), 1.65, false, 4.2)

	# Flanking ceiling black fluorescent tubes in the living room
	_add_black_fluorescent_fixture(z2, "LivingBlackFluoro_W", Vector3(-3.3, LIVING_H, -21.2), 1.8, true, 4.4)
	_add_black_fluorescent_fixture(z2, "LivingBlackFluoro_E", Vector3(3.5, LIVING_H, -21.2), 1.8, true, 4.4)

	# Balanced pale ambient fill lights in the wide room so inverted ceiling furniture is razor-clear
	for lpos: Vector3 in [Vector3(-2.4, 2.1, -17.5), Vector3(2.6, 2.1, -24.5), Vector3(0.0, 1.9, -21.0)]:
		var fill := OmniLight3D.new()
		fill.light_color = Color(0.96, 0.96, 0.98)
		fill.light_energy = 1.9
		fill.omni_range = 13.0
		fill.position = lpos
		z2.add_child(fill)

	# Log 3 Plaque near the upright observation desk
	_add_box(z2, "Log3Stand", Vector3(1.28, 0.46, 0.06), Vector3(-2.6, 1.25, -18.3), _mat_ink_black, Vector3(0.0, 26.0, 0.0))
	_add_label(z2, "LOG 03 // Log 2 消失了\n整间起居室都倒悬在头顶", Vector3(-2.57, 1.26, -18.25), Vector3(0.0, 26.0, 0.0), 20, Color(0.98, 0.98, 1.0), Color(0.0, 0.0, 0.0))

# ------------------------------------------------------------------------------
# Zone 3: Monochromatic House Hallway & The Core Door (Z: -28.0 -> -43.5)
# ------------------------------------------------------------------------------

func _build_zone3_house_hallway_and_core_door() -> void:
	var z3 := Node3D.new()
	z3.name = "Zone3_MonochromeHouseHallway"
	_world_root.add_child(z3)

	var w := 4.8
	var l := 15.6
	var cz := -35.8

	# Hallway shell
	_add_box(z3, "Floor", Vector3(w, 0.14, l), Vector3(0.0, -0.07, cz), _mat_floor_lit)
	_add_box(z3, "Ceiling", Vector3(w, 0.14, l), Vector3(0.0, HALL_H + 0.07, cz), _mat_ceil_lit)
	_add_box(z3, "WallLeft", Vector3(0.18, HALL_H, l), Vector3(-w * 0.5 - 0.09, HALL_H * 0.5, cz), _mat_wall_lit)
	_add_box(z3, "WallRight", Vector3(0.18, HALL_H, l), Vector3(w * 0.5 + 0.09, HALL_H * 0.5, cz), _mat_wall_lit)

	# Domestic hallway runner carpet (stark black border + pale negative center stripe)
	_add_box(z3, "RunnerOuter", Vector3(1.85, 0.016, l - 1.0), Vector3(0.0, 0.008, cz), _mat_ink_black)
	_add_box(z3, "RunnerInner", Vector3(1.45, 0.022, l - 1.4), Vector3(0.0, 0.011, cz), _mat_wall_lit)

	# Domestic wainscoting & inverted framed portraits along both walls
	for sx: float in [-w * 0.5 + 0.03, w * 0.5 - 0.03]:
		_add_box(z3, "HallWainscotTop", Vector3(0.06, 0.10, l), Vector3(sx, 1.15, cz), _mat_ink_black)
		_add_box(z3, "HallCeilBaseboard", Vector3(0.06, 0.22, l), Vector3(sx, HALL_H - 0.11, cz), _mat_ink_black)
		for pz: float in [-30.5, -34.2, -38.0]:
			# Inverted negative-photo frames on the residential hallway walls
			var froot := Node3D.new()
			froot.position = Vector3(sx + (0.04 if sx < 0.0 else -0.04), 2.15, pz)
			froot.rotation_degrees = Vector3(0.0, 90.0 if sx < 0.0 else -90.0, 0.0)
			z3.add_child(froot)
			_add_box(froot, "Frame", Vector3(0.95, 1.25, 0.05), Vector3.ZERO, _mat_ink_black)
			_add_box(froot, "Matte", Vector3(0.80, 1.10, 0.06), Vector3(0.0, 0.0, 0.01), _mat_wall_lit)
			# Abstract upside-down house/door silhouette inside frame
			_add_box(froot, "Silhouette", Vector3(0.46, 0.72, 0.07), Vector3(0.0, 0.08, 0.015), _mat_tube_void)

	# Black darkness-radiating ceiling lamps down the house hallway
	_add_black_fluorescent_fixture(z3, "HallBlackFluoro_01", Vector3(0.0, HALL_H, -31.0), 1.6, true, 4.6)
	_add_black_fluorescent_fixture(z3, "HallBlackFluoro_02", Vector3(0.0, HALL_H, -35.8), 1.6, true, 4.8)
	_add_black_fluorescent_fixture(z3, "HallBlackFluoro_03", Vector3(0.0, HALL_H, -40.2), 1.6, true, 5.2)

	# Log 5 Communicator Plaque
	_add_box(z3, "Log5Plaque", Vector3(0.05, 0.44, 1.24), Vector3(w * 0.5 - 0.06, 1.44, -32.4), _mat_ink_black)
	_add_label(z3, "LOG 05 // 语序失真\n她在门后叫我的名字", Vector3(w * 0.5 - 0.11, 1.45, -32.4), Vector3(0.0, -90.0, 0.0), 20, Color(0.98, 0.98, 1.0), Color(0.0, 0.0, 0.0))

	# --------------------------------------------------------------------------
	# THE CORE DOOR (Z = -43.3): Towering Upside-Down Pitch-Black Door + Negative Rim Halo
	# --------------------------------------------------------------------------
	var core := Node3D.new()
	core.name = "TheCoreDoor"
	core.position = Vector3(0.0, 0.0, -43.3)
	z3.add_child(core)

	# Stark pale end-wall surrounding the dark core doorway
	_add_box(core, "EndWallLeft", Vector3(1.55, HALL_H, 0.24), Vector3(-1.72, HALL_H * 0.5, 0.0), _mat_wall_lit)
	_add_box(core, "EndWallRight", Vector3(1.55, HALL_H, 0.24), Vector3(1.72, HALL_H * 0.5, 0.0), _mat_wall_lit)
	_add_box(core, "EndWallBottom", Vector3(2.1, 0.65, 0.24), Vector3(0.0, 0.325, 0.0), _mat_ink_black)

	# Blinding white negative crack / rim frame outlining the upside-down Core Door
	var dw := 1.92
	var dh := 3.22
	var door_cy := HALL_H - dh * 0.5  # flush against the ceiling!
	_add_box(core, "CoreRimBack", Vector3(dw + 0.24, dh + 0.18, 0.08), Vector3(0.0, door_cy, -0.26), _mat_core_rim)
	_add_box(core, "CoreOuterFrameL", Vector3(0.18, dh + 0.24, 0.28), Vector3(-dw * 0.5 - 0.16, door_cy, 0.04), _mat_ink_black)
	_add_box(core, "CoreOuterFrameR", Vector3(0.18, dh + 0.24, 0.28), Vector3(dw * 0.5 + 0.16, door_cy, 0.04), _mat_ink_black)
	_add_box(core, "CoreInvertedThreshold", Vector3(dw + 0.56, 0.22, 0.34), Vector3(0.0, HALL_H - dh - 0.11, 0.06), _mat_ink_black)

	# Pitch-black heavy inverted Core Door leaf (slightly ajar by 6 degrees to reveal stark white fissure)
	var leaf_pivot := Node3D.new()
	leaf_pivot.name = "CoreDoorLeafPivot"
	leaf_pivot.position = Vector3(dw * 0.5, door_cy, 0.04)
	leaf_pivot.rotation_degrees = Vector3(0.0, 6.5, 0.0)
	core.add_child(leaf_pivot)

	_add_box(leaf_pivot, "CoreDoorLeaf", Vector3(dw - 0.06, dh - 0.06, 0.12), Vector3(-dw * 0.5, 0.0, 0.0), _mat_tube_void)
	# Crisp white inverted recessed panels on the black Core Door
	_add_box(leaf_pivot, "CorePanelUpperL", Vector3(0.62, 0.92, 0.14), Vector3(-dw * 0.5 - 0.42, 0.78, 0.01), _mat_furniture_dark)
	_add_box(leaf_pivot, "CorePanelUpperR", Vector3(0.62, 0.92, 0.14), Vector3(-dw * 0.5 + 0.42, 0.78, 0.01), _mat_furniture_dark)
	_add_box(leaf_pivot, "CorePanelLowerL", Vector3(0.62, 1.32, 0.14), Vector3(-dw * 0.5 - 0.42, -0.58, 0.01), _mat_furniture_dark)
	_add_box(leaf_pivot, "CorePanelLowerR", Vector3(0.62, 1.32, 0.14), Vector3(-dw * 0.5 + 0.42, -0.58, 0.01), _mat_furniture_dark)
	# White hairline outline frames on panels so the black door reads with dramatic relief
	_add_box(leaf_pivot, "CoreCrossbarH", Vector3(dw - 0.18, 0.05, 0.14), Vector3(-dw * 0.5, 0.16, 0.02), _mat_tube_frame)
	_add_box(leaf_pivot, "CoreCrossbarV", Vector3(0.05, dh - 0.24, 0.14), Vector3(-dw * 0.5, 0.0, 0.02), _mat_tube_frame)
	# Inverted high-mounted glowing silver door handle on upper-left
	_add_box(leaf_pivot, "CoreHandlePlate", Vector3(0.09, 0.30, 0.06), Vector3(-dw + 0.22, 0.38, 0.09), _mat_silver_metal)
	_add_box(leaf_pivot, "CoreHandleLever", Vector3(0.24, 0.05, 0.10), Vector3(-dw + 0.32, 0.42, 0.12), _mat_silver_metal)

	# Radiating dark anti-light veil spilling forward from the Core Door
	_add_box(core, "CoreDarkSpill", Vector3(2.25, 3.2, 1.15), Vector3(0.0, 1.8, 0.62), _mat_dark_halo_outer)
	var core_neg := SpotLight3D.new()
	core_neg.light_negative = true
	core_neg.light_color = Color(1.0, 1.0, 1.0)
	core_neg.light_energy = 4.6
	core_neg.spot_range = 7.5
	core_neg.spot_angle = 44.0
	core_neg.position = Vector3(0.0, 2.2, 0.35)
	core_neg.rotation_degrees = Vector3(-12.0, 180.0, 0.0)
	core.add_child(core_neg)

	# Hallway pale wall-glow fill lights
	for lz: float in [-30.0, -35.5, -40.8]:
		var fill := OmniLight3D.new()
		fill.light_color = Color(0.96, 0.96, 0.98)
		fill.light_energy = 1.65
		fill.omni_range = 9.0
		fill.position = Vector3(0.0, 1.75, lz)
		z3.add_child(fill)

	# Log 7 Chilling Sign beside the Core Door
	_add_label(core, "CORE // LOG 07\n别怕，推开门进来见她（Mother）", Vector3(0.0, 0.28, 0.20), Vector3.ZERO, 20, Color(0.98, 0.98, 1.0), Color(0.0, 0.0, 0.0))

# ------------------------------------------------------------------------------
# Post-Spawn Negative Monochrome Styling & Ceiling Inversion for Manifest Objects
# ------------------------------------------------------------------------------

func _style_and_invert_manifest_objects() -> void:
	var ceiling_inverted_living := [
		"l15_inv_dining_table", "l15_inv_chair_w", "l15_inv_chair_e", "l15_inv_chair_n",
		"l15_inv_bookshelf", "l15_inv_floor_lamp", "l15_inv_bench", "l15_inv_plant", "l15_inv_bedside"
	]
	var pale_ids := ["l15_log1_papers", "l15_log3_papers", "l15_log5_papers", "l15_log7_book"]

	for oid in spawned_objects:
		var node: Node3D = spawned_objects[oid]
		if not is_instance_valid(node):
			continue
		var mat := _mat_furniture_pale if (oid in pale_ids) else _mat_furniture_dark
		_apply_monochrome_recursive(node, mat)

		if oid == "l15_entry_inv_cabinet":
			node.position.y = CORRIDOR_H
			node.rotation.z = PI
		elif oid == "l15_hall_inv_shelf":
			node.position.y = HALL_H
			node.rotation.z = PI
		elif oid in ceiling_inverted_living:
			node.position.y = LIVING_H
			node.rotation.z = PI

func _apply_monochrome_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	elif node is Light3D:
		# Invert any recipe lamp's built-in light into a negative darkness emitter!
		var l := node as Light3D
		l.light_negative = true
		l.light_color = Color(1.0, 1.0, 1.0)
		l.light_energy = minf(l.light_energy, 2.2)
	for child in node.get_children():
		_apply_monochrome_recursive(child, mat)
