extends "res://framework/level/AcademyLevelBase.gd"
class_name Level37SublimityLevel
## Backrooms Level 37 — "Sublimity" (崇高 / 泳池房 Poolrooms).
## Modular scene-first architecture built on AcademyLevelBase declarative pipeline.
## All architectural geometry is authored in `level_37.tscn` (via modular `rooms/*.tscn`,
## `parts/*.tscn`, and editor-live `@tool` `Level37ProceduralPools3D`). This script only
## declares the level manifest, resolves the Visitor camera, and tunes lightweight runtime
## Poolrooms atmosphere settings for OpenGL Compatibility clarity.

var _visitor: CharacterBody3D
var _override_cam: Camera3D


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_37",
		"title": "Level 37 · Sublimity（崇高 / 泳池房）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Core Poolrooms modular architectural structures (registered as architectural)
			{"id": "l37_main_pool_hall", "kind": "architectural", "catalog_id": "poolrooms_arched_hall", "pos": Vector3(0.0, 0.0, 0.0), "zone": "主泳池拱廊大厅"},
			{"id": "l37_skylight_atrium", "kind": "architectural", "catalog_id": "poolrooms_skylight_atrium", "pos": Vector3(0.0, 0.0, -15.0), "zone": "天窗中庭与深水井"},
			{"id": "l37_deep_plunge_basin", "kind": "architectural", "catalog_id": "poolrooms_deep_plunge", "pos": Vector3(0.0, -2.6, -15.0), "zone": "天窗中庭与深水井"},
			{"id": "l37_maze_canals", "kind": "architectural", "catalog_id": "poolrooms_nonsensical_canals", "pos": Vector3(15.0, 0.0, 0.0), "zone": "非欧几里得迷宫水道"},
			{"id": "l37_dead_end_stairs", "kind": "architectural", "catalog_id": "poolrooms_dead_end_stairs", "pos": Vector3(15.0, 0.0, -14.0), "zone": "死胡同盲梯与水滑梯室"},
			{"id": "l37_dark_corridor", "kind": "architectural", "catalog_id": "poolrooms_dark_transition", "pos": Vector3(29.0, 0.0, 0.0), "zone": "远端暗廊过渡带"},
			# Restrained catalog props keeping Level 37 sparse and sterile
			{"id": "l37_bench_east", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(7.1, 0.0, 3.2), "yaw": -PI * 0.5, "params": {"width": 1.8}, "material_preset": "linen_cream", "zone": "主泳池东侧干廊"},
			{"id": "l37_rules_booklet", "kind": "recipe", "catalog_id": "rules_booklet", "pos": Vector3(7.0, 0.46, 3.0), "yaw": -0.35, "material_preset": "leather_oxblood", "zone": "主泳池东侧干廊"},
			{"id": "l37_loose_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(7.05, 0.46, 3.5), "yaw": 0.22, "material_preset": "linen_cream", "zone": "主泳池东侧干廊"},
			{"id": "l37_lamp_east_mouth", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(8.5, 2.85, -1.6), "yaw": -PI * 0.5, "params": {"light_energy": 0.85}, "material_preset": "brass_antique", "zone": "迷宫水道入口"},
		],
		"interactables": [
			{
				"id": "l37_water_surface",
				"title": "微温青碧池水",
				"title_en": "Lukewarm Turquoise Water",
				"anchor_world": Vector3(0.0, 0.10, 2.4),
				"hotspots": [
					{
						"id": "l37_probe_water",
						"part_name": "浅水波纹",
						"part_name_en": "Shallow Ripples",
						"verb": "伸手探试水温与水流",
						"verb_en": "Test water temperature and current",
						"world_pos": Vector3(0.0, 0.10, 2.4),
						"action_id": "probe_lukewarm_water",
						"dialogue_id": "dlg_water_lukewarm",
					},
				],
			},
			{
				"id": "l37_ceramic_tile",
				"title": "无瑕白瓷砖柱",
				"title_en": "Pristine White Ceramic Pier",
				"anchor_world": Vector3(-5.6, 1.35, 2.8),
				"hotspots": [
					{
						"id": "l37_inspect_tile",
						"part_name": "方形白瓷与砖缝",
						"part_name_en": "Square Tiles & Grout",
						"verb": "近距离检查砖缝与釉面",
						"verb_en": "Inspect tile glaze and grout lines",
						"world_pos": Vector3(-5.6, 1.35, 2.8),
						"action_id": "inspect_ceramic_tiles",
						"dialogue_id": "dlg_tile_pristine",
					},
				],
			},
			{
				"id": "l37_endless_stairs",
				"title": "深水区无尽白瓷阶梯",
				"title_en": "Submerged Deep-Plunge Stairs",
				"anchor_world": Vector3(0.0, 0.25, -11.0),
				"hotspots": [
					{
						"id": "l37_probe_stairs",
						"part_name": "沉水阶梯",
						"part_name_en": "Submerged Steps",
						"verb": "俯身探查水下阶梯深度",
						"verb_en": "Gauge depth of submerged stairs",
						"world_pos": Vector3(0.0, 0.25, -11.0),
						"action_id": "probe_submerged_stairs",
						"dialogue_id": "dlg_stairs_depth",
					},
					{
						"id": "l37_mark_turnback",
						"part_name": "池沿折返记号",
						"part_name_en": "Coping Return Marker",
						"verb": "在浅水边缘记下折返方位",
						"verb_en": "Note return bearing on shallow edge",
						"world_pos": Vector3(1.8, 0.35, -10.5),
						"action_id": "mark_wading_turnback",
						"unlock_when": "stairs_probed",
						"dialogue_id": "dlg_stairs_marked",
					},
				],
			},
			{
				"id": "l37_dark_corridor_echo",
				"title": "远端暗廊水声回响点",
				"title_en": "Dark Corridor Echo Point",
				"anchor_world": Vector3(23.2, 1.20, 0.0),
				"hotspots": [
					{
						"id": "l37_listen_echo",
						"part_name": "幽暗水道口",
						"part_name_en": "Unlit Canal Mouth",
						"verb": "驻足辨听暗廊深处回声",
						"verb_en": "Listen to echoes from the unlit canal",
						"world_pos": Vector3(23.2, 1.20, 0.0),
						"action_id": "listen_dark_corridor",
						"dialogue_id": "dlg_dark_echo",
					},
				],
			},
			{
				"id": "l37_wanderer_notes",
				"title": "廊边干燥手记",
				"title_en": "Dry Arcade Field Notes",
				"anchor_world": Vector3(7.0, 0.65, 3.0),
				"hotspots": [
					{
						"id": "l37_read_notes",
						"part_name": "手写泳池房备忘",
						"part_name_en": "Poolrooms Memo",
						"verb": "翻阅前人留下的涉水备忘",
						"verb_en": "Read previous traveler's memo",
						"world_pos": Vector3(7.0, 0.65, 3.0),
						"action_id": "read_poolrooms_notes",
						"dialogue_id": "dlg_wanderer_memo",
					},
				],
			},
		],
		"triggers": [
			{"id": "trg_enter_sublimity", "how": "进入主拱廊大厅自动触发", "source_id": "l37_main_pool_hall", "condition": "首次踏入主泳池白瓷回廊", "dialogue_id": "dlg_entry_sublimity", "effect": "播放泳池房初见独白并开启静谧水声环境"},
			{"id": "trg_skylight_atrium", "how": "穿过北侧拱门触发", "source_id": "l37_skylight_atrium", "condition": "进入天窗深水井视野范围", "dialogue_id": "dlg_atrium_light", "effect": "呈现中庭天光与深水井色彩梯度提示"},
			{"id": "trg_submerged_stairs_depth", "how": "靠近深水阶梯边缘触发", "source_id": "l37_deep_plunge_basin", "condition": "步至深水井落差处", "dialogue_id": "dlg_stairs_depth", "effect": "提示水深骤增，需确认折返方位"},
			{"id": "trg_dark_corridor_echo", "how": "同行者接近东端暗廊前摇", "source_id": "l37_dark_corridor", "condition": "林澈走向无照明暗廊且未及时劝阻", "dialogue_id": "dlg_lin_dark_mistake", "effect": "4.5s 可视前摇：玩家按 Q/E 喊停，避免贸然涉入暗水区"},
		],
		"dialogues": [
			{"id": "dlg_entry_sublimity", "speaker": "", "voice_profile": "resident", "text_zh": "四周全是洁净得近乎失真的白色方瓷，齐膝深的青碧池水微微荡漾。没有人的脚步声，只有柔和的水波回响。", "text_en": "Pristine white square tiles stretch in every direction, ankle-to-knee deep in gently undulating turquoise water. Not a soul in sight—only soft ripples."},
			{"id": "dlg_water_lukewarm", "speaker": "", "voice_profile": "resident", "text_zh": "池水微温，清澈见底，几乎闻不到刺鼻的消毒水味。明明看不见进水口，水面却始终保持着缓慢而规律的微澜。", "text_en": "The water is lukewarm and crystal clear, with barely a hint of chlorine. No intake pipes are visible, yet the surface keeps a slow, steady ripple."},
			{"id": "dlg_tile_pristine", "speaker": "", "voice_profile": "resident", "text_zh": "每一块白瓷砖都完好无损，连水线附近的砖缝也找不到一丝水垢、青苔或裂纹，像是刚刚铺设完毕却从未对外开放。", "text_en": "Every white ceramic tile is spotless—not a speck of scale, moss, or a hairline crack even along the waterline, as if newly laid and never opened."},
			{"id": "dlg_atrium_light", "speaker": "林澈", "voice_profile": "resident", "text_zh": "抬头看中庭的天窗——光是从正上方漫射下来的，把深水池照成了另一层青绿色。这里安静得让人舍不得出声。", "text_en": "Look up at the atrium skylights—diffused daylight pours straight down, turning the deep basin a richer teal. It is almost too peaceful to speak."},
			{"id": "dlg_stairs_depth", "speaker": "", "voice_profile": "resident", "text_zh": "白瓷阶梯一级级沉入水底，越往下水流越显幽青。水下能看清至少八级台阶，再深处便只剩晃动的折射光网。", "text_en": "White ceramic steps descend one by one beneath the surface; the turquoise deepens with each tread until only shimmering caustic webs remain."},
			{"id": "dlg_stairs_marked", "speaker": "", "voice_profile": "resident", "text_zh": "记住了北侧拱门和东廊长椅的相对位置——在这种对称的白瓷空间里，多看一眼方位总没错。", "text_en": "Noted the bearing back to the north archway and the east bench—in a symmetrical tiled expanse like this, keeping a landmark matters."},
			{"id": "dlg_dark_echo", "speaker": "", "voice_profile": "resident", "text_zh": "东侧那条走廊没有天窗，光线在两道拱门后便骤然收暗。水滴落下的回声拖得很长，仿佛里面藏着更宽阔的暗水池。", "text_en": "The eastern passage has no skylight; daylight dies after two arches. Every water drop echoes far too long, hinting at a vast unlit basin beyond."},
			{"id": "dlg_wanderer_memo", "speaker": "", "voice_profile": "resident", "text_zh": "纸页写着简洁的字句：“留在有天光的浅水大厅里喘口气；遇到通向实墙的盲梯不必惊讶；绝不要在没有照明时走进全黑的暗廊。”", "text_en": "Brief handwriting reads: 'Rest in the sunlit shallow halls; pay no mind to stairs ending in blank walls; never enter the unlit dark corridors without light.'"},
			{"id": "dlg_lin_dark_mistake", "speaker": "林澈", "voice_profile": "resident", "text_zh": "那条暗廊里的水声听着很规律，像是前面还有一处大池子……我顺着墙边探进去看一眼。", "text_en": "The water echoes down that dark corridor sound steady, like another large pool ahead... I'll wade along the wall and take a look."},
		],
		"ai_routes": [
			{
				"actor_id": "lin_observer",
				"actor_name": "林澈 (Lin)",
				"role": "partner",
				"waypoints": [
					{"pos": Vector3(-6.8, 0.0, 2.5), "action": "沿主拱廊大厅干爽瓷砖走道前行并观察白瓷柱列", "rule_tag": "L37-Shallow", "foreshadow_sec": 0.0, "dialogue_id": "dlg_entry_sublimity"},
					{"pos": Vector3(0.0, 0.0, -9.8), "action": "驻足天窗深水井南侧回廊仰望顶部漫射天光", "rule_tag": "L37-Atrium", "foreshadow_sec": 0.0, "dialogue_id": "dlg_atrium_light"},
					{"pos": Vector3(15.0, 0.35, -10.5), "action": "沿迷宫水道北行查看死胡同白瓷盲梯与水滑梯", "rule_tag": "L37-Maze", "foreshadow_sec": 0.0, "dialogue_id": "dlg_tile_pristine"},
					{"pos": Vector3(23.5, 0.25, 0.0), "action": "受异常回声吸引准备独自涉入无照明暗廊（需玩家劝阻）", "rule_tag": "L37-DarkWater", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_lin_dark_mistake"},
				],
			},
		],
	}


func _on_level_ready() -> void:
	_tune_poolrooms_environment()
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


func set_camera_view(eye: Vector3, target: Vector3, fov_deg := 68.0) -> void:
	if not is_instance_valid(_override_cam):
		_override_cam = Camera3D.new()
		_override_cam.name = "Level37PreviewCamera"
		_override_cam.near = 0.08
		_override_cam.far = 160.0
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
	if action_id == "probe_submerged_stairs":
		unlocked_flags["stairs_probed"] = true


func _resolve_visitor() -> CharacterBody3D:
	if is_instance_valid(_visitor):
		return _visitor
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	return _visitor


func _tune_poolrooms_environment() -> void:
	if RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		var vp := get_viewport()
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024

	var world_env := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var e := world_env.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("d7eff1")
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("d8eef0")
		e.ambient_light_energy = 0.44
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 0.94
		e.tonemap_white = 3.5
		e.adjustment_enabled = true
		e.adjustment_brightness = 1.01
		e.adjustment_contrast = 1.07
		e.adjustment_saturation = 1.08
		e.fog_enabled = true
		e.fog_light_color = Color("cfe9ec")
		e.fog_density = 0.0045
		e.fog_aerial_perspective = 0.12

	var compat_fill := get_node_or_null("CompatibilityFillLight") as DirectionalLight3D
	if compat_fill != null:
		compat_fill.light_color = Color("e4f4f6")
		compat_fill.light_energy = 0.22
		compat_fill.rotation_degrees = Vector3(-68.0, -22.0, 0.0)
