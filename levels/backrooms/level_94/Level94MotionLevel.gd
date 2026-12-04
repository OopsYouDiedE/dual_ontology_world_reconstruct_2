extends "res://framework/level/AcademyLevelBase.gd"
class_name Level94MotionLevel
## Backrooms Level 94 — "Motion"（定格小镇、无尽草丘与透明山浮空城）
## Modular scene-first architecture built on AcademyLevelBase declarative pipeline.
## All architectural geometry is authored in `level_94.tscn` (via modular `rooms/*.tscn`,
## `parts/*.tscn`, crystal ascent stairs/ramp, and editor-live `@tool` `Level94ProceduralHills3D`).
## This script declares the level manifest, resolves the Visitor camera, and handles lightweight
## runtime atmosphere switching for OpenGL Compatibility clarity.

const TOWN_ORIGIN := Vector3(0.0, 0.0, 0.0)
const HILLS_ORIGIN := Vector3(0.0, 0.0, -24.0)
const CASTLE_ORIGIN := Vector3(0.0, 13.5, -64.0)
const CASTLE_FILTER_Z_THRESHOLD := -48.0
const CASTLE_FILTER_Y_MIN := 9.5
const CASTLE_FILTER_X_HALF := 16.0
const MATERIALS_SCRIPT := preload("res://levels/backrooms/level_94/parts/level94_materials.gd")

var _visitor: CharacterBody3D
var _override_cam: Camera3D
var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _compat_fill: DirectionalLight3D
var _film_filter_layer: CanvasLayer
var _film_grain_rect: ColorRect
var _vintage_filter_enabled := true
var _current_lighting_mode := "day"


func define_level_manifest() -> Dictionary:
	var hr := HILLS_ORIGIN + Vector3(2.8, 0.55, 0.8)
	var wt := HILLS_ORIGIN + Vector3(-7.4, 1.35, -6.2)
	var ci := CASTLE_ORIGIN
	return {
		"level_id": "backrooms_level_94",
		"title": "Level 94 · Motion（定格世界）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Zone 1: 1930s Stop-Motion Town Square (0, 0, 0)
			{"id": "l94_almond_fountain_arch", "kind": "architectural", "catalog_id": "almond_water_fountain", "pos": TOWN_ORIGIN, "yaw": 0.0, "zone": "定格小镇广场"},
			{"id": "l94_siren_pole_nw", "kind": "architectural", "catalog_id": "broadcast_siren_pole", "pos": Vector3(-6.2, 0.0, -8.2), "yaw": 0.4, "zone": "定格小镇广场"},
			{"id": "l94_siren_pole_se", "kind": "architectural", "catalog_id": "broadcast_siren_pole", "pos": Vector3(6.2, 0.0, 8.2), "yaw": -2.2, "zone": "定格小镇广场"},
			{"id": "l94_milk_van_arch", "kind": "architectural", "catalog_id": "vintage_milk_van_1930s", "pos": Vector3(-5.8, 0.0, 6.2), "yaw": 0.55, "zone": "定格小镇街道"},
			{"id": "l94_town_bench_e", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(6.0, 0.0, 0.4), "yaw": -PI * 0.5, "params": {"width": 1.9}, "material_preset": "oak_aged", "zone": "定格小镇广场"},
			{"id": "l94_town_bench_w", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-6.2, 0.0, -2.4), "yaw": PI * 0.5, "params": {"width": 1.9}, "material_preset": "oak_aged", "zone": "定格小镇广场"},
			{"id": "l94_milk_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(-4.6, 0.0, 7.2), "yaw": 0.3, "material_preset": "oak_aged", "zone": "定格小镇街道"},

			# Zone 2: Infinite Grass Hills & Open-Air Single-Wall Anomaly (0, 0, -24)
			{"id": "l94_hill_water_tower", "kind": "architectural", "catalog_id": "almond_water_tower", "pos": wt, "yaw": 0.25, "zone": "无尽绿草丘陵"},
			{"id": "l94_hill_single_wall", "kind": "architectural", "catalog_id": "open_air_single_wall", "pos": HILLS_ORIGIN + Vector3(2.8, 0.55, -0.75), "yaw": 0.0, "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_dining_table", "kind": "recipe", "catalog_id": "dining_table", "pos": hr + Vector3(-1.1, 0.0, 0.2), "yaw": 0.12, "material_preset": "oak_aged", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_bench", "kind": "recipe", "catalog_id": "bench", "pos": hr + Vector3(-1.1, 0.0, 1.3), "yaw": 0.08, "params": {"width": 1.6}, "material_preset": "oak_aged", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_bed", "kind": "recipe", "catalog_id": "bed", "pos": hr + Vector3(1.5, 0.0, -0.35), "yaw": -0.15, "material_preset": "oak_aged", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_bookshelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": hr + Vector3(-1.9, 0.0, -1.1), "yaw": 0.0, "params": {"width": 1.6, "bays": 2, "shelves": 4}, "material_preset": "walnut_varnish", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_floor_lamp", "kind": "recipe", "catalog_id": "floor_lamp", "pos": hr + Vector3(0.45, 0.0, -1.05), "yaw": 0.0, "material_preset": "brass_antique", "zone": "无尽绿草丘陵·露天孤墙"},

			# Zone 3: Castle of Transparent Mountain & Fun-House Studio (0, 13.5, -64)
			{"id": "l94_transparent_mountain_castle", "kind": "architectural", "catalog_id": "castle_of_transparent_mountain", "pos": ci, "yaw": 0.0, "zone": "透明山浮空城"},
			{"id": "l94_studio_counter", "kind": "recipe", "catalog_id": "work_counter", "pos": ci + Vector3(-4.4, 0.0, 2.9), "yaw": PI * 0.5, "material_preset": "oak_aged", "zone": "浮空城·动画工作室"},
			{"id": "l94_studio_bookshelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": ci + Vector3(-5.8, 0.0, -2.4), "yaw": PI * 0.5, "params": {"width": 2.0, "bays": 2, "shelves": 4}, "material_preset": "walnut_varnish", "zone": "浮空城·动画工作室"},
			{"id": "l94_studio_chalkboard", "kind": "recipe", "catalog_id": "chalkboard", "pos": ci + Vector3(-5.7, 0.0, 4.2), "yaw": PI * 0.5, "material_preset": "slate_honed", "zone": "浮空城·动画工作室"},
		],
		"interactables": [
			{
				"id": "l94_almond_fountain",
				"title": "中央杏仁水喷泉",
				"title_en": "Central Almond Water Fountain",
				"anchor_world": Vector3(0.0, 1.4, 2.4),
				"hotspots": [
					{
						"id": "l94_fountain_drink",
						"part_name": "涌泉水池",
						"part_name_en": "Almond Water Basin",
						"verb": "接取并检视杏仁水",
						"verb_en": "Collect & Inspect Almond Water",
						"world_pos": Vector3(0.0, 1.15, 2.4),
						"action_id": "collect_almond_water",
						"dialogue_id": "dlg_fountain_almond",
					},
					{
						"id": "l94_fountain_texture",
						"part_name": "石质池沿",
						"part_name_en": "Grainy Rim",
						"verb": "轻触定格黏土质感",
						"verb_en": "Inspect Stop-Motion Surface",
						"world_pos": Vector3(2.1, 1.0, 1.5),
						"action_id": "inspect_fountain_grain",
						"dialogue_id": "dlg_fountain_grain",
					},
				],
			},
			{
				"id": "l94_siren_pole",
				"title": "广播警报塔（Siren Pole）",
				"title_en": "Broadcast Siren Pole",
				"anchor_world": Vector3(-6.2, 1.8, -8.2),
				"hotspots": [
					{
						"id": "l94_siren_listen",
						"part_name": "高音号角喇叭",
						"part_name_en": "Broadcast Horn",
						"verb": "辨听卡通音乐节拍",
						"verb_en": "Listen to Cartoon Broadcast",
						"world_pos": Vector3(-6.2, 2.1, -8.2),
						"action_id": "check_siren_broadcast",
						"dialogue_id": "dlg_siren_day",
					},
					{
						"id": "l94_siren_toggle_night",
						"part_name": "昼夜时钟开关",
						"part_name_en": "Day/Night Cycle Switch",
						"verb": "切换昼夜光影（观测入夜警报）",
						"verb_en": "Toggle Day/Night Atmosphere",
						"world_pos": Vector3(-5.9, 1.35, -7.9),
						"action_id": "toggle_day_night",
						"dialogue_id": "dlg_siren_night_warning",
					},
				],
			},
			{
				"id": "l94_milk_van",
				"title": "1930s 杏仁奶送奶车",
				"title_en": "1930s Almond Milk Van",
				"anchor_world": Vector3(-5.8, 1.3, 6.2),
				"hotspots": [
					{
						"id": "l94_milk_van_cargo",
						"part_name": "车厢奶瓶木箱",
						"part_name_en": "Milk Crate Cargo",
						"verb": "清点杏仁奶补给",
						"verb_en": "Check Almond Milk Supply",
						"world_pos": Vector3(-5.1, 1.15, 6.8),
						"action_id": "inspect_milk_van",
						"dialogue_id": "dlg_milk_van_supply",
					},
				],
			},
			{
				"id": "l94_hill_floating_room",
				"title": "草丘露天孤墙与孤立家具",
				"title_en": "Open-Air Single Wall & Furniture Set",
				"anchor_world": hr + Vector3(0.0, 1.2, -0.4),
				"hotspots": [
					{
						"id": "l94_hill_room_notes",
						"part_name": "餐桌与孤立书架",
						"part_name_en": "Isolated Table & Shelf",
						"verb": "翻查流浪者遗留手记",
						"verb_en": "Read Wanderer Field Notes",
						"world_pos": hr + Vector3(-1.1, 0.95, 0.2),
						"action_id": "read_hill_notes",
						"dialogue_id": "dlg_hill_anomaly",
					},
					{
						"id": "l94_hill_look_castle",
						"part_name": "无顶窗框",
						"part_name_en": "Open-Air Window Frame",
						"verb": "透过单墙窗框仰望透明山",
						"verb_en": "Gaze at Transparent Mountain",
						"world_pos": HILLS_ORIGIN + Vector3(2.8, 2.0, -0.75),
						"action_id": "gaze_transparent_mountain",
						"dialogue_id": "dlg_castle_silhouette",
					},
				],
			},
			{
				"id": "l94_castle_studio_throne",
				"title": "浮空城·动画工作室与王座厅入口",
				"title_en": "Castle Studio & Animated King's Gate",
				"anchor_world": ci + Vector3(0.0, 1.5, -2.5),
				"hotspots": [
					{
						"id": "l94_studio_miniature",
						"part_name": "小镇微缩模型台",
						"part_name_en": "Miniature Town Replica",
						"verb": "检视定格小镇微缩沙盘",
						"verb_en": "Inspect Miniature Town Model",
						"world_pos": ci + Vector3(-4.4, 1.1, 2.9),
						"action_id": "inspect_miniature_town",
						"dialogue_id": "dlg_studio_miniature",
					},
					{
						"id": "l94_throne_gate",
						"part_name": "动画之王王座厅大门",
						"part_name_en": "Animated King's Throne Gate",
						"verb": "叩响试炼之门",
						"verb_en": "Approach the Animated King's Trial",
						"world_pos": ci + Vector3(0.0, 1.8, -9.6),
						"action_id": "approach_animated_king_gate",
						"unlock_when": "miniature_inspected",
						"dialogue_id": "dlg_throne_trial_gate",
					},
				],
			},
		],
		"triggers": [
			{"id": "trg_enter_town", "how": "进入小镇广场自动触发", "source_id": "l94_almond_fountain_arch", "condition": "首次抵达 Level 94 定格小镇", "dialogue_id": "dlg_town_arrival", "effect": "建立白天安全与欢快卡通广播基调"},
			{"id": "trg_nightfall_silence", "how": "广播音乐骤停触发", "source_id": "l94_siren_pole_nw", "condition": "天色转暗且广播塔停止播放", "dialogue_id": "dlg_night_mistake", "effect": "4.5s 静默前摇后 Animations 定格实体自街角涌出，须立即躲入民居"},
			{"id": "trg_hill_sightline", "how": "登上绿草丘陵触发", "source_id": "l94_hill_single_wall", "condition": "靠近草丘露天单面墙家具组", "dialogue_id": "dlg_castle_silhouette", "effect": "指引沿透明山登顶阶梯前往浮空城"},
			{"id": "trg_castle_robomen", "how": "穿越浮空城走廊触发", "source_id": "l94_studio_counter", "condition": "步入发条机器人巡逻区", "dialogue_id": "dlg_robomen_warn", "effect": "3.5s 发条咔嗒声前摇：提示避开发条机器人正面视线"},
		],
		"dialogues": [
			{"id": "dlg_town_arrival", "speaker": "", "voice_profile": "resident", "text_zh": "整座小镇像被老式胶片定格在 1930 年代——墙面带着手工黏土般的颗粒感，远处的警报塔正放着轻快的复古卡通曲。", "text_en": "The town looks frozen on 1930s film stock—grainy, handcrafted facades while distant siren poles play upbeat cartoon music."},
			{"id": "dlg_fountain_almond", "speaker": "", "voice_profile": "resident", "text_zh": "喷泉源源不断涌出清冽微甜的杏仁水。白天在这里补给很安全，但务必留意头顶的天色。", "text_en": "Cool, faintly sweet Almond Water flows from the fountain. Safe to resupply by daylight—just watch the sky."},
			{"id": "dlg_fountain_grain", "speaker": "", "voice_profile": "resident", "text_zh": "连飞溅的水滴都略微卡顿，像每秒十二帧的手工定格动画，触感却冰凉真实。", "text_en": "Even the water droplets stutter slightly like twelve-frames-per-second stop-motion, yet feel genuinely cold."},
			{"id": "dlg_siren_day", "speaker": "", "voice_profile": "resident", "text_zh": "广播塔的号角正循环播放着老式黑白卡通配乐。只要音乐还在响，街道上就见不到那些东西。", "text_en": "The siren horns loop cheerful vintage cartoon melodies. As long as the music plays, the streets stay safe."},
			{"id": "dlg_siren_night_warning", "speaker": "", "voice_profile": "resident", "text_zh": "音乐戛然而止了——铁塔顶端的警示灯开始交替闪烁。快找一栋空屋躲进去，千万别在夜里逗留街头！", "text_en": "The music cut off abruptly—warning beacons are pulsing atop the pole. Get inside a house before the Animations arrive!"},
			{"id": "dlg_milk_van_supply", "speaker": "", "voice_profile": "resident", "text_zh": "1930 年代涂装的送奶车驾驶室空无一人，后厢木箱里整齐码着数十瓶微凉的杏仁奶。", "text_en": "The 1930s milk van's cab is empty, yet its rear crates hold rows of chilled Almond Milk bottles."},
			{"id": "dlg_hill_anomaly", "speaker": "", "voice_profile": "resident", "text_zh": "无边无际的绿草丘陵上突兀立着一面室内壁纸墙，餐桌、床铺与立灯按客厅格局摆在草地上，没有任何屋顶。", "text_en": "A single wallpapered interior wall stands alone on the endless grass hills, complete with table, bed, and lamp under open sky."},
			{"id": "dlg_castle_silhouette", "speaker": "", "voice_profile": "resident", "text_zh": "抬头望去，一座半透明玻璃般的孤峰矗立在草丘北端，沿着水晶阶梯可以直抵山巅的奇异城堡。", "text_en": "Ahead at the north edge of the rolling hills, a translucent glass peak rises toward the surreal castle crowned atop it."},
			{"id": "dlg_studio_miniature", "speaker": "", "voice_profile": "resident", "text_zh": "城堡内部彻底失去了定格颗粒感，明亮得像一座诡异游乐屋。工作台上摆着整座小镇的微缩模型，连喷泉与送奶车都分毫不差。", "text_en": "Inside the castle, the grainy stop-motion haze vanishes into a bright fun-house. The workbench holds an exact miniature replica of the town below."},
			{"id": "dlg_throne_trial_gate", "speaker": "", "voice_profile": "resident", "text_zh": "巨大的王冠大门之后便是动画之王（Animated King）的王座厅。穿过这道门，就必须直面他的噩梦试炼。", "text_en": "Beyond these crowned doors lies the Animated King's throne room—and the nightmare trial awaiting anyone who enters."},
			{"id": "dlg_night_mistake", "speaker": "", "voice_profile": "resident", "text_zh": "广播彻底静默——僵硬扭曲的定格实体（Animations）正沿着广场边缘抽搐逼近，任何未躲入室内的目标都会立刻遭袭！", "text_en": "Dead silence from the sirens—jerky stop-motion Animations are converging around the square. Anyone still outside will be attacked!"},
			{"id": "dlg_robomen_warn", "speaker": "", "voice_profile": "resident", "text_zh": "走廊深处传来整齐的齿轮上弦声——1930 年代复古发条机器人（Robo-Men）正持械巡逻，趁它们转身时通过。", "text_en": "Rhythmic clockwork ticking echoes down the hall—1930s Robo-Men patrol the corridor toward the throne gate. Wait for their turn."},
		],
		"ai_routes": [
			{
				"actor_id": "animations_patrol",
				"actor_name": "定格实体群 (Animations)",
				"role": "entity",
				"waypoints": [
					{"pos": Vector3(-6.2, 0.0, -5.0), "action": "入夜音乐骤停后自西侧民居暗巷现身", "rule_tag": "L94-Night-Silence", "foreshadow_sec": 0.0, "dialogue_id": "dlg_siren_night_warning"},
					{"pos": Vector3(-3.5, 0.0, -2.5), "action": "抽搐步态逼近中央杏仁水喷泉（未躲避将触发袭击）", "rule_tag": "L94-Night-Silence", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_night_mistake"},
					{"pos": Vector3(4.5, 0.0, 3.8), "action": "沿广场东侧巡游搜寻非定格目标", "rule_tag": "L94-Night-Silence", "foreshadow_sec": 0.0, "dialogue_id": ""},
				],
			},
			{
				"actor_id": "robomen_guard",
				"actor_name": "发条机器人卫队 (Robo-Men)",
				"role": "guard",
				"waypoints": [
					{"pos": ci + Vector3(-2.4, 0.0, -3.5), "action": "在动画工作室与走廊交界处上弦巡视", "rule_tag": "L94-Castle-Clockwork", "foreshadow_sec": 0.0, "dialogue_id": ""},
					{"pos": ci + Vector3(2.4, 0.0, -6.5), "action": "在王座厅大门前交叉封锁走廊（强闯触发警报）", "rule_tag": "L94-Castle-Clockwork", "is_rule_mistake": true, "foreshadow_sec": 3.5, "dialogue_id": "dlg_robomen_warn"},
				],
			},
		],
	}


func _on_level_ready() -> void:
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	_world_env = find_child("WorldEnvironment", true, false) as WorldEnvironment
	_sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	_compat_fill = get_node_or_null("CompatibilityFillLight") as DirectionalLight3D
	_film_filter_layer = get_node_or_null("VintageFilmFilterLayer") as CanvasLayer
	if is_instance_valid(_film_filter_layer):
		_film_grain_rect = _film_filter_layer.get_node_or_null("GrainOverlay") as ColorRect
	_tune_motion_environment()
	_apply_handcrafted_material_grain()
	_update_vintage_filter_for_position(get_player_position())


func _process(_delta: float) -> void:
	var cam := get_level_camera()
	var sample_pos := cam.global_position if is_instance_valid(cam) else get_player_position()
	_update_vintage_filter_for_position(sample_pos)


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


func set_camera_view(pos: Vector3, target: Vector3, fov := 60.0) -> void:
	if not is_instance_valid(_override_cam):
		_override_cam = Camera3D.new()
		_override_cam.name = "Level94PreviewCamera"
		_override_cam.near = 0.08
		_override_cam.far = 360.0
		add_child(_override_cam)
	_override_cam.fov = fov
	_override_cam.look_at_from_position(pos, target, Vector3.UP)
	_override_cam.current = true
	_update_vintage_filter_for_position(pos)


func restore_visitor_camera() -> void:
	if is_instance_valid(_override_cam):
		_override_cam.current = false
	var cam := get_level_camera()
	if is_instance_valid(cam):
		cam.current = true
	_update_vintage_filter_for_position(get_player_position())


func is_position_in_castle(pos: Vector3) -> bool:
	return pos.z < CASTLE_FILTER_Z_THRESHOLD and pos.y >= CASTLE_FILTER_Y_MIN and absf(pos.x) <= CASTLE_FILTER_X_HALF


func set_vintage_filter_enabled(enabled: bool) -> void:
	_vintage_filter_enabled = enabled
	if is_instance_valid(_film_filter_layer):
		_film_filter_layer.visible = enabled
	if is_instance_valid(_film_grain_rect):
		_film_grain_rect.visible = enabled
		var sm := _film_grain_rect.material as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("filter_strength", 1.0 if enabled else 0.0)


func is_vintage_filter_enabled() -> bool:
	return _vintage_filter_enabled


func _update_vintage_filter_for_position(pos: Vector3) -> void:
	# Wikidot canon: inside the Transparent Mountain Castle, Level 94 loses its grainy cartoony effect.
	var should_enable := not is_position_in_castle(pos)
	if should_enable != _vintage_filter_enabled or (is_instance_valid(_film_filter_layer) and _film_filter_layer.visible != should_enable):
		set_vintage_filter_enabled(should_enable)


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"toggle_day_night":
			set_time_of_day("night" if _current_lighting_mode == "day" else "day")
		"inspect_miniature_town":
			unlocked_flags["miniature_inspected"] = true
		"collect_almond_water":
			unlocked_flags["has_almond_water"] = true
		"read_hill_notes":
			unlocked_flags["hill_notes_read"] = true


func set_time_of_day(mode: String) -> void:
	_current_lighting_mode = mode
	if not is_instance_valid(_world_env):
		return
	var env := _world_env.environment
	if env == null:
		env = Environment.new()
		_world_env.environment = env

	var sky := env.sky
	if sky == null:
		sky = Sky.new()
		env.sky = sky
	var sky_mat := sky.sky_material as ProceduralSkyMaterial
	if sky_mat == null:
		sky_mat = ProceduralSkyMaterial.new()
		sky.sky_material = sky_mat

	match mode:
		"night":
			sky_mat.sky_top_color = Color("0a1024")
			sky_mat.sky_horizon_color = Color("1f2c4d")
			sky_mat.ground_bottom_color = Color("070b14")
			sky_mat.ground_horizon_color = Color("162038")
			env.background_mode = Environment.BG_SKY
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("2b3c66")
			env.ambient_light_energy = 0.50
			env.tonemap_exposure = 1.02
			env.fog_enabled = true
			env.fog_light_color = Color("17223e")
			env.fog_density = 0.0065
			if is_instance_valid(_sun_light):
				_sun_light.light_color = Color("7a98d4")
				_sun_light.light_energy = 0.55
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("25365e")
				_compat_fill.light_energy = 0.24
		_:
			sky_mat.sky_top_color = Color("6aaee0")
			sky_mat.sky_horizon_color = Color("ece3cc")
			sky_mat.ground_bottom_color = Color("6b9c54")
			sky_mat.ground_horizon_color = Color("d4dec0")
			env.background_mode = Environment.BG_SKY
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("dfdacf")
			env.ambient_light_energy = 0.52
			env.tonemap_exposure = 0.90
			env.fog_enabled = true
			env.fog_light_color = Color("e5decb")
			env.fog_density = 0.0020
			if is_instance_valid(_sun_light):
				_sun_light.light_color = Color("fff2d6")
				_sun_light.light_energy = 1.15
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("dce9f7")
				_compat_fill.light_energy = 0.28


func _resolve_visitor() -> CharacterBody3D:
	if is_instance_valid(_visitor):
		return _visitor
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	return _visitor


func _tune_motion_environment() -> void:
	if RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		var vp := get_viewport()
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024


func _apply_handcrafted_material_grain() -> void:
	# Enhance matte handcrafted clay/flocked micro-roughness on town & grass hills only
	# (never on RoomTransparentCastle, so the castle interior stays crisp and glossy).
	var detail_maps: Dictionary = MATERIALS_SCRIPT.handcrafted_detail_textures()
	var detail_albedo: Texture2D = detail_maps.get("albedo")
	var detail_normal: Texture2D = detail_maps.get("normal")
	var seen: Dictionary = {}
	var roots: Array[Node] = [
		get_node_or_null("ArchRoot/RoomTownSquare"),
		get_node_or_null("ArchRoot/RoomGrassHills"),
		get_node_or_null("ArchRoot/TownFacadeRowComposite"),
		get_node_or_null("ArchRoot/HillLandmarkArrayComposite"),
		get_node_or_null("ProceduralHills"),
	]
	for root_node in roots:
		if root_node == null:
			continue
		_enhance_branch_materials(root_node, detail_albedo, detail_normal, seen)


func _enhance_branch_materials(node: Node, detail_albedo: Texture2D, detail_normal: Texture2D, seen: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			_enhance_matte_material(mi.material_override as StandardMaterial3D, detail_albedo, detail_normal, seen)
		if mi.mesh != null:
			for surf_idx in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(surf_idx)
				if mat is StandardMaterial3D:
					_enhance_matte_material(mat as StandardMaterial3D, detail_albedo, detail_normal, seen)
	for child in node.get_children():
		_enhance_branch_materials(child, detail_albedo, detail_normal, seen)


func _enhance_matte_material(mat: StandardMaterial3D, detail_albedo: Texture2D, detail_normal: Texture2D, seen: Dictionary) -> void:
	var rid_key := mat.get_instance_id()
	if seen.has(rid_key):
		return
	seen[rid_key] = true
	# Skip glass, almond water, metallic lamps/trim, and emissive lights
	if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	if mat.emission_enabled or mat.metallic > 0.25 or mat.roughness < 0.45:
		return
	mat.roughness = maxf(mat.roughness, 0.90)
	mat.metallic_specular = minf(mat.metallic_specular, 0.14)
	if detail_albedo != null and not mat.detail_enabled:
		mat.detail_enabled = true
		mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
		mat.detail_albedo = detail_albedo
		if detail_normal != null:
			mat.detail_normal = detail_normal
