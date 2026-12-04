extends "res://framework/level/AcademyLevelBase.gd"
class_name Level94MotionLevel
## Backrooms Level 94 — "Motion"（定格小镇与透明山浮空城）
## Built strictly on AcademyLevelBase declarative pipeline (Wikidot-faithful):
##   1. 1930s Stop-Motion Town (pastel handcrafted houses, central Almond Water Fountain,
##      vintage cars & Almond Milk Van, Broadcast Siren Poles, Night-time Animations entities)
##   2. Infinite Grass Hills (rolling hills, standalone Almond Water Tower, stray vintage car,
##      surreal open-air single wall with isolated furniture set)
##   3. The Castle of Transparent Mountain (translucent glass peak floating high above the hills,
##      multi-spire fairytale castle silhouette, plus brightly lit fun-house interior with
##      Ball Pit, Animation Studio miniature town replica, 1930s clockwork Robo-Men corridor,
##      and the Animated King's Throne Gate)

const HILL_ROOM_CENTER := Vector3(14.0, 4.2, -42.0)
const WATER_TOWER_CENTER := Vector3(-22.0, 6.2, -48.0)
const CASTLE_EXTERIOR_POS := Vector3(0.0, 26.0, -78.0)
const CASTLE_INTERIOR_ORIGIN := Vector3(0.0, 120.0, 0.0)

var _cam: Camera3D
var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _compat_fill: DirectionalLight3D
var _day_lights_root: Node3D
var _night_lights_root: Node3D
var _animations_root: Node3D
var _castle_interior_root: Node3D
var _siren_beacons: Array[MeshInstance3D] = []
var _window_panes: Array[MeshInstance3D] = []
var _current_lighting_mode := "day"

var _grain_noise_tex: NoiseTexture2D
var _mat_cache: Dictionary = {}

func define_level_manifest() -> Dictionary:
	var hr := HILL_ROOM_CENTER
	var ci := CASTLE_INTERIOR_ORIGIN
	return {
		"level_id": "backrooms_level_94",
		"title": "Level 94 · Motion（定格世界）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Zone 1: 1930s Stop-Motion Town architectural & recipe props
			{"id": "l94_almond_fountain_arch", "kind": "architectural", "catalog_id": "almond_water_fountain", "pos": Vector3(0.0, 0.0, 0.0), "yaw": 0.0, "zone": "定格小镇广场"},
			{"id": "l94_siren_pole_nw", "kind": "architectural", "catalog_id": "broadcast_siren_pole", "pos": Vector3(-9.5, 0.0, -8.5), "yaw": 0.4, "zone": "定格小镇广场"},
			{"id": "l94_siren_pole_se", "kind": "architectural", "catalog_id": "broadcast_siren_pole", "pos": Vector3(10.5, 0.0, 7.5), "yaw": -2.2, "zone": "定格小镇广场"},
			{"id": "l94_milk_van_arch", "kind": "architectural", "catalog_id": "vintage_milk_van_1930s", "pos": Vector3(-7.2, 0.0, 6.4), "yaw": 0.55, "zone": "定格小镇街道"},
			{"id": "l94_town_bench_e", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(6.8, 0.0, 2.2), "yaw": -PI * 0.42, "params": {"width": 1.9}, "material_preset": "oak_aged", "zone": "定格小镇广场"},
			{"id": "l94_town_bench_w", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-6.8, 0.0, -2.0), "yaw": PI * 0.45, "params": {"width": 1.9}, "material_preset": "oak_aged", "zone": "定格小镇广场"},
			{"id": "l94_milk_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(-5.0, 0.0, 7.8), "yaw": 0.3, "material_preset": "oak_aged", "zone": "定格小镇街道"},

			# Zone 2: Infinite Grass Hills (Water Tower + Surreal Open-Air Single-Wall Room)
			{"id": "l94_hill_water_tower", "kind": "architectural", "catalog_id": "almond_water_tower", "pos": WATER_TOWER_CENTER, "yaw": 0.25, "zone": "无尽绿草丘陵"},
			{"id": "l94_hill_single_wall", "kind": "architectural", "catalog_id": "open_air_single_wall", "pos": hr + Vector3(0.0, 0.0, -2.2), "yaw": 0.0, "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_dining_table", "kind": "recipe", "catalog_id": "dining_table", "pos": hr + Vector3(-1.3, 0.0, 0.2), "yaw": 0.12, "material_preset": "oak_aged", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_bench", "kind": "recipe", "catalog_id": "bench", "pos": hr + Vector3(-1.3, 0.0, 1.45), "yaw": 0.08, "params": {"width": 1.6}, "material_preset": "oak_aged", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_bed", "kind": "recipe", "catalog_id": "bed", "pos": hr + Vector3(1.85, 0.0, -0.55), "yaw": -0.15, "material_preset": "oak_aged", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_bookshelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": hr + Vector3(-2.4, 0.0, -1.7), "yaw": 0.0, "params": {"width": 1.6, "bays": 2, "shelves": 4}, "material_preset": "walnut_varnish", "zone": "无尽绿草丘陵·露天孤墙"},
			{"id": "l94_hill_floor_lamp", "kind": "recipe", "catalog_id": "floor_lamp", "pos": hr + Vector3(0.45, 0.0, -1.55), "yaw": 0.0, "material_preset": "brass_antique", "zone": "无尽绿草丘陵·露天孤墙"},

			# Zone 3: Castle of Transparent Mountain (Exterior Peak + Fun-House Studio Interior)
			{"id": "l94_transparent_mountain_castle", "kind": "architectural", "catalog_id": "castle_of_transparent_mountain", "pos": CASTLE_EXTERIOR_POS, "yaw": 0.0, "zone": "透明山浮空城·远景"},
			{"id": "l94_studio_counter", "kind": "recipe", "catalog_id": "work_counter", "pos": ci + Vector3(-4.2, 0.0, 1.2), "yaw": PI * 0.5, "material_preset": "oak_aged", "zone": "浮空城·动画工作室"},
			{"id": "l94_studio_bookshelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": ci + Vector3(-4.8, 0.0, -2.8), "yaw": PI * 0.5, "params": {"width": 2.0, "bays": 2, "shelves": 4}, "material_preset": "walnut_varnish", "zone": "浮空城·动画工作室"},
			{"id": "l94_studio_chalkboard", "kind": "recipe", "catalog_id": "chalkboard", "pos": ci + Vector3(-4.7, 0.0, 4.0), "yaw": PI * 0.5, "material_preset": "slate_honed", "zone": "浮空城·动画工作室"},
		],
		"interactables": [
			{
				"id": "l94_almond_fountain",
				"title": "中央杏仁水喷泉",
				"title_en": "Central Almond Water Fountain",
				"anchor_world": Vector3(0.0, 1.4, 2.8),
				"hotspots": [
					{
						"id": "l94_fountain_drink",
						"part_name": "涌泉水池",
						"part_name_en": "Almond Water Basin",
						"verb": "接取并检视杏仁水",
						"verb_en": "Collect & Inspect Almond Water",
						"world_pos": Vector3(0.0, 1.15, 2.8),
						"action_id": "collect_almond_water",
						"dialogue_id": "dlg_fountain_almond",
					},
					{
						"id": "l94_fountain_texture",
						"part_name": "石质池沿",
						"part_name_en": "Grainy Rim",
						"verb": "轻触定格黏土质感",
						"verb_en": "Inspect Stop-Motion Surface",
						"world_pos": Vector3(2.2, 1.0, 1.6),
						"action_id": "inspect_fountain_grain",
						"dialogue_id": "dlg_fountain_grain",
					},
				],
			},
			{
				"id": "l94_siren_pole",
				"title": "广播警报塔（Siren Pole）",
				"title_en": "Broadcast Siren Pole",
				"anchor_world": Vector3(-9.5, 1.8, -8.5),
				"hotspots": [
					{
						"id": "l94_siren_listen",
						"part_name": "高音号角喇叭",
						"part_name_en": "Broadcast Horn",
						"verb": "辨听卡通音乐节拍",
						"verb_en": "Listen to Cartoon Broadcast",
						"world_pos": Vector3(-9.5, 2.1, -8.5),
						"action_id": "check_siren_broadcast",
						"dialogue_id": "dlg_siren_day",
					},
					{
						"id": "l94_siren_toggle_night",
						"part_name": "昼夜时钟开关",
						"part_name_en": "Day/Night Cycle Switch",
						"verb": "切换昼夜光影（观测入夜警报）",
						"verb_en": "Toggle Day/Night Atmosphere",
						"world_pos": Vector3(-9.2, 1.35, -8.1),
						"action_id": "toggle_day_night",
						"dialogue_id": "dlg_siren_night_warning",
					},
				],
			},
			{
				"id": "l94_milk_van",
				"title": "1930s 杏仁奶送奶车",
				"title_en": "1930s Almond Milk Van",
				"anchor_world": Vector3(-7.2, 1.3, 6.4),
				"hotspots": [
					{
						"id": "l94_milk_van_cargo",
						"part_name": "车厢奶瓶木箱",
						"part_name_en": "Milk Crate Cargo",
						"verb": "清点杏仁奶补给",
						"verb_en": "Check Almond Milk Supply",
						"world_pos": Vector3(-6.4, 1.15, 7.1),
						"action_id": "inspect_milk_van",
						"dialogue_id": "dlg_milk_van_supply",
					},
				],
			},
			{
				"id": "l94_hill_floating_room",
				"title": "草丘露天孤墙与孤立家具",
				"title_en": "Open-Air Single Wall & Furniture Set",
				"anchor_world": hr + Vector3(0.0, 1.4, -0.8),
				"hotspots": [
					{
						"id": "l94_hill_room_notes",
						"part_name": "餐桌与孤立书架",
						"part_name_en": "Isolated Table & Shelf",
						"verb": "翻查流浪者遗留手记",
						"verb_en": "Read Wanderer Field Notes",
						"world_pos": hr + Vector3(-1.3, 0.95, 0.2),
						"action_id": "read_hill_notes",
						"dialogue_id": "dlg_hill_anomaly",
					},
					{
						"id": "l94_hill_look_castle",
						"part_name": "无顶窗框",
						"part_name_en": "Open-Air Window Frame",
						"verb": "透过单墙窗框仰望透明山",
						"verb_en": "Gaze at Transparent Mountain",
						"world_pos": hr + Vector3(0.0, 1.65, -2.0),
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
						"world_pos": ci + Vector3(0.0, 1.15, 1.5),
						"action_id": "inspect_miniature_town",
						"dialogue_id": "dlg_studio_miniature",
					},
					{
						"id": "l94_throne_gate",
						"part_name": "动画之王王座厅大门",
						"part_name_en": "Animated King's Throne Gate",
						"verb": "叩响试炼之门",
						"verb_en": "Approach the Animated King's Trial",
						"world_pos": ci + Vector3(0.0, 2.0, -7.8),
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
			{"id": "trg_hill_sightline", "how": "登上绿草丘陵触发", "source_id": "l94_hill_single_wall", "condition": "靠近草丘露天单面墙家具组", "dialogue_id": "dlg_castle_silhouette", "effect": "指引仰望悬浮于半透明玻璃山巅的浮空城"},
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
			{"id": "dlg_castle_silhouette", "speaker": "", "voice_profile": "resident", "text_zh": "抬头望去，一座半透明玻璃般的孤峰悬停在高空云雾间，山巅矗立着奇异的浮空城堡。", "text_en": "High above the rolling hills, a translucent glass mountain hovers in mid-air, crowned by a surreal floating castle."},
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
					{"pos": Vector3(-12.0, 0.0, -5.0), "action": "入夜音乐骤停后自西侧民居暗巷现身", "rule_tag": "L94-Night-Silence", "foreshadow_sec": 0.0, "dialogue_id": "dlg_siren_night_warning"},
					{"pos": Vector3(-4.5, 0.0, -2.5), "action": "抽搐步态逼近中央杏仁水喷泉（未躲避将触发袭击）", "rule_tag": "L94-Night-Silence", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_night_mistake"},
					{"pos": Vector3(5.2, 0.0, 3.8), "action": "沿广场东侧巡游搜寻非定格目标", "rule_tag": "L94-Night-Silence", "foreshadow_sec": 0.0, "dialogue_id": ""},
				],
			},
			{
				"actor_id": "robomen_guard",
				"actor_name": "发条机器人卫队 (Robo-Men)",
				"role": "guard",
				"waypoints": [
					{"pos": ci + Vector3(-1.8, 0.0, -3.5), "action": "在动画工作室与走廊交界处上弦巡视", "rule_tag": "L94-Castle-Clockwork", "foreshadow_sec": 0.0, "dialogue_id": ""},
					{"pos": ci + Vector3(1.8, 0.0, -5.8), "action": "在王座厅大门前交叉封锁走廊（强闯触发警报）", "rule_tag": "L94-Castle-Clockwork", "is_rule_mistake": true, "foreshadow_sec": 3.5, "dialogue_id": "dlg_robomen_warn"},
				],
			},
		],
	}

func _on_level_ready() -> void:
	_init_grain_texture()
	_world_env = find_child("WorldEnvironment", true, false) as WorldEnvironment
	_compat_fill = get_node_or_null("CompatibilityFillLight") as DirectionalLight3D

	_day_lights_root = Node3D.new()
	_day_lights_root.name = "DayLights"
	add_child(_day_lights_root)

	_night_lights_root = Node3D.new()
	_night_lights_root.name = "NightLights"
	add_child(_night_lights_root)

	_animations_root = Node3D.new()
	_animations_root.name = "AnimationsEntities"
	add_child(_animations_root)

	_castle_interior_root = Node3D.new()
	_castle_interior_root.name = "CastleInteriorFunHouse"
	_castle_interior_root.position = CASTLE_INTERIOR_ORIGIN
	add_child(_castle_interior_root)

	# Build all three iconic Backrooms Level 94 zones
	_build_infinite_grass_hills()
	_build_stop_motion_town()
	_build_hill_landmarks()
	_build_transparent_mountain_and_castle()
	_build_animations_entities()
	_build_castle_interior()
	_build_lighting_rig()

	# Setup main camera
	_cam = Camera3D.new()
	_cam.name = "Level94Camera"
	_cam.fov = 58.0
	_cam.near = 0.1
	_cam.far = 360.0
	add_child(_cam)
	_cam.current = true
	set_camera_view(Vector3(0.0, 4.2, 18.5), Vector3(0.0, 3.2, -10.0))

	# Default to cheerful, uncanny 1930s stop-motion daylight
	set_time_of_day("day")

func get_level_camera() -> Camera3D:
	return _cam

func get_player_position() -> Vector3:
	return _cam.global_position if is_instance_valid(_cam) else Vector3.ZERO

func set_camera_view(pos: Vector3, target: Vector3, fov := 58.0) -> void:
	if not is_instance_valid(_cam):
		return
	_cam.fov = fov
	_cam.look_at_from_position(pos, target, Vector3.UP)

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

## Switch between "day" (1930s stop-motion daylight), "night" (siren-silence danger + Animations),
## and "castle_interior" (surreal bright fun-house interior without grainy fog).
func set_time_of_day(mode: String) -> void:
	_current_lighting_mode = mode
	if not is_instance_valid(_world_env):
		return

	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()

	match mode:
		"night":
			sky_mat.sky_top_color = Color("060a18")
			sky_mat.sky_horizon_color = Color("18223d")
			sky_mat.ground_bottom_color = Color("050810")
			sky_mat.ground_horizon_color = Color("11192d")
			sky_mat.sun_angle_max = 18.0
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("24345c")
			env.ambient_light_energy = 0.52
			env.tonemap_exposure = 1.05
			env.adjustment_contrast = 1.14
			env.adjustment_saturation = 0.92
			env.fog_enabled = true
			env.fog_light_color = Color("131d36")
			env.fog_density = 0.0085
			env.fog_sky_affect = 0.35

			if is_instance_valid(_sun_light):
				_sun_light.light_color = Color("6e8cc8")
				_sun_light.light_energy = 0.55
				_sun_light.rotation_degrees = Vector3(-38.0, 145.0, 0.0)
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("1d2b4f")
				_compat_fill.light_energy = 0.22
			_day_lights_root.visible = false
			_night_lights_root.visible = true
			_animations_root.visible = true
			_set_window_glow(true)
			_set_siren_beacons(true)

		"castle_interior":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("efe6d5")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("fff5e4")
			env.ambient_light_energy = 0.44
			env.tonemap_exposure = 0.82
			env.adjustment_contrast = 1.06
			env.adjustment_saturation = 1.12
			env.fog_enabled = false

			if is_instance_valid(_sun_light):
				_sun_light.light_energy = 0.15
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("fff7e8")
				_compat_fill.light_energy = 0.16
			_day_lights_root.visible = false
			_night_lights_root.visible = false
			_animations_root.visible = false

		_:
			# "day": warm handcrafted 1930s stop-motion daylight
			sky_mat.sky_top_color = Color("5a9bd4")
			sky_mat.sky_horizon_color = Color("e8dec6")
			sky_mat.ground_bottom_color = Color("5e8048")
			sky_mat.ground_horizon_color = Color("cad7b4")
			sky_mat.sun_angle_max = 26.0
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("d8d6c8")
			env.ambient_light_energy = 0.48
			env.tonemap_exposure = 0.80
			env.adjustment_contrast = 1.08
			env.adjustment_saturation = 0.92
			env.fog_enabled = true
			env.fog_light_color = Color("dfd8c4")
			env.fog_density = 0.0024
			env.fog_sky_affect = 0.2

			if is_instance_valid(_sun_light):
				_sun_light.light_color = Color("fff1d4")
				_sun_light.light_energy = 1.12
				_sun_light.rotation_degrees = Vector3(-44.0, 32.0, 0.0)
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("dce8f5")
				_compat_fill.light_energy = 0.28
			_day_lights_root.visible = true
			_night_lights_root.visible = false
			_animations_root.visible = false
			_set_window_glow(false)
			_set_siren_beacons(false)

	_world_env.environment = env

func _set_window_glow(is_night: bool) -> void:
	for idx in _window_panes.size():
		var pane := _window_panes[idx]
		if not is_instance_valid(pane):
			continue
		var m := StandardMaterial3D.new()
		if is_night:
			var warm_lit := (idx % 3 != 0)
			m.albedo_color = Color("ffcf70") if warm_lit else Color("172133")
			if warm_lit:
				m.emission_enabled = true
				m.emission = Color("ffae42")
				m.emission_energy_multiplier = 2.0
		else:
			m.albedo_color = Color("5c758c")
			m.roughness = 0.22
			m.metallic = 0.15
		pane.material_override = m

func _set_siren_beacons(is_night: bool) -> void:
	for idx in _siren_beacons.size():
		var beacon := _siren_beacons[idx]
		if not is_instance_valid(beacon):
			continue
		var m := StandardMaterial3D.new()
		if is_night:
			var col := Color("ff2e3b") if idx % 2 == 0 else Color("2c82ff")
			m.albedo_color = col
			m.emission_enabled = true
			m.emission = col
			m.emission_energy_multiplier = 4.2
		else:
			m.albedo_color = Color("b86e5a")
			m.roughness = 0.45
		beacon.material_override = m

# ------------------------------------------------------------------------------
# Material & Procedural Grain Helpers (1930s handcrafted stop-motion clay look)
# ------------------------------------------------------------------------------
func _init_grain_texture() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.16
	noise.fractal_octaves = 3
	var grad := Gradient.new()
	grad.set_color(0, Color(0.84, 0.82, 0.78, 1.0))
	grad.set_color(1, Color(1.0, 0.99, 0.96, 1.0))
	_grain_noise_tex = NoiseTexture2D.new()
	_grain_noise_tex.width = 64
	_grain_noise_tex.height = 64
	_grain_noise_tex.seamless = true
	_grain_noise_tex.color_ramp = grad
	_grain_noise_tex.noise = noise

func _clay_mat(key: String, col: Color, roughness := 0.86, metallic := 0.0, use_grain := true) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	m.metallic = metallic
	if use_grain and _grain_noise_tex != null:
		m.albedo_texture = _grain_noise_tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(1.15, 1.15, 1.15)
	_mat_cache[key] = m
	return m

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, r_top: float, r_bot: float, height: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, segs := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bot
	mesh.height = height
	mesh.radial_segments = segs
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, scale_v := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	mi.mesh = mesh
	mi.position = pos
	mi.scale = scale_v
	mi.material_override = mat
	parent.add_child(mi)
	return mi

# ------------------------------------------------------------------------------
# Zone 2 Terrain: Infinite Grass Hills (Deterministic heightfield)
# ------------------------------------------------------------------------------
static func hill_height(x: float, z: float) -> float:
	var dist_town := Vector2(x, z).length()
	if dist_town < 24.0:
		return 0.0

	var town_blend := clampf((dist_town - 24.0) / 14.0, 0.0, 1.0)
	town_blend = town_blend * town_blend * (3.0 - 2.0 * town_blend)

	var h := 2.6 \
		+ sin(x * 0.055 + 0.4) * 3.1 \
		+ cos(z * 0.048 - 0.6) * 3.4 \
		+ sin((x + z) * 0.032) * 2.4 \
		+ cos((x - z * 0.8) * 0.085) * 1.1
	h = maxf(0.4, h) * town_blend

	# Smooth plateau for the Open-Air Single-Wall Room
	var d_room := Vector2(x - HILL_ROOM_CENTER.x, z - HILL_ROOM_CENTER.z).length()
	if d_room < 10.5:
		var t_r := clampf((10.5 - d_room) / 5.5, 0.0, 1.0)
		t_r = t_r * t_r * (3.0 - 2.0 * t_r)
		h = lerpf(h, HILL_ROOM_CENTER.y, t_r)

	# Smooth crest for the Almond Water Tower
	var d_wt := Vector2(x - WATER_TOWER_CENTER.x, z - WATER_TOWER_CENTER.z).length()
	if d_wt < 11.0:
		var t_w := clampf((11.0 - d_wt) / 5.5, 0.0, 1.0)
		t_w = t_w * t_w * (3.0 - 2.0 * t_w)
		h = lerpf(h, WATER_TOWER_CENTER.y, t_w)

	return h

func _build_infinite_grass_hills() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_span := 130.0
	var steps := 36
	var cell := (half_span * 2.0) / float(steps)

	for iz in steps:
		for ix in steps:
			var x0 := -half_span + float(ix) * cell
			var x1 := x0 + cell
			var z0 := -half_span + float(iz) * cell
			var z1 := z0 + cell

			var p00 := Vector3(x0, hill_height(x0, z0) - 0.06, z0)
			var p10 := Vector3(x1, hill_height(x1, z0) - 0.06, z0)
			var p01 := Vector3(x0, hill_height(x0, z1) - 0.06, z1)
			var p11 := Vector3(x1, hill_height(x1, z1) - 0.06, z1)

			st.set_uv(Vector2(x0 * 0.06, z0 * 0.06)); st.add_vertex(p00)
			st.set_uv(Vector2(x1 * 0.06, z0 * 0.06)); st.add_vertex(p10)
			st.set_uv(Vector2(x1 * 0.06, z1 * 0.06)); st.add_vertex(p11)

			st.set_uv(Vector2(x0 * 0.06, z0 * 0.06)); st.add_vertex(p00)
			st.set_uv(Vector2(x1 * 0.06, z1 * 0.06)); st.add_vertex(p11)
			st.set_uv(Vector2(x0 * 0.06, z1 * 0.06)); st.add_vertex(p01)

	st.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.name = "InfiniteGrassHills"
	terrain.mesh = st.commit()
	terrain.material_override = _clay_mat("grass_hills", Color("6e9c53"), 0.94, 0.0, true)
	add_child(terrain)

# ------------------------------------------------------------------------------
# Zone 1: 1930s Stop-Motion Town
# ------------------------------------------------------------------------------
func _build_stop_motion_town() -> void:
	var town := Node3D.new()
	town.name = "StopMotionTown"
	add_child(town)

	# Paved circular town plaza + radiating vintage asphalt streets
	var plaza_mat := _clay_mat("plaza_stone", Color("c9bfa9"), 0.88)
	var curb_mat := _clay_mat("plaza_curb", Color("dfd7c5"), 0.86)
	var road_mat := _clay_mat("vintage_road", Color("575552"), 0.90)

	_add_cyl(town, 13.5, 13.8, 0.14, Vector3(0.0, -0.05, 0.0), plaza_mat, Vector3.ZERO, 32)
	_add_cyl(town, 14.1, 14.3, 0.10, Vector3(0.0, -0.06, 0.0), curb_mat, Vector3.ZERO, 32)
	# Cross roads (North-South & East-West)
	_add_box(town, Vector3(6.8, 0.08, 48.0), Vector3(0.0, -0.07, 0.0), road_mat)
	_add_box(town, Vector3(48.0, 0.08, 6.8), Vector3(0.0, -0.07, 0.0), road_mat)

	# Road dashed center markings
	var dash_mat := _clay_mat("road_dash", Color("e6d8a3"), 0.82, 0.0, false)
	for i in range(-5, 6):
		if absf(float(i)) >= 4.0:
			_add_box(town, Vector3(0.22, 0.02, 1.8), Vector3(0.0, -0.02, float(i) * 4.2), dash_mat)
			_add_box(town, Vector3(1.8, 0.02, 0.22), Vector3(float(i) * 4.2, -0.02, 0.0), dash_mat)

	# 1. Central Almond Water Fountain
	_build_almond_fountain(town)

	# 2. 1930s-1950s Pastel Handcrafted Houses framing the square (leaving north sightline open to Castle!)
	var house_specs := [
		{"pos": Vector3(-16.5, 0.0, -11.5), "yaw": 34.0, "w": 6.4, "d": 5.4, "h": 4.4, "wall": Color("e9dfc8"), "roof": Color("b5584a"), "stories": 2, "awning": Color("d96b52")},
		{"pos": Vector3(16.5, 0.0, -11.0), "yaw": -34.0, "w": 6.8, "d": 5.2, "h": 4.8, "wall": Color("cde0d2"), "roof": Color("54636b"), "stories": 2, "awning": Color("538c72")},
		{"pos": Vector3(-19.5, 0.0, 1.5), "yaw": 84.0, "w": 6.0, "d": 5.0, "h": 3.8, "wall": Color("e5c989"), "roof": Color("7d483b"), "stories": 1, "awning": Color.TRANSPARENT},
		{"pos": Vector3(19.5, 0.0, 1.8), "yaw": -84.0, "w": 6.2, "d": 5.2, "h": 4.0, "wall": Color("c7d8e6"), "roof": Color("4f5b69"), "stories": 1, "awning": Color.TRANSPARENT},
		{"pos": Vector3(-15.5, 0.0, 14.5), "yaw": 142.0, "w": 6.4, "d": 5.2, "h": 4.2, "wall": Color("e3c2ba"), "roof": Color("6b4942"), "stories": 2, "awning": Color.TRANSPARENT},
		{"pos": Vector3(15.5, 0.0, 14.5), "yaw": -142.0, "w": 6.0, "d": 5.0, "h": 3.8, "wall": Color("efe5b8"), "roof": Color("9e5440"), "stories": 1, "awning": Color.TRANSPARENT},
		{"pos": Vector3(-12.5, 0.0, -21.5), "yaw": 12.0, "w": 5.6, "d": 4.8, "h": 3.6, "wall": Color("d6cbb8"), "roof": Color("7d4b40"), "stories": 1, "awning": Color.TRANSPARENT},
		{"pos": Vector3(13.0, 0.0, -21.0), "yaw": -14.0, "w": 5.8, "d": 4.8, "h": 3.9, "wall": Color("c9d9d5"), "roof": Color("5d6870"), "stories": 1, "awning": Color.TRANSPARENT},
	]
	for idx in house_specs.size():
		_build_stop_motion_house(town, idx, house_specs[idx])

	# 3. Broadcast Siren Poles (NW, SE, and North Road)
	_build_siren_pole(town, Vector3(-9.5, 0.0, -8.5), 22.0)
	_build_siren_pole(town, Vector3(10.5, 0.0, 7.5), -130.0)
	_build_siren_pole(town, Vector3(5.8, 0.0, -18.5), -15.0)

	# 4. 1930s Almond Milk Van & Vintage Sedan
	_build_milk_van(town, Vector3(-7.2, 0.0, 6.4), 32.0)
	_build_vintage_car(town, Vector3(8.5, 0.0, -5.2), -140.0, Color("8a3e3b"))

	# 5. Vintage Street Lamps & Handcrafted Clay Trees around the square
	var lamp_positions := [
		Vector3(-9.8, 0.0, 1.8), Vector3(9.8, 0.0, -1.8),
		Vector3(-2.8, 0.0, 11.2), Vector3(3.4, 0.0, -11.5),
	]
	for lp in lamp_positions:
		_build_street_lamp(town, lp)

	var tree_positions := [
		Vector3(-12.2, 0.0, -15.0), Vector3(12.2, 0.0, -15.2),
		Vector3(-14.5, 0.0, 8.2), Vector3(14.5, 0.0, 8.2),
	]
	for tp in tree_positions:
		_build_clay_tree(town, tp)

func _build_almond_fountain(parent: Node3D) -> void:
	var f := Node3D.new()
	f.name = "AlmondWaterFountain"
	parent.add_child(f)

	var stone := _clay_mat("fountain_stone", Color("ddd5c5"), 0.84)
	var trim := _clay_mat("fountain_trim", Color("c4baa7"), 0.80)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.76, 0.92, 0.94, 0.86)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.14
	water.metallic = 0.08
	water.emission_enabled = true
	water.emission = Color("a2dfe8")
	water.emission_energy_multiplier = 0.45

	# Stepped plinth & wide octagonal outer basin
	_add_cyl(f, 4.1, 4.3, 0.22, Vector3(0.0, 0.11, 0.0), trim, Vector3.ZERO, 8)
	_add_cyl(f, 3.6, 3.7, 0.85, Vector3(0.0, 0.62, 0.0), stone, Vector3.ZERO, 8)
	_add_cyl(f, 3.25, 3.25, 0.72, Vector3(0.0, 0.68, 0.0), water, Vector3.ZERO, 16)

	# Central pedestal & second bowl
	_add_cyl(f, 0.55, 0.78, 1.9, Vector3(0.0, 1.5, 0.0), stone, Vector3.ZERO, 12)
	_add_cyl(f, 1.85, 1.1, 0.45, Vector3(0.0, 2.35, 0.0), trim, Vector3.ZERO, 16)
	_add_cyl(f, 1.62, 1.62, 0.16, Vector3(0.0, 2.52, 0.0), water, Vector3.ZERO, 16)

	# Upper finial spire & almond-water jet
	_add_cyl(f, 0.28, 0.42, 1.25, Vector3(0.0, 3.15, 0.0), stone, Vector3.ZERO, 12)
	_add_sphere(f, 0.34, Vector3(0.0, 3.92, 0.0), trim)
	_add_cyl(f, 0.12, 0.22, 0.85, Vector3(0.0, 4.35, 0.0), water, Vector3.ZERO, 10)

	# Stylized stop-motion arcing water jets (8 arcs from upper bowl to lower basin)
	for i in 8:
		var ang := float(i) * TAU / 8.0
		for step in 5:
			var t := float(step + 1) / 5.5
			var r := 0.35 + t * 2.15
			var y := 4.45 - t * t * 3.35 + sin(t * PI) * 0.45
			_add_sphere(f, 0.11 + (1.0 - t) * 0.05, Vector3(cos(ang) * r, y, sin(ang) * r), water)

func _build_stop_motion_house(parent: Node3D, idx: int, spec: Dictionary) -> void:
	var h := Node3D.new()
	h.name = "StopMotionHouse_%d" % idx
	h.position = spec.pos
	h.rotation_degrees = Vector3(0.0, spec.yaw, 0.0)
	parent.add_child(h)

	var w: float = spec.w
	var d: float = spec.d
	var hh: float = spec.h
	var wall_mat := _clay_mat("house_wall_%d" % idx, spec.wall, 0.88)
	var roof_mat := _clay_mat("house_roof_%d" % idx, spec.roof, 0.84)
	var trim_mat := _clay_mat("house_trim", Color("f2ece0"), 0.82)
	var door_mat := _clay_mat("house_door", Color("6b4432"), 0.78)
	var shutter_mat := _clay_mat("house_shutter", Color("49665c"), 0.82)

	# Foundation & main body
	_add_box(h, Vector3(w + 0.3, 0.45, d + 0.3), Vector3(0.0, 0.22, 0.0), trim_mat)
	_add_box(h, Vector3(w, hh, d), Vector3(0.0, 0.45 + hh * 0.5, 0.0), wall_mat)

	# Pitched triangular prism roof
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(w + 0.8, 2.2, d + 0.8)
	roof.mesh = pm
	roof.position = Vector3(0.0, 0.45 + hh + 1.1, 0.0)
	roof.material_override = roof_mat
	h.add_child(roof)

	# Brick chimney
	_add_box(h, Vector3(0.75, 2.2, 0.75), Vector3(w * 0.28, 0.45 + hh + 1.5, -d * 0.15), _clay_mat("chimney", Color("9c4d3e"), 0.90))

	# Front porch, door & steps
	_add_box(h, Vector3(w * 0.56, 0.28, 1.5), Vector3(0.0, 0.32, d * 0.5 + 0.7), trim_mat)
	_add_box(h, Vector3(1.15, 2.15, 0.14), Vector3(0.0, 1.52, d * 0.5 + 0.02), door_mat)
	_add_box(h, Vector3(1.38, 2.32, 0.08), Vector3(0.0, 1.56, d * 0.5 - 0.01), trim_mat)

	# Porch awning or roof
	if spec.awning != Color.TRANSPARENT:
		var awn_mat := _clay_mat("awning_%d" % idx, spec.awning, 0.85, 0.0, false)
		_add_box(h, Vector3(w * 0.72, 0.18, 1.7), Vector3(0.0, 2.85, d * 0.5 + 0.85), awn_mat, Vector3(16.0, 0.0, 0.0))
	else:
		_add_box(h, Vector3(w * 0.58, 0.16, 1.55), Vector3(0.0, 2.95, d * 0.5 + 0.72), roof_mat, Vector3(8.0, 0.0, 0.0))
		for px: float in [-w * 0.24, w * 0.24]:
			_add_cyl(h, 0.09, 0.11, 2.5, Vector3(px, 1.65, d * 0.5 + 1.32), trim_mat, Vector3.ZERO, 10)

	# Shuttered windows (1st and optional 2nd floor)
	var rows := [1.85]
	if int(spec.stories) >= 2:
		rows.append(3.75)
	for ry in rows:
		for wx: float in [-w * 0.30, w * 0.30]:
			_add_box(h, Vector3(1.12, 1.24, 0.10), Vector3(wx, ry, d * 0.5 + 0.01), trim_mat)
			var pane := _add_box(h, Vector3(0.92, 1.04, 0.12), Vector3(wx, ry, d * 0.5 + 0.03), _clay_mat("win_day", Color("5c758c"), 0.25, 0.1, false))
			_window_panes.append(pane)
			# Shutters
			_add_box(h, Vector3(0.32, 1.16, 0.08), Vector3(wx - 0.68, ry, d * 0.5 + 0.04), shutter_mat)
			_add_box(h, Vector3(0.32, 1.16, 0.08), Vector3(wx + 0.68, ry, d * 0.5 + 0.04), shutter_mat)

	# Picket fence strip along front yard
	for fi in range(-3, 4):
		if fi == 0:
			continue
		_add_box(h, Vector3(0.14, 0.92, 0.08), Vector3(float(fi) * 0.85, 0.46, d * 0.5 + 2.2), trim_mat)
	_add_box(h, Vector3(2.2, 0.10, 0.07), Vector3(-1.7, 0.65, d * 0.5 + 2.2), trim_mat)
	_add_box(h, Vector3(2.2, 0.10, 0.07), Vector3(1.7, 0.65, d * 0.5 + 2.2), trim_mat)

func _build_siren_pole(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var sp := Node3D.new()
	sp.name = "SirenPole"
	sp.position = pos
	sp.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(sp)

	var metal := _clay_mat("siren_metal", Color("4d5359"), 0.58, 0.55)
	var horn_mat := _clay_mat("siren_horn", Color("8a9096"), 0.46, 0.62)
	var concrete := _clay_mat("siren_base", Color("9e9a92"), 0.90)

	# Concrete pedestal & tall tapered pole
	_add_cyl(sp, 0.52, 0.62, 0.7, Vector3(0.0, 0.35, 0.0), concrete, Vector3.ZERO, 8)
	_add_cyl(sp, 0.14, 0.24, 9.2, Vector3(0.0, 4.9, 0.0), metal, Vector3.ZERO, 12)
	# Crossbar & electrical box
	_add_box(sp, Vector3(1.8, 0.14, 0.14), Vector3(0.0, 8.6, 0.0), metal)
	_add_box(sp, Vector3(0.45, 0.68, 0.32), Vector3(0.24, 1.55, 0.0), metal)

	# Quad broadcast loudspeaker horns
	for i in 4:
		var ang := float(i) * PI * 0.5
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var rot := Vector3(0.0, -rad_to_deg(ang), -78.0)
		_add_cyl(sp, 0.44, 0.11, 0.85, Vector3(0.0, 9.25, 0.0) + dir * 0.42, horn_mat, rot, 12)

	# Top emergency beacon dome (glows red/blue at night)
	var beacon := _add_sphere(sp, 0.28, Vector3(0.0, 9.85, 0.0), _clay_mat("beacon_day", Color("b86e5a"), 0.45, 0.0, false))
	_siren_beacons.append(beacon)

func _build_milk_van(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var van := Node3D.new()
	van.name = "AlmondMilkVan1930s"
	van.position = pos
	van.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(van)

	var body_cream := _clay_mat("van_cream", Color("f2ebd9"), 0.72)
	var body_blue := _clay_mat("van_blue", Color("6c9ab5"), 0.70)
	var tire_mat := _clay_mat("tire_black", Color("26272a"), 0.88, 0.0, false)
	var whitewall := _clay_mat("whitewall", Color("ebe6dc"), 0.75, 0.0, false)
	var glass_mat := _clay_mat("car_glass", Color("4a6275"), 0.18, 0.25, false)
	var chrome := _clay_mat("chrome", Color("d2d6dc"), 0.25, 0.82, false)
	var milk_bottle := StandardMaterial3D.new()
	milk_bottle.albedo_color = Color("e8f5f7")
	milk_bottle.emission_enabled = true
	milk_bottle.emission = Color("bce8f0")
	milk_bottle.emission_energy_multiplier = 0.35

	# Cargo box + lower blue skirt
	_add_box(van, Vector3(1.95, 1.15, 3.0), Vector3(0.0, 1.55, -0.35), body_cream)
	_add_box(van, Vector3(2.02, 0.65, 3.05), Vector3(0.0, 0.78, -0.35), body_blue)
	# Rounded 1930s engine hood & cab
	_add_box(van, Vector3(1.65, 0.88, 1.35), Vector3(0.0, 0.92, 1.65), body_blue)
	_add_box(van, Vector3(1.78, 0.65, 0.16), Vector3(0.0, 1.68, 1.12), glass_mat)
	# Bumpers & round headlights
	_add_box(van, Vector3(2.05, 0.18, 0.22), Vector3(0.0, 0.48, 2.42), chrome)
	for hx: float in [-0.62, 0.62]:
		_add_sphere(van, 0.16, Vector3(hx, 0.95, 2.34), _clay_mat("headlight", Color("fff4cf"), 0.2, 0.0, false))

	# 4 whitewall wheels
	for wx: float in [-0.98, 0.98]:
		for wz: float in [-1.25, 1.45]:
			_add_cyl(van, 0.42, 0.42, 0.26, Vector3(wx, 0.42, wz), tire_mat, Vector3(0.0, 0.0, 90.0), 14)
			_add_cyl(van, 0.25, 0.25, 0.28, Vector3(wx, 0.42, wz), whitewall, Vector3(0.0, 0.0, 90.0), 14)

	# Rear open cargo display: crates of Almond Milk bottles!
	var crate_mat := _clay_mat("milk_crate", Color("966b43"), 0.85)
	_add_box(van, Vector3(1.4, 0.32, 0.65), Vector3(0.0, 0.72, -1.95), crate_mat)
	for bi in range(-2, 3):
		_add_cyl(van, 0.07, 0.09, 0.34, Vector3(float(bi) * 0.26, 0.96, -1.95), milk_bottle, Vector3.ZERO, 10)

func _build_vintage_car(parent: Node3D, pos: Vector3, yaw_deg: float, paint: Color) -> void:
	var car := Node3D.new()
	car.name = "VintageCar1930s"
	car.position = pos
	car.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(car)

	var body := _clay_mat("car_%s" % paint.to_html(false), paint, 0.62, 0.12)
	var tire_mat := _clay_mat("tire_black", Color("26272a"), 0.88, 0.0, false)
	var glass_mat := _clay_mat("car_glass", Color("4a6275"), 0.18, 0.25, false)
	var chrome := _clay_mat("chrome", Color("d2d6dc"), 0.25, 0.82, false)

	_add_box(car, Vector3(1.75, 0.72, 3.9), Vector3(0.0, 0.76, 0.0), body)
	_add_box(car, Vector3(1.52, 0.72, 1.85), Vector3(0.0, 1.42, -0.15), body)
	_add_box(car, Vector3(1.44, 0.52, 1.92), Vector3(0.0, 1.42, -0.15), glass_mat)
	_add_box(car, Vector3(1.85, 0.15, 0.18), Vector3(0.0, 0.45, 2.02), chrome)
	_add_box(car, Vector3(1.85, 0.15, 0.18), Vector3(0.0, 0.45, -2.02), chrome)
	for wx: float in [-0.88, 0.88]:
		for wz: float in [-1.25, 1.25]:
			_add_cyl(car, 0.38, 0.38, 0.24, Vector3(wx, 0.38, wz), tire_mat, Vector3(0.0, 0.0, 90.0), 14)

func _build_street_lamp(parent: Node3D, pos: Vector3) -> void:
	var lamp := Node3D.new()
	lamp.position = pos
	parent.add_child(lamp)
	var iron := _clay_mat("lamp_iron", Color("2d3338"), 0.55, 0.65)
	_add_cyl(lamp, 0.07, 0.12, 4.2, Vector3(0.0, 2.1, 0.0), iron, Vector3.ZERO, 10)
	var globe_mat := StandardMaterial3D.new()
	globe_mat.albedo_color = Color("fff1cc")
	globe_mat.emission_enabled = true
	globe_mat.emission = Color("ffd27d")
	globe_mat.emission_energy_multiplier = 1.6
	_add_sphere(lamp, 0.24, Vector3(0.0, 4.35, 0.0), globe_mat)

func _build_clay_tree(parent: Node3D, pos: Vector3) -> void:
	var t := Node3D.new()
	t.position = pos
	parent.add_child(t)
	var bark := _clay_mat("clay_bark", Color("6b4d38"), 0.92)
	var leaf := _clay_mat("clay_leaf", Color("578246"), 0.90)
	_add_cyl(t, 0.22, 0.34, 2.6, Vector3(0.0, 1.3, 0.0), bark, Vector3.ZERO, 10)
	_add_sphere(t, 1.45, Vector3(0.0, 3.2, 0.0), leaf)
	_add_sphere(t, 1.05, Vector3(0.85, 2.75, 0.45), leaf)
	_add_sphere(t, 1.0, Vector3(-0.75, 2.85, -0.35), leaf)

# ------------------------------------------------------------------------------
# Zone 2 Landmarks: Water Tower, Open-Air Single Wall, Stray Vintage Car
# ------------------------------------------------------------------------------
func _build_hill_landmarks() -> void:
	var hills := Node3D.new()
	hills.name = "HillLandmarks"
	add_child(hills)

	# 1. Independent Almond Water Tower on hilltop
	var wt := Node3D.new()
	wt.name = "AlmondWaterTower"
	wt.position = WATER_TOWER_CENTER
	hills.add_child(wt)

	var wood := _clay_mat("tower_wood", Color("8f6a49"), 0.88)
	var steel := _clay_mat("tower_steel", Color("586066"), 0.60, 0.55)
	var roof_m := _clay_mat("tower_roof", Color("5c6e75"), 0.78)
	var band_m := _clay_mat("tower_almond_band", Color("66b2c2"), 0.72, 0.0, false)

	# 4 braced legs
	var leg_offsets := [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(-1.6, 1.6), Vector2(1.6, 1.6)]
	for lo in leg_offsets:
		_add_cyl(wt, 0.16, 0.22, 8.8, Vector3(lo.x, 4.4, lo.y), steel, Vector3(lo.y * 2.2, 0.0, -lo.x * 2.2), 10)
	# Cross-bracing rings
	_add_box(wt, Vector3(3.6, 0.16, 0.16), Vector3(0.0, 3.2, 1.45), steel)
	_add_box(wt, Vector3(3.6, 0.16, 0.16), Vector3(0.0, 3.2, -1.45), steel)
	_add_box(wt, Vector3(0.16, 0.16, 3.6), Vector3(1.45, 3.2, 0.0), steel)
	_add_box(wt, Vector3(0.16, 0.16, 3.6), Vector3(-1.45, 3.2, 0.0), steel)
	# Central almond water riser pipe
	_add_cyl(wt, 0.34, 0.38, 8.6, Vector3(0.0, 4.3, 0.0), steel, Vector3.ZERO, 12)
	# Platform, wooden cylindrical tank, blue band & conical roof
	_add_cyl(wt, 2.9, 2.9, 0.28, Vector3(0.0, 8.7, 0.0), steel, Vector3.ZERO, 16)
	_add_cyl(wt, 2.45, 2.52, 4.2, Vector3(0.0, 10.9, 0.0), wood, Vector3.ZERO, 20)
	_add_cyl(wt, 2.54, 2.54, 0.65, Vector3(0.0, 10.9, 0.0), band_m, Vector3.ZERO, 20)
	_add_cyl(wt, 0.15, 2.95, 2.2, Vector3(0.0, 14.1, 0.0), roof_m, Vector3.ZERO, 20)

	# 2. Surreal Open-Air Single Room Wall + Vintage Rug on grass hilltop
	var sw := Node3D.new()
	sw.name = "OpenAirSingleWall"
	sw.position = HILL_ROOM_CENTER
	hills.add_child(sw)

	var wallpaper := _clay_mat("hill_wallpaper", Color("dfd2b2"), 0.86)
	var wainscot := _clay_mat("hill_wainscot", Color("9c7c58"), 0.82)
	var trim := _clay_mat("hill_trim", Color("f2ebe0"), 0.80)
	var rug := _clay_mat("hill_rug", Color("9e4b45"), 0.92)
	var frame := _clay_mat("hill_frame", Color("b89146"), 0.45, 0.65)
	var art := _clay_mat("hill_art", Color("4d758a"), 0.75, 0.0, false)

	# Floor rug laid directly over the green grass
	_add_box(sw, Vector3(6.8, 0.06, 4.8), Vector3(0.0, 0.03, 0.1), rug)
	# Single freestanding interior wall (with open window cutout effect: left, right, sill, header)
	_add_box(sw, Vector3(2.4, 3.4, 0.24), Vector3(-2.3, 1.7, -2.2), wallpaper)
	_add_box(sw, Vector3(2.4, 3.4, 0.24), Vector3(2.3, 1.7, -2.2), wallpaper)
	_add_box(sw, Vector3(2.2, 1.1, 0.24), Vector3(0.0, 0.55, -2.2), wallpaper)
	_add_box(sw, Vector3(2.2, 0.85, 0.24), Vector3(0.0, 2.98, -2.2), wallpaper)
	# Baseboard & crown molding
	_add_box(sw, Vector3(7.0, 0.26, 0.30), Vector3(0.0, 0.13, -2.2), wainscot)
	_add_box(sw, Vector3(7.1, 0.18, 0.32), Vector3(0.0, 3.42, -2.2), trim)
	# Empty open-air window frame
	_add_box(sw, Vector3(2.28, 0.12, 0.32), Vector3(0.0, 1.12, -2.2), trim)
	_add_box(sw, Vector3(2.28, 0.12, 0.32), Vector3(0.0, 2.54, -2.2), trim)
	_add_box(sw, Vector3(0.12, 1.48, 0.32), Vector3(-1.08, 1.83, -2.2), trim)
	_add_box(sw, Vector3(0.12, 1.48, 0.32), Vector3(1.08, 1.83, -2.2), trim)
	# Framed vintage painting hanging on the open-air wall
	_add_box(sw, Vector3(1.15, 0.88, 0.08), Vector3(2.25, 2.05, -2.04), frame)
	_add_box(sw, Vector3(0.96, 0.70, 0.09), Vector3(2.25, 2.05, -2.02), art)

	# 3. Stray vintage car parked randomly on the rolling grass hills
	var car_x := -6.5
	var car_z := -56.0
	var car_y := hill_height(car_x, car_z)
	_build_vintage_car(hills, Vector3(car_x, car_y, car_z), 52.0, Color("49757a"))

# ------------------------------------------------------------------------------
# Zone 3 Exterior: The Castle of Transparent Mountain
# ------------------------------------------------------------------------------
func _build_transparent_mountain_and_castle() -> void:
	var root := Node3D.new()
	root.name = "CastleOfTransparentMountain"
	root.position = CASTLE_EXTERIOR_POS
	add_child(root)

	# Translucent icy-glass floating mountain peak (inverted faceted crystal cone + upper summit)
	var glass_outer := StandardMaterial3D.new()
	glass_outer.albedo_color = Color(0.74, 0.90, 0.98, 0.46)
	glass_outer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_outer.roughness = 0.08
	glass_outer.metallic = 0.18
	glass_outer.rim_enabled = true
	glass_outer.rim = 0.65
	glass_outer.rim_tint = 0.85
	glass_outer.emission_enabled = true
	glass_outer.emission = Color("8ccbe8")
	glass_outer.emission_energy_multiplier = 0.35

	var glass_core := StandardMaterial3D.new()
	glass_core.albedo_color = Color(0.88, 0.96, 1.0, 0.68)
	glass_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_core.roughness = 0.12
	glass_core.emission_enabled = true
	glass_core.emission = Color("bfe7ff")
	glass_core.emission_energy_multiplier = 0.55

	# Main floating glass mountain mass (wide top plateau tapering to crystal point below)
	_add_cyl(root, 18.5, 1.2, 22.0, Vector3(0.0, -4.0, 0.0), glass_outer, Vector3.ZERO, 7)
	_add_cyl(root, 12.0, 0.6, 18.0, Vector3(0.0, -3.0, 0.0), glass_core, Vector3(0.0, 26.0, 0.0), 6)
	# Flanking crystal ridges & drifting shards beneath the mountain
	_add_cyl(root, 7.5, 0.4, 13.0, Vector3(-12.0, -2.5, 4.5), glass_outer, Vector3(6.0, 12.0, -8.0), 6)
	_add_cyl(root, 7.8, 0.5, 14.0, Vector3(12.5, -3.0, -3.5), glass_outer, Vector3(-5.0, -18.0, 9.0), 6)
	_add_cyl(root, 2.2, 0.2, 4.8, Vector3(-8.0, -15.5, 6.0), glass_core, Vector3(10.0, 0.0, 14.0), 5)
	_add_cyl(root, 1.8, 0.15, 4.2, Vector3(7.5, -16.8, -4.0), glass_core, Vector3(-8.0, 0.0, -12.0), 5)

	# Surreal Fairytale Floating Castle perched atop the glass mountain (Y = +7.0)
	var castle := Node3D.new()
	castle.name = "FloatingCastleSilhouette"
	castle.position = Vector3(0.0, 7.0, 0.0)
	root.add_child(castle)

	var c_stone := _clay_mat("castle_ivory", Color("d2c6b4"), 0.72, 0.04, false)
	var c_spire := _clay_mat("castle_spire", Color("2b4770"), 0.48, 0.18, false)
	var c_gold := _clay_mat("castle_gold", Color("e6bd5c"), 0.30, 0.72, false)
	var c_glow := StandardMaterial3D.new()
	c_glow.albedo_color = Color("fff3c4")
	c_glow.emission_enabled = true
	c_glow.emission = Color("ffda7a")
	c_glow.emission_energy_multiplier = 2.4

	# Curtain wall base & grand central keep
	_add_box(castle, Vector3(18.0, 6.5, 14.0), Vector3(0.0, 3.25, 0.0), c_stone)
	_add_box(castle, Vector3(10.5, 13.5, 9.5), Vector3(0.0, 6.75, -1.0), c_stone)
	# Central tall fairytale spire
	_add_cyl(castle, 3.2, 3.6, 8.5, Vector3(0.0, 17.5, -1.0), c_stone, Vector3.ZERO, 12)
	_add_cyl(castle, 0.15, 4.2, 9.5, Vector3(0.0, 26.2, -1.0), c_spire, Vector3.ZERO, 12)
	_add_sphere(castle, 0.65, Vector3(0.0, 31.2, -1.0), c_gold)

	# 4 Corner turrets with pointed blue spires & golden finials
	var corners := [
		Vector3(-9.0, 0.0, 6.8), Vector3(9.0, 0.0, 6.8),
		Vector3(-9.0, 0.0, -6.8), Vector3(9.0, 0.0, -6.8),
	]
	for cp in corners:
		_add_cyl(castle, 2.3, 2.5, 13.5, cp + Vector3(0.0, 6.75, 0.0), c_stone, Vector3.ZERO, 12)
		_add_cyl(castle, 0.12, 3.1, 7.2, cp + Vector3(0.0, 17.0, 0.0), c_spire, Vector3.ZERO, 12)
		_add_sphere(castle, 0.42, cp + Vector3(0.0, 20.8, 0.0), c_gold)

	# Glowing arched castle windows & grand front portal
	_add_box(castle, Vector3(3.6, 4.8, 0.5), Vector3(0.0, 2.4, 7.1), c_glow)
	for wx: float in [-4.5, 0.0, 4.5]:
		_add_box(castle, Vector3(1.2, 2.4, 0.4), Vector3(wx, 9.5, 3.9), c_glow)
	for wx: float in [-9.0, 9.0]:
		_add_box(castle, Vector3(0.95, 2.0, 0.4), Vector3(wx, 10.2, 9.2), c_glow)

# ------------------------------------------------------------------------------
# Night-Time Stop-Motion Entities ("Animations")
# ------------------------------------------------------------------------------
func _build_animations_entities() -> void:
	var specs := [
		{"pos": Vector3(-5.2, 0.0, -3.2), "yaw": 48.0, "col": Color("544a63"), "tilt": 14.0},
		{"pos": Vector3(5.6, 0.0, -4.0), "yaw": -35.0, "col": Color("694545"), "tilt": -16.0},
		{"pos": Vector3(-3.8, 0.0, 4.8), "yaw": 125.0, "col": Color("425c54"), "tilt": 11.0},
		{"pos": Vector3(6.8, 0.0, 4.2), "yaw": -135.0, "col": Color("6b5d3f"), "tilt": -12.0},
		{"pos": Vector3(0.8, 0.0, -7.8), "yaw": 8.0, "col": Color("4a4854"), "tilt": 18.0},
	]
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color("fffbe0")
	eye_mat.emission_enabled = true
	eye_mat.emission = Color("ffe98a")
	eye_mat.emission_energy_multiplier = 4.5

	for idx in specs.size():
		var s: Dictionary = specs[idx]
		var ent := Node3D.new()
		ent.name = "AnimationEntity_%d" % idx
		ent.position = s.pos
		ent.rotation_degrees = Vector3(0.0, s.yaw, 0.0)
		_animations_root.add_child(ent)

		var body_m := _clay_mat("anim_body_%d" % idx, s.col, 0.90)
		var head_m := _clay_mat("anim_head", Color("d8cdb8"), 0.88)

		# Jerky stop-motion puppet proportions: thin limbs, tilted oversized head, glowing eyes
		_add_cyl(ent, 0.11, 0.09, 0.95, Vector3(-0.22, 0.48, 0.0), body_m, Vector3(8.0, 0.0, -5.0), 10)
		_add_cyl(ent, 0.11, 0.09, 0.95, Vector3(0.22, 0.48, 0.0), body_m, Vector3(-10.0, 0.0, 6.0), 10)
		_add_cyl(ent, 0.28, 0.34, 0.92, Vector3(0.0, 1.32, 0.0), body_m, Vector3(0.0, 0.0, float(s.tilt) * 0.35), 10)
		# Outstretched jerky arms
		_add_cyl(ent, 0.08, 0.07, 0.95, Vector3(-0.48, 1.52, 0.25), body_m, Vector3(58.0, 0.0, 28.0), 8)
		_add_cyl(ent, 0.08, 0.07, 0.95, Vector3(0.48, 1.44, 0.32), body_m, Vector3(68.0, 0.0, -24.0), 8)
		# Oversized uncanny clay head + hollow bright eyes
		var head := _add_sphere(ent, 0.34, Vector3(0.0, 2.04, 0.04), head_m, Vector3(0.95, 1.15, 0.95))
		head.rotation_degrees = Vector3(0.0, 0.0, float(s.tilt))
		_add_sphere(ent, 0.065, Vector3(-0.11, 2.08, 0.32), eye_mat)
		_add_sphere(ent, 0.065, Vector3(0.11, 2.06, 0.32), eye_mat)

# ------------------------------------------------------------------------------
# Zone 3 Interior: Fun-House Ball Pit, Animation Studio, Robo-Men & Throne Gate
# ------------------------------------------------------------------------------
func _build_castle_interior() -> void:
	var r := _castle_interior_root

	# Bright surreal fun-house hall (14m wide x 7m high x 22m long, Z: -10..+12)
	var floor_w := _clay_mat("fh_floor_w", Color("f2ebd9"), 0.48, 0.0, false)
	var floor_b := _clay_mat("fh_floor_b", Color("334c6e"), 0.48, 0.0, false)
	var wall_m := _clay_mat("fh_wall", Color("e6d4b5"), 0.72, 0.0, false)
	var stripe_r := _clay_mat("fh_red", Color("d44942"), 0.55, 0.0, false)
	var stripe_y := _clay_mat("fh_yellow", Color("e8b948"), 0.55, 0.0, false)
	var stripe_b := _clay_mat("fh_blue", Color("4278b8"), 0.55, 0.0, false)

	# Checkered fun-house floor tiles
	for iz in range(-5, 6):
		for ix in range(-3, 4):
			var mat := floor_w if ((ix + iz) % 2 == 0) else floor_b
			_add_box(r, Vector3(2.0, 0.16, 2.0), Vector3(float(ix) * 2.0, -0.08, float(iz) * 2.0), mat)

	# Enclosed walls & ceiling
	_add_box(r, Vector3(14.4, 0.2, 22.4), Vector3(0.0, 6.8, 0.0), wall_m)
	_add_box(r, Vector3(0.3, 7.0, 22.4), Vector3(-6.9, 3.4, 0.0), wall_m)
	_add_box(r, Vector3(0.3, 7.0, 22.4), Vector3(6.9, 3.4, 0.0), wall_m)
	_add_box(r, Vector3(14.4, 7.0, 0.3), Vector3(0.0, 3.4, -10.8), wall_m)
	_add_box(r, Vector3(14.4, 7.0, 0.3), Vector3(0.0, 3.4, 10.8), wall_m)

	# Carnival-striped columns along the corridor
	for cz: float in [-6.5, -1.5, 3.5]:
		for cx: float in [-5.8, 5.8]:
			_add_cyl(r, 0.36, 0.36, 6.8, Vector3(cx, 3.4, cz), stripe_r if int(absf(cz)) % 2 == 0 else stripe_b, Vector3.ZERO, 14)

	# 1. Fun-House Ball Pit on the right side (X: +2.6..+6.0, Z: +0.5..+5.5)
	_add_box(r, Vector3(3.6, 0.72, 0.22), Vector3(4.2, 0.36, 0.4), stripe_r)
	_add_box(r, Vector3(3.6, 0.72, 0.22), Vector3(4.2, 0.36, 5.4), stripe_b)
	_add_box(r, Vector3(0.22, 0.72, 5.2), Vector3(2.5, 0.36, 2.9), stripe_y)
	_add_box(r, Vector3(0.22, 0.72, 5.2), Vector3(5.9, 0.36, 2.9), stripe_r)
	var ball_colors := [Color("e64949"), Color("f0c438"), Color("3c82d6"), Color("42b883"), Color("e87b35")]
	for bi in 42:
		var bx := 2.85 + float(bi % 6) * 0.54 + (0.14 if (bi / 6) % 2 == 1 else 0.0)
		var bz := 0.85 + float(bi / 6) * 0.62
		var by := 0.28 + (0.24 if (bi % 3 == 0) else 0.0)
		var bmat := _clay_mat("ball_%d" % (bi % 5), ball_colors[bi % 5], 0.24, 0.05, false)
		_add_sphere(r, 0.26, Vector3(bx, by, bz), bmat)

	# 2. Animation Studio Centerpiece: Miniature Stop-Motion Town Replica Table (at X: -0.6, Z: 2.0)
	var table_mat := _clay_mat("studio_table", Color("7a5538"), 0.58, 0.0, false)
	_add_box(r, Vector3(3.4, 0.14, 3.0), Vector3(-0.6, 0.92, 2.0), table_mat)
	for lx: float in [-2.1, 0.9]:
		for lz: float in [0.7, 3.3]:
			_add_box(r, Vector3(0.14, 0.92, 0.14), Vector3(lx, 0.46, lz), table_mat)
	# Miniature green felt & town plaza
	_add_box(r, Vector3(3.1, 0.06, 2.7), Vector3(-0.6, 1.02, 2.0), _clay_mat("mini_grass", Color("66994d"), 0.9, 0.0, false))
	_add_cyl(r, 0.75, 0.75, 0.08, Vector3(-0.6, 1.04, 2.0), _clay_mat("mini_plaza", Color("d4cbb6"), 0.85, 0.0, false), Vector3.ZERO, 16)
	# Tiny fountain, tiny pastel houses, tiny siren pole & tiny milk van on the model table!
	_add_cyl(r, 0.22, 0.24, 0.14, Vector3(-0.6, 1.13, 2.0), _clay_mat("mini_water", Color("7fd8e6"), 0.2, 0.0, false), Vector3.ZERO, 12)
	var mini_houses := [
		{"off": Vector3(-1.0, 0.0, -0.7), "c": Color("e9dfc8"), "r": Color("b5584a")},
		{"off": Vector3(0.95, 0.0, -0.65), "c": Color("cde0d2"), "r": Color("54636b")},
		{"off": Vector3(-1.05, 0.0, 0.65), "c": Color("e5c989"), "r": Color("7d483b")},
		{"off": Vector3(0.95, 0.0, 0.7), "c": Color("c7d8e6"), "r": Color("4f5b69")},
	]
	for mh_i in mini_houses.size():
		var mh: Dictionary = mini_houses[mh_i]
		var mp: Vector3 = Vector3(-0.6, 1.20, 2.0) + mh.off
		_add_box(r, Vector3(0.42, 0.32, 0.34), mp, _clay_mat("mh_w_%d" % mh_i, mh.c, 0.8, 0.0, false))
		var pr := MeshInstance3D.new()
		var pm := PrismMesh.new(); pm.size = Vector3(0.48, 0.20, 0.40)
		pr.mesh = pm; pr.position = mp + Vector3(0.0, 0.26, 0.0)
		pr.material_override = _clay_mat("mh_r_%d" % mh_i, mh.r, 0.8, 0.0, false)
		r.add_child(pr)
	# Stop-motion film camera on tripod aimed at the miniature table
	var cam_iron := _clay_mat("studio_cam", Color("25292e"), 0.45, 0.72, false)
	_add_cyl(r, 0.04, 0.05, 1.35, Vector3(-0.6, 0.68, 4.35), cam_iron, Vector3.ZERO, 8)
	_add_box(r, Vector3(0.38, 0.30, 0.52), Vector3(-0.6, 1.48, 4.35), cam_iron)
	_add_cyl(r, 0.14, 0.14, 0.14, Vector3(-0.6, 1.72, 4.22), cam_iron, Vector3(0.0, 0.0, 90.0), 12)
	_add_cyl(r, 0.14, 0.14, 0.14, Vector3(-0.6, 1.72, 4.48), cam_iron, Vector3(0.0, 0.0, 90.0), 12)

	# 3. 1930s Clockwork Robo-Men Guards flanking the corridor toward the Throne Gate
	_build_roboman(r, Vector3(-2.3, 0.0, -4.6), 24.0)
	_build_roboman(r, Vector3(2.3, 0.0, -4.6), -24.0)

	# 4. Grand Animated King's Throne Gate at Z = -10.5
	var gate_crimson := _clay_mat("throne_crimson", Color("96242b"), 0.52, 0.08, false)
	var gate_gold := _clay_mat("throne_gold", Color("e6bd56"), 0.28, 0.78, false)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color("fff5c2")
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("ffd966")
	bulb_mat.emission_energy_multiplier = 3.2

	# Arch frame, double doors, golden crown crest & theatrical stage bulbs
	_add_box(r, Vector3(5.6, 5.4, 0.45), Vector3(0.0, 2.7, -10.45), gate_gold)
	_add_box(r, Vector3(4.6, 4.7, 0.52), Vector3(0.0, 2.35, -10.42), gate_crimson)
	_add_box(r, Vector3(0.14, 4.7, 0.56), Vector3(0.0, 2.35, -10.38), gate_gold)
	# Giant golden crown emblem above the doors
	_add_box(r, Vector3(2.4, 0.55, 0.32), Vector3(0.0, 5.65, -10.22), gate_gold)
	for cx: float in [-0.95, 0.0, 0.95]:
		_add_cyl(r, 0.06, 0.34, 0.78, Vector3(cx, 6.22, -10.22), gate_gold, Vector3.ZERO, 6)
	for bx: float in [-2.4, -1.6, -0.8, 0.0, 0.8, 1.6, 2.4]:
		_add_sphere(r, 0.14, Vector3(bx, 5.22, -10.12), bulb_mat)

	# Bright fun-house interior ceiling lights
	for lz: float in [-6.5, 0.5, 5.5]:
		var pl := OmniLight3D.new()
		pl.position = Vector3(0.0, 5.6, lz)
		pl.light_color = Color("fff6e0")
		pl.light_energy = 1.35
		pl.omni_range = 16.0
		r.add_child(pl)

func _build_roboman(parent: Node3D, pos: Vector3, yaw_deg: float) -> void:
	var rm := Node3D.new()
	rm.name = "RoboMan1930s"
	rm.position = pos
	rm.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(rm)

	var tin := _clay_mat("robo_tin", Color("9ba5b0"), 0.34, 0.78, false)
	var joint := _clay_mat("robo_joint", Color("495057"), 0.52, 0.65, false)
	var brass := _clay_mat("robo_brass", Color("d4a44a"), 0.32, 0.80, false)
	var visor := StandardMaterial3D.new()
	visor.albedo_color = Color("ff4438")
	visor.emission_enabled = true
	visor.emission = Color("ff4438")
	visor.emission_energy_multiplier = 3.6

	# Legs & feet
	for lx: float in [-0.26, 0.26]:
		_add_box(rm, Vector3(0.24, 0.16, 0.42), Vector3(lx, 0.08, 0.06), joint)
		_add_cyl(rm, 0.12, 0.14, 0.88, Vector3(lx, 0.56, 0.0), tin, Vector3.ZERO, 12)
	# Cylindrical 1930s riveted torso + chest dial
	_add_cyl(rm, 0.44, 0.40, 1.05, Vector3(0.0, 1.48, 0.0), tin, Vector3.ZERO, 16)
	_add_cyl(rm, 0.18, 0.18, 0.08, Vector3(0.0, 1.55, 0.41), brass, Vector3(90.0, 0.0, 0.0), 12)
	# Accordion arms
	for ax: float in [-0.58, 0.58]:
		_add_sphere(rm, 0.15, Vector3(ax, 1.82, 0.0), joint)
		_add_cyl(rm, 0.10, 0.10, 0.78, Vector3(ax, 1.42, 0.12), tin, Vector3(18.0, 0.0, 0.0), 10)
	# Domed head, antenna & glowing red visor
	_add_cyl(rm, 0.26, 0.28, 0.32, Vector3(0.0, 2.18, 0.0), tin, Vector3.ZERO, 14)
	_add_sphere(rm, 0.26, Vector3(0.0, 2.34, 0.0), tin)
	_add_box(rm, Vector3(0.36, 0.11, 0.14), Vector3(0.0, 2.24, 0.24), visor)
	_add_cyl(rm, 0.02, 0.03, 0.34, Vector3(0.0, 2.74, 0.0), brass, Vector3.ZERO, 8)
	# Giant brass clockwork wind-up key on back
	_add_cyl(rm, 0.04, 0.04, 0.42, Vector3(0.0, 1.55, -0.55), brass, Vector3(90.0, 0.0, 0.0), 8)
	_add_box(rm, Vector3(0.55, 0.28, 0.06), Vector3(0.0, 1.55, -0.78), brass)

# ------------------------------------------------------------------------------
# Day & Night Lighting Rig
# ------------------------------------------------------------------------------
func _build_lighting_rig() -> void:
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "Level94SunMoon"
	_sun_light.shadow_enabled = true
	_sun_light.shadow_bias = 0.05
	add_child(_sun_light)

	# Night emergency lights: Red & Blue siren beacons + eerie aqua fountain glow + warm street lamps
	var siren_red := OmniLight3D.new()
	siren_red.position = Vector3(-9.5, 9.6, -8.5)
	siren_red.light_color = Color("ff3240")
	siren_red.light_energy = 7.5
	siren_red.omni_range = 24.0
	_night_lights_root.add_child(siren_red)

	var siren_blue := OmniLight3D.new()
	siren_blue.position = Vector3(10.5, 9.6, 7.5)
	siren_blue.light_color = Color("368cff")
	siren_blue.light_energy = 7.5
	siren_blue.omni_range = 24.0
	_night_lights_root.add_child(siren_blue)

	var fountain_night := OmniLight3D.new()
	fountain_night.position = Vector3(0.0, 2.8, 0.0)
	fountain_night.light_color = Color("7ce8f5")
	fountain_night.light_energy = 4.6
	fountain_night.omni_range = 16.0
	_night_lights_root.add_child(fountain_night)

	for lp in [Vector3(-9.8, 4.3, 1.8), Vector3(9.8, 4.3, -1.8), Vector3(0.0, 4.3, 11.2)]:
		var sl := OmniLight3D.new()
		sl.position = lp
		sl.light_color = Color("ffbe66")
		sl.light_energy = 2.4
		sl.omni_range = 14.0
		_night_lights_root.add_child(sl)
