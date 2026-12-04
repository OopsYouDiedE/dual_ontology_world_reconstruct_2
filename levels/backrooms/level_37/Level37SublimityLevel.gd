extends "res://framework/level/AcademyLevelBase.gd"
class_name Level37SublimityLevel
## Backrooms Level 37 — "Sublimity" (崇高 / 泳池房 Poolrooms).
## Strictly adheres to Wikidot Level 37 canon:
##   - Endless interconnected indoor pool complex clad in pristine, flawless white square ceramic tiles
##   - Clear, undulating lukewarm blue-green/turquoise water as the sole color contrast
##   - Three seamlessly connected iconic zones:
##       1. Main Arched Pool Hall (high semicircular arched colonnades, knee-deep shallow pool, submerged entry stairs)
##       2. Skylight Atrium & Deep Plunge (towering daylight skylight atrium, stepped descent into deep turquoise basin)
##       3. Nonsensical Corridors, Dead-End Stairs, Tile Chute & Dark Corridor Transition

const WATER_Y := 0.34
const SHALLOW_FLOOR_Y := 0.0
const DECK_Y := 0.52
const DEEP_FLOOR_Y := -2.60

var _cam: Camera3D
var _tile_dry_mat: StandardMaterial3D
var _tile_wet_mat: ShaderMaterial
var _tile_dark_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _deep_tint_mat: StandardMaterial3D
var _skylight_mat: StandardMaterial3D
var _beam_mat: ShaderMaterial
var _geometry_root: Node3D
var _lights_root: Node3D


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_37",
		"title": "Level 37 · Sublimity（崇高 / 泳池房）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Core Poolrooms architectural structures (registered as architectural)
			{"id": "l37_main_pool_hall", "kind": "architectural", "catalog_id": "poolrooms_arched_hall", "pos": Vector3(0.0, 0.0, -7.0), "zone": "主泳池拱廊大厅"},
			{"id": "l37_skylight_atrium", "kind": "architectural", "catalog_id": "poolrooms_skylight_atrium", "pos": Vector3(0.0, 0.0, -25.0), "zone": "天窗中庭与深水井"},
			{"id": "l37_deep_plunge_basin", "kind": "architectural", "catalog_id": "poolrooms_deep_plunge", "pos": Vector3(0.0, -2.6, -25.0), "zone": "天窗中庭与深水井"},
			{"id": "l37_maze_canals", "kind": "architectural", "catalog_id": "poolrooms_nonsensical_canals", "pos": Vector3(16.0, 0.0, -12.0), "zone": "非欧几里得迷宫水道"},
			{"id": "l37_dead_end_stairs", "kind": "architectural", "catalog_id": "poolrooms_dead_end_stairs", "pos": Vector3(16.4, 0.0, -8.5), "zone": "非欧几里得迷宫水道"},
			{"id": "l37_dark_corridor", "kind": "architectural", "catalog_id": "poolrooms_dark_transition", "pos": Vector3(27.5, 0.0, -16.5), "zone": "远端暗廊过渡带"},
			# Restrained catalog props keeping Level 37 sparse and sterile
			{"id": "l37_bench_west", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-8.4, 0.52, -3.6), "yaw": PI * 0.5, "params": {"width": 1.8}, "material_preset": "linen_cream", "zone": "主泳池西侧干廊"},
			{"id": "l37_rules_booklet", "kind": "recipe", "catalog_id": "rules_booklet", "pos": Vector3(-8.2, 0.98, -3.5), "yaw": 0.35, "material_preset": "leather_oxblood", "zone": "主泳池西侧干廊"},
			{"id": "l37_loose_papers", "kind": "recipe", "catalog_id": "loose_papers", "pos": Vector3(-8.35, 0.98, -4.0), "yaw": -0.22, "material_preset": "linen_cream", "zone": "主泳池西侧干廊"},
			{"id": "l37_lamp_east_mouth", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(9.3, 2.85, -14.4), "yaw": -PI * 0.5, "params": {"light_energy": 0.9}, "material_preset": "brass_antique", "zone": "迷宫水道入口"},
		],
		"interactables": [
			{
				"id": "l37_water_surface",
				"title": "微温青碧池水",
				"title_en": "Lukewarm Turquoise Water",
				"anchor_world": Vector3(0.0, 0.42, -3.8),
				"hotspots": [
					{
						"id": "l37_probe_water",
						"part_name": "浅水波纹",
						"part_name_en": "Shallow Ripples",
						"verb": "伸手探试水温与水流",
						"verb_en": "Test water temperature and current",
						"world_pos": Vector3(0.0, 0.42, -3.8),
						"action_id": "probe_lukewarm_water",
						"dialogue_id": "dlg_water_lukewarm",
					},
				],
			},
			{
				"id": "l37_ceramic_tile",
				"title": "无瑕白瓷砖柱",
				"title_en": "Pristine White Ceramic Pier",
				"anchor_world": Vector3(-6.4, 1.35, -7.2),
				"hotspots": [
					{
						"id": "l37_inspect_tile",
						"part_name": "方形白瓷与砖缝",
						"part_name_en": "Square Tiles & Grout",
						"verb": "近距离检查砖缝与釉面",
						"verb_en": "Inspect tile glaze and grout lines",
						"world_pos": Vector3(-6.4, 1.35, -7.2),
						"action_id": "inspect_ceramic_tiles",
						"dialogue_id": "dlg_tile_pristine",
					},
				],
			},
			{
				"id": "l37_endless_stairs",
				"title": "深水区无尽白瓷阶梯",
				"title_en": "Submerged Deep-Plunge Stairs",
				"anchor_world": Vector3(0.0, 0.45, -18.8),
				"hotspots": [
					{
						"id": "l37_probe_stairs",
						"part_name": "沉水阶梯",
						"part_name_en": "Submerged Steps",
						"verb": "俯身探查水下阶梯深度",
						"verb_en": "Gauge depth of submerged stairs",
						"world_pos": Vector3(0.0, 0.45, -18.8),
						"action_id": "probe_submerged_stairs",
						"dialogue_id": "dlg_stairs_depth",
					},
					{
						"id": "l37_mark_turnback",
						"part_name": "池沿折返记号",
						"part_name_en": "Coping Return Marker",
						"verb": "在浅水边缘记下折返方位",
						"verb_en": "Note return bearing on shallow edge",
						"world_pos": Vector3(1.4, 0.55, -18.0),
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
				"anchor_world": Vector3(23.2, 1.20, -16.5),
				"hotspots": [
					{
						"id": "l37_listen_echo",
						"part_name": "幽暗水道口",
						"part_name_en": "Unlit Canal Mouth",
						"verb": "驻足辨听暗廊深处回声",
						"verb_en": "Listen to echoes from the unlit canal",
						"world_pos": Vector3(23.2, 1.20, -16.5),
						"action_id": "listen_dark_corridor",
						"dialogue_id": "dlg_dark_echo",
					},
				],
			},
			{
				"id": "l37_wanderer_notes",
				"title": "廊边干燥手记",
				"title_en": "Dry Arcade Field Notes",
				"anchor_world": Vector3(-8.2, 1.05, -3.5),
				"hotspots": [
					{
						"id": "l37_read_notes",
						"part_name": "手写泳池房备忘",
						"part_name_en": "Poolrooms Memo",
						"verb": "翻阅前人留下的涉水备忘",
						"verb_en": "Read previous traveler's memo",
						"world_pos": Vector3(-8.2, 1.05, -3.5),
						"action_id": "read_poolrooms_notes",
						"dialogue_id": "dlg_wanderer_memo",
					},
				],
			},
		],
		"triggers": [
			{"id": "trg_enter_sublimity", "how": "进入主拱廊大厅自动触发", "source_id": "l37_main_pool_hall", "condition": "首次踏入齐膝浅水区", "dialogue_id": "dlg_entry_sublimity", "effect": "播放泳池房初见独白并开启静谧水声环境"},
			{"id": "trg_skylight_atrium", "how": "穿过北侧三联拱门触发", "source_id": "l37_skylight_atrium", "condition": "进入天窗中庭视野范围", "dialogue_id": "dlg_atrium_light", "effect": "呈现中庭天光与深水井色彩梯度提示"},
			{"id": "trg_submerged_stairs_depth", "how": "靠近深水阶梯边缘触发", "source_id": "l37_deep_plunge_basin", "condition": "步至深水井落差处", "dialogue_id": "dlg_stairs_depth", "effect": "提示水深骤增，需确认折返方位"},
			{"id": "trg_dark_corridor_echo", "how": "同行者接近东端暗廊前摇", "source_id": "l37_dark_corridor", "condition": "林澈走向无照明暗廊且未及时劝阻", "dialogue_id": "dlg_lin_dark_mistake", "effect": "4.5s 可视前摇：玩家按 Q/E 喊停，避免贸然涉入暗水区"},
		],
		"dialogues": [
			{"id": "dlg_entry_sublimity", "speaker": "", "voice_profile": "resident", "text_zh": "四周全是洁净得近乎失真的白色方瓷，齐膝深的青碧池水微微荡漾。没有人的脚步声，只有柔和的水波回响。", "text_en": "Pristine white square tiles stretch in every direction, ankle-to-knee deep in gently undulating turquoise water. Not a soul in sight—only soft ripples."},
			{"id": "dlg_water_lukewarm", "speaker": "", "voice_profile": "resident", "text_zh": "池水微温，清澈见底，几乎闻不到刺鼻的消毒水味。明明看不见进水口，水面却始终保持着缓慢而规律的微澜。", "text_en": "The water is lukewarm and crystal clear, with barely a hint of chlorine. No intake pipes are visible, yet the surface keeps a slow, steady ripple."},
			{"id": "dlg_tile_pristine", "speaker": "", "voice_profile": "resident", "text_zh": "每一块白瓷砖都完好无损，连水线附近的砖缝也找不到一丝水垢、青苔或裂纹，像是刚刚铺设完毕却从未对外开放。", "text_en": "Every white ceramic tile is spotless—not a speck of scale, moss, or a hairline crack even along the waterline, as if newly laid and never opened."},
			{"id": "dlg_atrium_light", "speaker": "林澈", "voice_profile": "resident", "text_zh": "抬头看中庭的天窗——光是从正上方漫射下来的，把深水池照成了另一层青绿色。这里安静得让人舍不得出声。", "text_en": "Look up at the atrium skylights—diffused daylight pours straight down, turning the deep basin a richer teal. It is almost too peaceful to speak."},
			{"id": "dlg_stairs_depth", "speaker": "", "voice_profile": "resident", "text_zh": "白瓷阶梯一级级沉入水底，越往下水流越显幽青。水下能看清至少八级台阶，再深处便只剩晃动的折射光网。", "text_en": "White ceramic steps descend one by one beneath the surface; the turquoise deepens with each tread until only shimmering caustic webs remain."},
			{"id": "dlg_stairs_marked", "speaker": "", "voice_profile": "resident", "text_zh": "记住了北侧三联拱门和西廊长椅的相对位置——在这种对称的白瓷空间里，多看一眼方位总没错。", "text_en": "Noted the bearing back to the triple arches and the west bench—in a symmetrical tiled expanse like this, keeping a landmark matters."},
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
					{"pos": Vector3(-2.2, 0.34, -4.5), "action": "涉水穿行主拱廊大厅并观察白瓷柱列", "rule_tag": "L37-Shallow", "foreshadow_sec": 0.0, "dialogue_id": "dlg_entry_sublimity"},
					{"pos": Vector3(-1.5, 0.34, -17.5), "action": "驻足天窗中庭入口仰望顶部漫射天光", "rule_tag": "L37-Atrium", "foreshadow_sec": 0.0, "dialogue_id": "dlg_atrium_light"},
					{"pos": Vector3(14.0, 0.34, -14.4), "action": "沿迷宫水道查看死胡同白瓷盲梯", "rule_tag": "L37-Maze", "foreshadow_sec": 0.0, "dialogue_id": "dlg_tile_pristine"},
					{"pos": Vector3(22.4, 0.34, -16.5), "action": "受异常回声吸引准备独自涉入无照明暗廊（需玩家劝阻）", "rule_tag": "L37-DarkWater", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_lin_dark_mistake"},
				],
			},
		],
	}


func _on_level_ready() -> void:
	_configure_poolrooms_environment()
	_build_materials()

	_geometry_root = Node3D.new()
	_geometry_root.name = "PoolroomsArchitecture"
	add_child(_geometry_root)

	_lights_root = Node3D.new()
	_lights_root.name = "PoolroomsLights"
	add_child(_lights_root)

	_build_main_arched_hall()
	_build_skylight_atrium_and_deep_plunge()
	_build_nonsensical_corridors_and_stairs()
	_build_water_planes()
	_build_lighting()

	_cam = Camera3D.new()
	_cam.name = "Level37Camera"
	_cam.fov = 66.0
	_cam.near = 0.1
	_cam.far = 140.0
	add_child(_cam)
	_cam.look_at_from_position(Vector3(-4.2, 2.35, 1.2), Vector3(0.4, 1.5, -14.0), Vector3.UP)
	_cam.current = true


func get_level_camera() -> Camera3D:
	return _cam


func get_player_position() -> Vector3:
	return _cam.global_position if is_instance_valid(_cam) else Vector3.ZERO


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id == "probe_submerged_stairs":
		unlocked_flags["stairs_probed"] = true


# ------------------------------------------------------------------------------
# Environment & Procedural Materials (Pristine White Ceramic + Turquoise Water)
# ------------------------------------------------------------------------------

func _configure_poolrooms_environment() -> void:
	var world_env := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var e := world_env.environment
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color("d7eff1")
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color("d8eef0")
		e.ambient_light_energy = 0.46
		e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		e.tonemap_exposure = 0.90
		e.tonemap_white = 3.2
		e.adjustment_enabled = true
		e.adjustment_brightness = 1.02
		e.adjustment_contrast = 1.07
		e.adjustment_saturation = 1.08
		e.fog_enabled = true
		e.fog_light_color = Color("cfe9ec")
		e.fog_density = 0.0055
		e.fog_aerial_perspective = 0.15

	# Soften default compatibility fill light so skylight directionality & dark corridor falloff read cleanly
	var compat_fill := get_node_or_null("CompatibilityFillLight") as DirectionalLight3D
	if compat_fill != null:
		compat_fill.light_color = Color("e4f4f6")
		compat_fill.light_energy = 0.24
		compat_fill.rotation_degrees = Vector3(-68.0, -22.0, 0.0)


func _make_tile_textures() -> Dictionary:
	const SIZE := 128
	const TILES := 4
	const CELL := SIZE / TILES # 32 px per tile
	const GROUT := 2           # crisp clean grout line width

	var albedo_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var normal_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

	var tile_white := Color(0.965, 0.980, 0.988, 1.0)
	var tile_bevel := Color(0.905, 0.935, 0.950, 1.0)
	var grout_col := Color(0.680, 0.745, 0.785, 1.0)

	for y in SIZE:
		var ly := y % CELL
		for x in SIZE:
			var lx := x % CELL
			var in_grout_x := lx < GROUT or lx >= CELL - 1
			var in_grout_y := ly < GROUT or ly >= CELL - 1
			if in_grout_x or in_grout_y:
				albedo_img.set_pixel(x, y, grout_col)
				normal_img.set_pixel(x, y, Color(0.5, 0.5, 1.0, 1.0))
			else:
				var dx_min := mini(lx - GROUT, (CELL - 2) - lx)
				var dy_min := mini(ly - GROUT, (CELL - 2) - ly)
				var edge_d := mini(dx_min, dy_min)
				var col := tile_white
				var nx := 0.0
				var ny := 0.0
				if edge_d < 2:
					var t := float(edge_d) / 2.0
					col = tile_bevel.lerp(tile_white, t)
					if lx - GROUT < 2:
						nx = -0.35 * (1.0 - t)
					elif (CELL - 2) - lx < 2:
						nx = 0.35 * (1.0 - t)
					if ly - GROUT < 2:
						ny = -0.35 * (1.0 - t)
					elif (CELL - 2) - ly < 2:
						ny = 0.35 * (1.0 - t)
				# Subtle per-tile micro variation (< 1.2%) to keep pristine ceramic alive without looking dirty
				var tx := int(x / CELL)
				var ty := int(y / CELL)
				var micro := float(((tx * 7 + ty * 13) % 5) - 2) * 0.004
				col = Color(
					clampf(col.r + micro, 0.0, 1.0),
					clampf(col.g + micro, 0.0, 1.0),
					clampf(col.b + micro * 0.5, 0.0, 1.0),
					1.0
				)
				albedo_img.set_pixel(x, y, col)
				var n := Vector3(nx, ny, 1.0).normalized()
				normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))

	albedo_img.generate_mipmaps()
	normal_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}


func _build_materials() -> void:
	var tex := _make_tile_textures()
	var tile_albedo: ImageTexture = tex.albedo
	var tile_normal: ImageTexture = tex.normal

	# 1. Pristine dry white ceramic tile (world-space triplanar for seamless grid across walls/arches/stairs)
	_tile_dry_mat = StandardMaterial3D.new()
	_tile_dry_mat.albedo_color = Color(0.98, 0.995, 1.0, 1.0)
	_tile_dry_mat.albedo_texture = tile_albedo
	_tile_dry_mat.normal_enabled = true
	_tile_dry_mat.normal_texture = tile_normal
	_tile_dry_mat.normal_scale = 0.65
	_tile_dry_mat.uv1_triplanar = true
	_tile_dry_mat.uv1_world_triplanar = true
	_tile_dry_mat.uv1_scale = Vector3(0.85, 0.85, 0.85)
	_tile_dry_mat.metallic = 0.02
	_tile_dry_mat.roughness = 0.22
	_tile_dry_mat.metallic_specular = 0.65
	_tile_dry_mat.clearcoat_enabled = true
	_tile_dry_mat.clearcoat = 0.55
	_tile_dry_mat.clearcoat_roughness = 0.14

	# 2. Darker unlit corridor tile (still pristine white ceramic, slightly cooler shadow-tinted for moody transition)
	_tile_dark_mat = _tile_dry_mat.duplicate() as StandardMaterial3D
	_tile_dark_mat.albedo_color = Color(0.62, 0.70, 0.74, 1.0)
	_tile_dark_mat.roughness = 0.30

	# 3. Submerged wet ceramic tile with procedural pool caustics + depth turquoise tint
	var wet_shader := Shader.new()
	wet_shader.code = """
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D tile_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float water_level = 0.34;
uniform float tile_scale = 0.85;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float caustic_pattern(vec2 p, float t) {
	vec2 q1 = p * 1.45 + vec2(t * 0.22, -t * 0.17);
	vec2 q2 = p * 2.10 + vec2(-t * 0.19, t * 0.25);
	float w1 = sin(q1.x + sin(q1.y * 1.3 + t * 0.4)) * cos(q1.y + cos(q1.x * 1.1));
	float w2 = sin(q2.x - cos(q2.y * 1.2 - t * 0.3)) * cos(q2.y + sin(q2.x * 1.4));
	float c = abs(w1 + w2);
	return pow(clamp(1.0 - c * 0.78, 0.0, 1.0), 3.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(v_world_nrm);
	vec3 blend = pow(an, vec3(6.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	vec3 cx = texture(tile_tex, v_world_pos.zy * tile_scale).rgb;
	vec3 cy = texture(tile_tex, v_world_pos.xz * tile_scale).rgb;
	vec3 cz = texture(tile_tex, v_world_pos.xy * tile_scale).rgb;
	vec3 tile_col = cx * blend.x + cy * blend.y + cz * blend.z;

	float depth = max(water_level - v_world_pos.y, 0.0);
	float depth_t = clamp(depth / 3.0, 0.0, 1.0);
	vec3 shallow_tint = vec3(0.66, 0.94, 0.94);
	vec3 deep_tint = vec3(0.10, 0.50, 0.58);
	vec3 water_tint = mix(shallow_tint, deep_tint, depth_t);

	float caust = caustic_pattern(v_world_pos.xz, TIME) * (1.0 - depth_t * 0.45);
	float under_mask = smoothstep(-0.04, 0.08, water_level - v_world_pos.y);

	vec3 final_col = mix(tile_col, tile_col * water_tint, under_mask);
	ALBEDO = final_col;
	EMISSION = vec3(0.24, 0.86, 0.88) * caust * under_mask * 0.32;
	ROUGHNESS = mix(0.22, 0.12, under_mask);
	SPECULAR = 0.72;
}
"""
	_tile_wet_mat = ShaderMaterial.new()
	_tile_wet_mat.shader = wet_shader
	_tile_wet_mat.set_shader_parameter("tile_tex", tile_albedo)
	_tile_wet_mat.set_shader_parameter("water_level", WATER_Y)
	_tile_wet_mat.set_shader_parameter("tile_scale", 0.85)

	# 4. Translucent undulating lukewarm blue-green pool water shader
	var water_shader := Shader.new()
	water_shader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.18, 0.76, 0.79);
uniform vec3 deep_color : source_color = vec3(0.05, 0.44, 0.53);
uniform vec3 reflection_color : source_color = vec3(0.84, 0.97, 0.98);

varying vec3 v_world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(wp.x * 1.35 + TIME * 1.1) * 0.012
		+ cos(wp.z * 1.15 - TIME * 0.9) * 0.012
		+ sin((wp.x + wp.z) * 2.1 + TIME * 1.4) * 0.006;
	VERTEX.y += wave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float t = TIME;

	// Analytic ripple normal perturbation for crisp gl_compatibility specular highlights
	float dx = cos(p.x * 2.2 + t * 1.2) * 0.045
		+ cos((p.x * 1.7 - p.y * 1.4) + t * 1.5) * 0.035
		+ cos(p.x * 4.8 - t * 2.1) * 0.018;
	float dz = -sin(p.y * 2.0 - t * 1.0) * 0.045
		- sin((p.x * 1.4 + p.y * 1.8) - t * 1.3) * 0.035
		+ cos(p.y * 4.5 + t * 1.9) * 0.018;

	vec3 n_world = normalize(vec3(-dx, 1.0, -dz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	// Subtle darkening in the deep plunge zone (Z in [-20, -30], X in [-5.2, 5.2])
	float in_deep_x = smoothstep(5.8, 4.4, abs(v_world_pos.x));
	float in_deep_z = smoothstep(-18.8, -20.8, v_world_pos.z) * smoothstep(-31.2, -29.2, v_world_pos.z);
	float deep_mask = clamp(in_deep_x * in_deep_z, 0.0, 1.0);

	// Subtle darkening in the far east dark corridor (X > 22)
	float dark_mask = smoothstep(21.5, 29.0, v_world_pos.x);

	vec3 base_col = mix(shallow_color, deep_color, deep_mask);
	base_col = mix(base_col, vec3(0.03, 0.16, 0.21), dark_mask * 0.78);

	float shimmer = pow(clamp(0.5 + 0.5 * sin(p.x * 3.1 + p.y * 2.7 + t * 1.3), 0.0, 1.0), 4.0);
	ALBEDO = mix(base_col, reflection_color, fresnel * 0.62);
	EMISSION = base_col * (0.14 + shimmer * 0.06) * (1.0 - dark_mask * 0.85);
	ROUGHNESS = 0.05;
	METALLIC = 0.02;
	SPECULAR = 0.92;
	ALPHA = clamp(mix(0.46, 0.74, fresnel) + deep_mask * 0.12, 0.42, 0.82);
}
"""
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = water_shader

	# 5. Frosted skylight diffuser panel
	_skylight_mat = StandardMaterial3D.new()
	_skylight_mat.albedo_color = Color("f0fafc")
	_skylight_mat.emission_enabled = true
	_skylight_mat.emission = Color("dcf6fa")
	_skylight_mat.emission_energy_multiplier = 2.4
	_skylight_mat.roughness = 0.15

	# 6. Soft volumetric skylight light shaft shader
	var beam_shader := Shader.new()
	beam_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec3 beam_color : source_color = vec3(0.76, 0.95, 0.98);
uniform float intensity = 0.095;

void fragment() {
	float v_fade = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.15, UV.y);
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	ALBEDO = beam_color;
	ALPHA = v_fade * edge * intensity;
}
"""
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = beam_shader


# ------------------------------------------------------------------------------
# Geometry Primitives & Semicircular Poolrooms Arch Builder
# ------------------------------------------------------------------------------

func _add_box(pos: Vector3, sz: Vector3, mat: Material, rot_y := 0.0, box_name := "TileBox") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = mat
	_geometry_root.add_child(mi)
	return mi


func _add_cylinder(pos: Vector3, radius: float, height: float, mat: Material, cyl_name := "TileCol") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = cyl_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 24
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	_geometry_root.add_child(mi)
	return mi


## Builds a true curved semicircular arch opening inside a wall segment using SurfaceTool.
## Wall spans [-total_width/2, +total_width/2] along local X, from y=bottom_y to y=top_y, thickness along Z.
## Opening has half-width = arch_radius, straight jambs up to spring_y, and semicircular arch above spring_y.
func _add_arched_wall(
	center_xz: Vector3,
	total_width: float,
	bottom_y: float,
	spring_y: float,
	top_y: float,
	arch_radius: float,
	thickness: float,
	rot_y: float,
	mat: Material,
	wall_name := "ArchedWall",
	segments := 18
) -> MeshInstance3D:
	var half_w := total_width * 0.5
	var r := minf(arch_radius, half_w - 0.15)
	var half_t := thickness * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Helper to add a quad (a, b, c, d) with computed flat normal
	var add_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var n := (b - a).cross(c - a).normalized()
		st.set_normal(n); st.add_vertex(a)
		st.set_normal(n); st.add_vertex(b)
		st.set_normal(n); st.add_vertex(c)
		st.set_normal(n); st.add_vertex(a)
		st.set_normal(n); st.add_vertex(c)
		st.set_normal(n); st.add_vertex(d)

	# Helper to add a solid axis-aligned box in local space (x0..x1, y0..y1, z0..z1)
	var add_local_box := func(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
		# Front (+Z)
		add_quad.call(Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
		# Back (-Z)
		add_quad.call(Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0))
		# Left (-X)
		add_quad.call(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0))
		# Right (+X)
		add_quad.call(Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1))
		# Top (+Y)
		add_quad.call(Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x0, y1, z0))
		# Bottom (-Y)
		add_quad.call(Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1))

	# Left & right solid piers from bottom_y to top_y
	add_local_box.call(-half_w, -r, bottom_y, top_y, -half_t, half_t)
	add_local_box.call(r, half_w, bottom_y, top_y, -half_t, half_t)

	# Spandrel + curved intrados (soffit) above the semicircular arch
	for i in segments:
		var a0 := PI * float(i) / float(segments)
		var a1 := PI * float(i + 1) / float(segments)
		var x0 := -cos(a0) * r
		var y0 := spring_y + sin(a0) * r
		var x1 := -cos(a1) * r
		var y1 := spring_y + sin(a1) * r

		# Front spandrel quad (+Z)
		add_quad.call(
			Vector3(x0, y0, half_t),
			Vector3(x1, y1, half_t),
			Vector3(x1, top_y, half_t),
			Vector3(x0, top_y, half_t)
		)
		# Back spandrel quad (-Z)
		add_quad.call(
			Vector3(x1, y1, -half_t),
			Vector3(x0, y0, -half_t),
			Vector3(x0, top_y, -half_t),
			Vector3(x1, top_y, -half_t)
		)
		# Underside arch soffit (intrados)
		add_quad.call(
			Vector3(x0, y0, -half_t),
			Vector3(x1, y1, -half_t),
			Vector3(x1, y1, half_t),
			Vector3(x0, y0, half_t)
		)
		# Top cap
		add_quad.call(
			Vector3(x0, top_y, half_t),
			Vector3(x1, top_y, half_t),
			Vector3(x1, top_y, -half_t),
			Vector3(x0, top_y, -half_t)
		)

	var mi := MeshInstance3D.new()
	mi.name = wall_name
	mi.mesh = st.commit()
	mi.position = Vector3(center_xz.x, 0.0, center_xz.z)
	mi.rotation.y = rot_y
	mi.material_override = mat
	_geometry_root.add_child(mi)
	return mi


func _add_stair_flight(
	start_pos: Vector3,
	dir: Vector3,
	width: float,
	step_count: int,
	step_run: float,
	step_rise: float,
	mat: Material,
	stair_name := "TileStairs"
) -> void:
	var d := dir.normalized()
	var yaw := atan2(d.x, d.z)
	for i in step_count:
		var y_top := start_pos.y + float(i + 1) * step_rise
		var y_bot := minf(start_pos.y, y_top) - 0.35
		var h := absf(y_top - y_bot)
		var center := start_pos + d * ((float(i) + 0.5) * step_run)
		center.y = (y_top + y_bot) * 0.5
		_add_box(center, Vector3(width, h, step_run + 0.02), mat, yaw, "%s_%d" % [stair_name, i])


# ------------------------------------------------------------------------------
# Zone 1: Main Arched Pool Hall (Z in [2.5, -16.0], X in [-10.0, 10.0])
# ------------------------------------------------------------------------------

func _build_main_arched_hall() -> void:
	# Submerged shallow pool floor (with wet caustic shader)
	_add_box(Vector3(0.0, -0.15, -6.75), Vector3(14.8, 0.30, 18.8), _tile_wet_mat, 0.0, "MainPoolFloor")

	# Raised dry side decks (West & East arcades)
	_add_box(Vector3(-8.6, DECK_Y * 0.5 - 0.1, -6.75), Vector3(2.8, DECK_Y + 0.2, 18.8), _tile_dry_mat, 0.0, "WestDryDeck")
	_add_box(Vector3(8.6, DECK_Y * 0.5 - 0.1, -6.75), Vector3(2.8, DECK_Y + 0.2, 18.8), _tile_dry_mat, 0.0, "EastDryDeck")

	# South entry raised terrace + wide submerged white ceramic steps down into the shallow pool
	_add_box(Vector3(0.0, DECK_Y * 0.5 - 0.1, 1.85), Vector3(20.0, DECK_Y + 0.2, 1.8), _tile_dry_mat, 0.0, "SouthEntryDeck")
	_add_stair_flight(Vector3(0.0, DECK_Y, 0.95), Vector3(0.0, 0.0, -1.0), 5.6, 3, 0.42, -0.17, _tile_wet_mat, "SouthEntryStairs")

	# Outer West wall (closed pristine tiled wall with recessed decorative blind arches)
	_add_box(Vector3(-10.15, 3.4, -6.75), Vector3(0.35, 7.2, 19.0), _tile_dry_mat, 0.0, "MainWestOuterWall")
	# Outer South wall behind camera
	_add_box(Vector3(0.0, 3.4, 2.85), Vector3(20.6, 7.2, 0.35), _tile_dry_mat, 0.0, "MainSouthWall")

	# East wall separating Main Hall from Nonsensical Corridors:
	# Solid piers + two tall semicircular arched portals at Z = -7.2 and Z = -14.4
	_add_box(Vector3(10.15, 3.4, -1.5), Vector3(0.45, 7.2, 8.2), _tile_dry_mat, 0.0, "MainEastWallSouth")
	_add_arched_wall(Vector3(10.15, 0.0, -7.2), 3.6, 0.0, 2.7, 6.8, 1.35, 0.55, PI * 0.5, _tile_dry_mat, "EastPortalArch1")
	_add_box(Vector3(10.15, 3.4, -10.8), Vector3(0.45, 7.2, 3.6), _tile_dry_mat, 0.0, "MainEastWallMid")
	_add_arched_wall(Vector3(10.15, 0.0, -14.4), 3.6, 0.0, 2.7, 6.8, 1.35, 0.55, PI * 0.5, _tile_dry_mat, "EastPortalArch2")

	# Iconic Twin Semicircular Arched Colonnades along X = -6.9 and X = +6.9
	var bay_zs := [-1.8, -5.4, -9.0, -12.6]
	for sx: float in [-6.9, 6.9]:
		for bz: float in bay_zs:
			_add_arched_wall(
				Vector3(sx, 0.0, bz),
				3.6,
				0.0,
				3.1,
				6.8,
				1.38,
				0.72,
				PI * 0.5,
				_tile_wet_mat,
				"ColonnadeArch_%.1f_%.1f" % [sx, bz]
			)
		# End piers closing colonnade cleanly into South and North walls
		_add_box(Vector3(sx, 3.4, 1.3), Vector3(0.76, 6.8, 2.6), _tile_wet_mat, 0.0, "ColonnadeSouthPier")
		_add_box(Vector3(sx, 3.4, -15.2), Vector3(0.76, 6.8, 1.6), _tile_wet_mat, 0.0, "ColonnadeNorthPier")

	# Central sculptural Poolrooms tiled island plinth with low stepped seat in the shallow pool
	_add_box(Vector3(0.0, 0.28, -8.8), Vector3(2.8, 0.62, 2.8), _tile_wet_mat, 0.0, "CenterPoolPlinth")
	_add_box(Vector3(0.0, 0.44, -8.8), Vector3(1.8, 0.34, 1.8), _tile_dry_mat, 0.0, "CenterPoolPlinthTop")

	# Main Hall Ceiling (Y = 6.8) with 3 recessed linear skylight strips
	_add_box(Vector3(0.0, 7.05, -6.75), Vector3(20.6, 0.5, 19.0), _tile_dry_mat, 0.0, "MainHallCeiling")
	for cz: float in [-3.6, -8.8, -13.6]:
		# Skylight recessed frame + glowing daylight diffuser
		_add_box(Vector3(0.0, 6.76, cz), Vector3(8.4, 0.08, 1.5), _skylight_mat, 0.0, "MainHallSkylight")
		_add_box(Vector3(0.0, 6.66, cz - 0.85), Vector3(8.8, 0.28, 0.22), _tile_dry_mat, 0.0, "SkylightFrameN")
		_add_box(Vector3(0.0, 6.66, cz + 0.85), Vector3(8.8, 0.28, 0.22), _tile_dry_mat, 0.0, "SkylightFrameS")


# ------------------------------------------------------------------------------
# Zone 2: Skylight Atrium & Deep Plunge (Z in [-16.0, -34.0], X in [-11.0, 11.0])
# ------------------------------------------------------------------------------

func _build_skylight_atrium_and_deep_plunge() -> void:
	# Grand Triple-Arched Portal Screen dividing Main Hall (Z=-16) from Skylight Atrium
	_add_arched_wall(Vector3(0.0, 0.0, -16.0), 7.6, 0.0, 3.6, 12.2, 2.9, 0.85, 0.0, _tile_wet_mat, "AtriumCenterArch", 24)
	_add_arched_wall(Vector3(-6.8, 0.0, -16.0), 6.0, 0.0, 3.0, 12.2, 1.75, 0.85, 0.0, _tile_wet_mat, "AtriumWestArch", 18)
	_add_arched_wall(Vector3(6.8, 0.0, -16.0), 6.0, 0.0, 3.0, 12.2, 1.75, 0.85, 0.0, _tile_wet_mat, "AtriumEastArch", 18)

	# Atrium shallow perimeter shelf (Y = 0.0) surrounding the central Deep Plunge Basin (X in [-5.2, 5.2], Z in [-20.0, -30.0])
	_add_box(Vector3(0.0, -0.15, -18.0), Vector3(22.0, 0.30, 4.0), _tile_wet_mat, 0.0, "AtriumShelfSouth")
	_add_box(Vector3(0.0, -0.15, -32.0), Vector3(22.0, 0.30, 4.0), _tile_wet_mat, 0.0, "AtriumShelfNorth")
	_add_box(Vector3(-8.1, -0.15, -25.0), Vector3(5.8, 0.30, 10.2), _tile_wet_mat, 0.0, "AtriumShelfWest")
	_add_box(Vector3(8.1, -0.15, -25.0), Vector3(5.8, 0.30, 10.2), _tile_wet_mat, 0.0, "AtriumShelfEast")

	# Deep Plunge Basin floor (Y = -2.60) and submerged tiled basin walls
	_add_box(Vector3(0.0, DEEP_FLOOR_Y - 0.15, -25.0), Vector3(11.0, 0.30, 10.6), _tile_wet_mat, 0.0, "DeepPlungeFloor")
	_add_box(Vector3(-5.35, -1.30, -25.0), Vector3(0.30, 2.70, 10.4), _tile_wet_mat, 0.0, "DeepWallWest")
	_add_box(Vector3(5.35, -1.30, -25.0), Vector3(0.30, 2.70, 10.4), _tile_wet_mat, 0.0, "DeepWallEast")
	_add_box(Vector3(0.0, -1.30, -30.15), Vector3(10.8, 2.70, 0.30), _tile_wet_mat, 0.0, "DeepWallNorth")
	_add_box(Vector3(-3.85, -1.30, -19.85), Vector3(3.10, 2.70, 0.30), _tile_wet_mat, 0.0, "DeepWallSouthW")
	_add_box(Vector3(3.85, -1.30, -19.85), Vector3(3.10, 2.70, 0.30), _tile_wet_mat, 0.0, "DeepWallSouthE")

	# Grand Submerged White Ceramic Staircase descending into the Deep Plunge Basin
	_add_stair_flight(Vector3(0.0, 0.0, -19.6), Vector3(0.0, 0.0, -1.0), 4.6, 8, 0.46, -0.325, _tile_wet_mat, "DeepPlungeStairs")

	# Four tall slender pristine tiled columns rising straight out of the deep plunge water to the atrium ceiling
	for cx: float in [-4.5, 4.5]:
		for cz: float in [-21.8, -28.2]:
			_add_cylinder(Vector3(cx, 4.7, cz), 0.44, 14.6, _tile_wet_mat, "AtriumPlungeColumn")

	# Outer Atrium walls (tall, 12.2m high) with upper gallery arched recesses for monumental Poolrooms scale
	_add_box(Vector3(-11.15, 6.0, -25.0), Vector3(0.4, 12.6, 18.4), _tile_dry_mat, 0.0, "AtriumWestOuterWall")
	_add_box(Vector3(0.0, 6.0, -34.15), Vector3(22.6, 12.6, 0.4), _tile_dry_mat, 0.0, "AtriumNorthOuterWall")

	# North wall dramatic blind triple arcade + upper gallery openings
	for nx: float in [-5.6, 0.0, 5.6]:
		_add_arched_wall(Vector3(nx, 0.0, -33.4), 5.6, 0.0, 3.4, 12.0, 2.1, 0.75, 0.0, _tile_wet_mat, "AtriumNorthArcade")
	# Upper gallery arched colonnade screen on West wall (Y = 5.4 to 12.0)
	for gz: float in [-19.5, -25.0, -30.5]:
		_add_arched_wall(Vector3(-10.1, 0.0, gz), 5.5, 5.2, 8.0, 12.0, 1.85, 0.65, PI * 0.5, _tile_dry_mat, "AtriumWestUpperArch")
		_add_box(Vector3(-10.4, 5.2, gz), Vector3(1.2, 0.35, 5.6), _tile_dry_mat, 0.0, "AtriumWestGalleryLedge")

	# East Atrium wall: lower arched portal at Z = -21.2 connecting to Maze Canals + upper gallery arches
	_add_arched_wall(Vector3(10.8, 0.0, -21.2), 5.6, 0.0, 2.8, 5.4, 1.65, 0.75, PI * 0.5, _tile_wet_mat, "AtriumToMazeArch")
	_add_box(Vector3(10.8, 2.7, -29.0), Vector3(0.75, 5.6, 10.2), _tile_dry_mat, 0.0, "AtriumEastLowerNorth")
	_add_box(Vector3(10.8, 2.7, -17.2), Vector3(0.75, 5.6, 2.4), _tile_dry_mat, 0.0, "AtriumEastLowerSouth")
	for gz: float in [-19.5, -25.0, -30.5]:
		_add_arched_wall(Vector3(10.4, 0.0, gz), 5.5, 5.2, 8.0, 12.0, 1.85, 0.65, PI * 0.5, _tile_dry_mat, "AtriumEastUpperArch")
		_add_box(Vector3(10.7, 5.2, gz), Vector3(1.2, 0.35, 5.6), _tile_dry_mat, 0.0, "AtriumEastGalleryLedge")
	_add_box(Vector3(11.45, 8.6, -25.0), Vector3(0.4, 7.6, 18.6), _tile_dry_mat, 0.0, "AtriumEastUpperBacking")

	# Towering Atrium Ceiling (Y = 12.0) with 3x3 Frosted Daylight Skylight Grid
	# Perimeter ceiling border around skylight opening (X in [-6.6, 6.6], Z in [-19.2, -30.8])
	_add_box(Vector3(0.0, 12.15, -17.6), Vector3(22.6, 0.5, 3.4), _tile_dry_mat, 0.0, "AtriumCeilS")
	_add_box(Vector3(0.0, 12.15, -32.4), Vector3(22.6, 0.5, 3.4), _tile_dry_mat, 0.0, "AtriumCeilN")
	_add_box(Vector3(-8.8, 12.15, -25.0), Vector3(4.6, 0.5, 11.8), _tile_dry_mat, 0.0, "AtriumCeilW")
	_add_box(Vector3(8.8, 12.15, -25.0), Vector3(4.6, 0.5, 11.8), _tile_dry_mat, 0.0, "AtriumCeilE")

	# Skylight architectural mullion beams (3x3 grid) + glowing daylight panels
	for mx: float in [-2.2, 2.2]:
		_add_box(Vector3(mx, 11.95, -25.0), Vector3(0.45, 0.75, 11.8), _tile_dry_mat, 0.0, "SkylightBeamNS")
	for mz: float in [-23.0, -27.0]:
		_add_box(Vector3(0.0, 11.95, mz), Vector3(13.4, 0.75, 0.45), _tile_dry_mat, 0.0, "SkylightBeamEW")
	_add_box(Vector3(0.0, 12.38, -25.0), Vector3(13.6, 0.12, 12.0), _skylight_mat, 0.0, "AtriumSkylightGlass")

	# Soft vertical skylight light shafts descending onto the deep plunge pool
	for bx: float in [-2.6, 0.0, 2.6]:
		var beam := MeshInstance3D.new()
		beam.name = "SkylightShaft"
		var cm := CylinderMesh.new()
		cm.top_radius = 1.45
		cm.bottom_radius = 2.65
		cm.height = 11.4
		cm.radial_segments = 20
		cm.cap_top = false
		cm.cap_bottom = false
		beam.mesh = cm
		beam.position = Vector3(bx, 6.2, -25.0 + bx * 0.35)
		beam.rotation_degrees = Vector3(6.0, 0.0, -5.0)
		beam.material_override = _beam_mat
		_geometry_root.add_child(beam)


# ------------------------------------------------------------------------------
# Zone 3: Nonsensical Corridors, Dead-End Stairs, Tile Chute & Dark Corridor
# (X in [10.0, 34.0], Z in [-4.5, -24.0])
# ------------------------------------------------------------------------------

func _build_nonsensical_corridors_and_stairs() -> void:
	# Main maze shallow floor (Y = 0.0)
	_add_box(Vector3(16.6, -0.15, -14.2), Vector3(13.2, 0.30, 19.6), _tile_wet_mat, 0.0, "MazeFloor")

	# Maze outer enclosure walls & ceiling (Y = 5.0)
	_add_box(Vector3(16.6, 5.15, -14.2), Vector3(13.2, 0.4, 19.6), _tile_dry_mat, 0.0, "MazeCeiling")
	_add_box(Vector3(16.6, 2.5, -4.4), Vector3(13.2, 5.2, 0.4), _tile_dry_mat, 0.0, "MazeSouthWall")
	_add_box(Vector3(16.6, 2.5, -24.0), Vector3(13.2, 5.2, 0.4), _tile_dry_mat, 0.0, "MazeNorthWall")

	# East maze wall with opening into Dark Corridor Transition at Z = -16.5 (width 3.6m)
	_add_box(Vector3(23.1, 2.5, -9.5), Vector3(0.45, 5.2, 10.2), _tile_dry_mat, 0.0, "MazeEastWallS")
	_add_arched_wall(Vector3(23.1, 0.0, -16.5), 4.0, 0.0, 2.35, 5.0, 1.45, 0.65, PI * 0.5, _tile_dry_mat, "DarkCorridorPortal")
	_add_box(Vector3(23.1, 2.5, -21.2), Vector3(0.45, 5.2, 5.6), _tile_dry_mat, 0.0, "MazeEastWallN")

	# Small recessed ceiling skylights in the brighter western half of the maze
	for sx: float in [13.2, 17.5]:
		_add_box(Vector3(sx, 4.92, -10.5), Vector3(1.8, 0.08, 2.4), _skylight_mat, 0.0, "MazeSkylight")
	_add_box(Vector3(14.5, 4.92, -18.5), Vector3(2.2, 0.08, 1.8), _skylight_mat, 0.0, "MazeSkylightN")

	# Layered, staggered Poolrooms semicircular arch partitions creating nonsensical intersecting canals
	_add_arched_wall(Vector3(13.4, 0.0, -7.2), 5.4, 0.0, 2.2, 5.0, 1.35, 0.55, PI * 0.5, _tile_wet_mat, "MazeArchA")
	_add_arched_wall(Vector3(13.4, 0.0, -14.4), 5.4, 0.0, 2.5, 5.0, 1.55, 0.55, PI * 0.5, _tile_wet_mat, "MazeArchB")
	_add_arched_wall(Vector3(17.8, 0.0, -11.2), 5.2, 0.0, 2.1, 5.0, 1.28, 0.55, 0.0, _tile_wet_mat, "MazeCrossArchC")
	_add_arched_wall(Vector3(17.6, 0.0, -17.6), 5.4, 0.0, 2.4, 5.0, 1.48, 0.55, PI * 0.5, _tile_wet_mat, "MazeArchD")
	_add_arched_wall(Vector3(13.8, 0.0, -21.2), 5.0, 0.0, 2.6, 5.0, 1.40, 0.55, PI * 0.5, _tile_wet_mat, "MazeArchE")

	# Iconic Dead-End Stairs #1: Rising out of the water straight into a seamless blank white tiled wall!
	_add_box(Vector3(19.6, 2.5, -7.8), Vector3(0.45, 5.0, 3.2), _tile_dry_mat, 0.0, "DeadEndBlankWall")
	_add_stair_flight(Vector3(15.2, 0.0, -7.8), Vector3(1.0, 0.0, 0.0), 2.1, 10, 0.40, 0.24, _tile_wet_mat, "DeadEndUpStairs")
	# Side parapet curbs flanking the dead-end stairs
	_add_box(Vector3(17.2, 0.75, -6.65), Vector3(4.2, 1.5, 0.24), _tile_dry_mat, 0.0, "DeadEndCurbS")
	_add_box(Vector3(17.2, 0.75, -8.95), Vector3(4.2, 1.5, 0.24), _tile_dry_mat, 0.0, "DeadEndCurbN")

	# Iconic Dead-End Stairs #2: Narrow white-tiled staircase descending straight underwater into a closed shaft
	_add_box(Vector3(20.6, -2.0, -21.2), Vector3(3.2, 0.3, 4.4), _tile_wet_mat, 0.0, "SubmergedShaftFloor")
	_add_stair_flight(Vector3(20.6, 0.0, -18.8), Vector3(0.0, 0.0, -1.0), 2.0, 7, 0.36, -0.28, _tile_wet_mat, "SubmergedDeadEndStairs")

	# Sculptural White-Tiled Chute / Slide emerging from upper east wall into the shallow canal
	var chute := _add_box(Vector3(21.2, 1.25, -12.6), Vector3(3.4, 0.24, 1.5), _tile_dry_mat, 0.0, "TileChuteBed")
	chute.rotation.z = deg_to_rad(32.0)
	var chute_l := _add_box(Vector3(21.2, 1.55, -11.82), Vector3(3.4, 0.55, 0.16), _tile_dry_mat, 0.0, "TileChuteRailS")
	chute_l.rotation.z = deg_to_rad(32.0)
	var chute_r := _add_box(Vector3(21.2, 1.55, -13.38), Vector3(3.4, 0.55, 0.16), _tile_dry_mat, 0.0, "TileChuteRailN")
	chute_r.rotation.z = deg_to_rad(32.0)

	# Dark Corridor Transition Zone (X in [23.1, 34.5], Z in [-18.3, -14.7]) — unlit, eerie deeper recess
	_add_box(Vector3(28.8, -0.15, -16.5), Vector3(11.6, 0.30, 4.0), _tile_dark_mat, 0.0, "DarkCorridorFloor")
	_add_box(Vector3(28.8, 5.15, -16.5), Vector3(11.8, 0.40, 4.4), _tile_dark_mat, 0.0, "DarkCorridorCeiling")
	_add_box(Vector3(28.8, 2.6, -14.5), Vector3(11.8, 5.2, 0.35), _tile_dark_mat, 0.0, "DarkCorridorWallS")
	_add_box(Vector3(28.8, 2.6, -18.5), Vector3(11.8, 5.2, 0.35), _tile_dark_mat, 0.0, "DarkCorridorWallN")
	_add_box(Vector3(34.6, 2.6, -16.5), Vector3(0.4, 5.2, 4.4), _tile_dark_mat, 0.0, "DarkCorridorEndWall")
	# Receding dark arches inside the unlit corridor
	_add_arched_wall(Vector3(26.6, 0.0, -16.5), 4.0, 0.0, 2.1, 5.0, 1.35, 0.55, PI * 0.5, _tile_dark_mat, "DarkArch1")
	_add_arched_wall(Vector3(30.4, 0.0, -16.5), 4.0, 0.0, 2.1, 5.0, 1.35, 0.55, PI * 0.5, _tile_dark_mat, "DarkArch2")


# ------------------------------------------------------------------------------
# Unified Translucent Undulating Pool Water Plane
# ------------------------------------------------------------------------------

func _build_water_planes() -> void:
	# Main Hall + Atrium unified subdivided water plane
	var main_water := MeshInstance3D.new()
	main_water.name = "MainAndAtriumWater"
	var pm1 := PlaneMesh.new()
	pm1.size = Vector2(22.2, 36.2)
	pm1.subdivide_width = 24
	pm1.subdivide_depth = 36
	main_water.mesh = pm1
	main_water.position = Vector3(0.0, WATER_Y, -16.2)
	main_water.material_override = _water_mat
	_geometry_root.add_child(main_water)

	# Maze Canals + Dark Corridor water plane
	var maze_water := MeshInstance3D.new()
	maze_water.name = "MazeAndDarkWater"
	var pm2 := PlaneMesh.new()
	pm2.size = Vector2(24.8, 19.6)
	pm2.subdivide_width = 24
	pm2.subdivide_depth = 20
	maze_water.mesh = pm2
	maze_water.position = Vector3(22.2, WATER_Y, -14.2)
	maze_water.material_override = _water_mat
	_geometry_root.add_child(maze_water)


# ------------------------------------------------------------------------------
# Lighting: Soft Diffused Skylight Daylight + Turquoise Water Bounce
# ------------------------------------------------------------------------------

func _add_omni(pos: Vector3, col: Color, energy: float, rng: float, atten := 1.4, cast_shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = atten
	l.shadow_enabled = cast_shadow
	_lights_root.add_child(l)
	return l


func _build_lighting() -> void:
	# Primary overhead skylight directional sun (cool serene daylight, casting soft architectural arch shadows)
	var sun := DirectionalLight3D.new()
	sun.name = "SkylightSun"
	sun.rotation_degrees = Vector3(-64.0, 26.0, 0.0)
	sun.light_color = Color("f4fbff")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_blur = 2.0
	_lights_root.add_child(sun)

	# Zone 1: Main Hall overhead skylight fills + turquoise upward water bounce
	_add_omni(Vector3(0.0, 5.8, -4.5), Color("eefaff"), 2.6, 18.0, 1.3)
	_add_omni(Vector3(0.0, 5.8, -12.0), Color("eefaff"), 2.4, 18.0, 1.3)
	_add_omni(Vector3(0.0, 1.1, -7.8), Color("4edbe3"), 1.45, 15.0, 1.45)

	# Zone 2: Skylight Atrium daylight pour + rich deep-plunge cyan bounce
	_add_omni(Vector3(0.0, 10.2, -25.0), Color("f2fcff"), 5.0, 28.0, 1.1)
	_add_omni(Vector3(0.0, 0.9, -25.0), Color("2ccad6"), 2.5, 18.0, 1.3)
	_add_omni(Vector3(0.0, -1.2, -25.0), Color("16a2b8"), 1.8, 12.0, 1.35)

	# Zone 3: Nonsensical Corridors (brighter near West, fading smoothly toward the Dark Corridor on the East)
	_add_omni(Vector3(14.0, 4.1, -9.8), Color("ebf9fc"), 2.4, 14.5, 1.35)
	_add_omni(Vector3(17.8, 4.1, -11.5), Color("e2f6fa"), 2.1, 13.5, 1.4)
	_add_omni(Vector3(16.5, 4.1, -18.5), Color("dff4f8"), 1.9, 13.5, 1.4)
	_add_omni(Vector3(16.8, 1.1, -11.5), Color("44cfd8"), 1.05, 11.0, 1.55)
	# Very faint distant cold glint inside the Dark Corridor mouth to emphasize looming darkness beyond
	_add_omni(Vector3(24.0, 2.2, -16.5), Color("74a8b6"), 0.35, 6.0, 2.0)
