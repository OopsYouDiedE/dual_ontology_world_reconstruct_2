extends "res://framework/level/AcademyLevelBase.gd"
class_name Level37_1SanguineReservoirLevel
## Backrooms Sub-Level 37.1 — "The Sanguine Reservoir" (猩红蓄水池).
## Psychological-horror dark mirror of Level 37 (Poolrooms / Sublimity), faithfully following
## Wikidot canon:
##   1. Attenuation Threshold: cool-white ceramic pool corridor where all native & external
##      light sources progressively attenuate and the path back is swallowed by darkness.
##   2. Viscous Crimson Waterway & Bright Red Sprouts: water turns dark, thick, and clinging
##      ("viscous, as if not letting go"), lit only by eerie glowing red sprouts emerging from
##      submerged floors and tile grout seams.
##   3. Chanting Atrium & Sanguine Basin: cavernous red-lit colonnade with tall submerged white
##      ceramic columns casting elongated distorted reflections, faint hypnotic distant chants,
##      and contradictory wanderer notes about the rumored "miracles" of the crimson water.

var _cam: Camera3D
var _arch_root: Node3D
var _sprout_lights: Array[OmniLight3D] = []
var _sprout_materials: Array[StandardMaterial3D] = []
var _water_mats: Array[StandardMaterial3D] = []
var _elapsed: float = 0.0

var _tile_clean_mat: StandardMaterial3D
var _tile_damp_mat: StandardMaterial3D
var _tile_dark_mat: StandardMaterial3D
var _tile_reflect_mat: StandardMaterial3D
var _stainless_mat: StandardMaterial3D
var _water_entry_mat: StandardMaterial3D
var _water_crimson_mat: StandardMaterial3D
var _abyss_mat: StandardMaterial3D

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_37_1",
		"title": "Level 37.1 · The Sanguine Reservoir（猩红蓄水池）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			{
				"id": "l371_entry_bench",
				"kind": "recipe",
				"catalog_id": "bench",
				"pos": Vector3(-2.35, 0.02, -4.6),
				"yaw": PI * 0.5,
				"params": {"width": 1.9},
				"material_preset": "slate_honed",
				"zone": "光源衰减过渡廊",
			},
			{
				"id": "l371_threshold_lamp",
				"kind": "recipe",
				"catalog_id": "caged_lamp",
				"pos": Vector3(2.35, 2.35, -3.2),
				"yaw": -PI * 0.5,
				"params": {"light_energy": 0.9},
				"material_preset": "iron_wrought",
				"zone": "光源衰减过渡廊",
			},
			{
				"id": "l371_entry_notes",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(-2.30, 0.52, -4.55),
				"yaw": 0.35,
				"material_preset": "linen_cream",
				"zone": "光源衰减过渡廊",
			},
			{
				"id": "l371_waterway_lamp",
				"kind": "recipe",
				"catalog_id": "caged_lamp",
				"pos": Vector3(-2.65, 2.25, -24.5),
				"yaw": PI * 0.5,
				"params": {"light_energy": 0.35},
				"material_preset": "iron_wrought",
				"zone": "黏稠猩红水道",
			},
			{
				"id": "l371_waterway_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(2.55, 0.02, -26.4),
				"yaw": -0.25,
				"material_preset": "oak_aged",
				"zone": "黏稠猩红水道",
			},
			{
				"id": "l371_atrium_bench_w",
				"kind": "recipe",
				"catalog_id": "bench",
				"pos": Vector3(-6.2, 0.24, -46.5),
				"yaw": PI * 0.5,
				"params": {"width": 2.1},
				"material_preset": "slate_honed",
				"zone": "核心蓄水池大厅",
			},
			{
				"id": "l371_rumor_booklet",
				"kind": "recipe",
				"catalog_id": "rules_booklet",
				"pos": Vector3(-1.35, 0.42, -48.6),
				"yaw": 0.42,
				"material_preset": "leather_oxblood",
				"zone": "禁忌池心石阶",
			},
			{
				"id": "l371_contradict_pages",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(1.45, 0.42, -48.8),
				"yaw": -0.55,
				"material_preset": "linen_cream",
				"zone": "禁忌池心石阶",
			},
			{
				"id": "l371_atrium_lamp_n",
				"kind": "recipe",
				"catalog_id": "caged_lamp",
				"pos": Vector3(0.0, 4.6, -57.8),
				"yaw": 0.0,
				"params": {"light_energy": 0.25},
				"material_preset": "iron_wrought",
				"zone": "核心蓄水池大厅",
			},
			{
				"id": "l371_arch_corridor_shell",
				"kind": "architectural",
				"catalog_id": "sanguine_poolrooms_shell",
				"pos": Vector3(0.0, 0.0, -32.0),
				"yaw": 0.0,
				"zone": "整体白瓷蓄水池建筑群",
			},
		],
		"interactables": [
			{
				"id": "l371_attenuation_threshold",
				"title": "光影衰减临界门槛",
				"title_en": "Attenuation Threshold",
				"anchor_world": Vector3(0.0, 1.35, -7.5),
				"dist_selected": 3.5,
				"dist_activatable": 4.2,
				"dist_potential": 9.0,
				"hotspots": [
					{
						"id": "hs_threshold_check_light",
						"part_name": "渐暗瓷砖拱门",
						"part_name_en": "Dimming Tiled Arch",
						"verb": "举灯测量光衰",
						"verb_en": "Measure Light Attenuation",
						"world_pos": Vector3(0.0, 1.35, -7.5),
						"action_id": "inspect_light_attenuation",
						"dialogue_id": "dlg_threshold_attenuation",
					},
				],
			},
			{
				"id": "l371_viscous_basin_edge",
				"title": "黏稠猩红池沿",
				"title_en": "Viscous Crimson Waterline",
				"anchor_world": Vector3(0.8, 0.55, -24.5),
				"dist_selected": 3.5,
				"dist_activatable": 4.2,
				"dist_potential": 9.0,
				"hotspots": [
					{
						"id": "hs_water_sample",
						"part_name": "暗红黏稠水面",
						"part_name_en": "Viscous Red Water",
						"verb": "探手测试阻力",
						"verb_en": "Test Water Viscosity",
						"world_pos": Vector3(0.8, 0.55, -24.5),
						"action_id": "sample_viscous_water",
						"dialogue_id": "dlg_viscous_water",
					},
				],
			},
			{
				"id": "l371_crimson_sprout_seam",
				"title": "瓷砖缝发光猩红芽",
				"title_en": "Glowing Red Sprouts",
				"anchor_world": Vector3(-2.55, 0.95, -30.5),
				"dist_selected": 3.5,
				"dist_activatable": 4.2,
				"dist_potential": 9.5,
				"hotspots": [
					{
						"id": "hs_sprout_observe",
						"part_name": "猩红发光芽丝",
						"part_name_en": "Luminous Red Sprouts",
						"verb": "俯身观察芽丝脉动",
						"verb_en": "Inspect Glowing Sprouts",
						"world_pos": Vector3(-2.55, 0.95, -30.5),
						"action_id": "inspect_red_sprouts",
						"dialogue_id": "dlg_red_sprouts",
					},
				],
			},
			{
				"id": "l371_sanguine_steps_notes",
				"title": "禁忌池心石阶与传闻笔记",
				"title_en": "Forbidden Steps & Rumor Notes",
				"anchor_world": Vector3(0.0, 0.75, -49.2),
				"dist_selected": 4.0,
				"dist_activatable": 4.8,
				"dist_potential": 11.0,
				"hotspots": [
					{
						"id": "hs_rumor_notes_read",
						"part_name": "矛盾传闻笔记",
						"part_name_en": "Contradictory Rumor Notes",
						"verb": "比对前人笔迹",
						"verb_en": "Compare Explorer Notes",
						"world_pos": Vector3(-1.35, 0.65, -48.6),
						"action_id": "read_contradictory_notes",
						"dialogue_id": "dlg_contradictory_notes",
					},
					{
						"id": "hs_chant_steps_resist",
						"part_name": "浸水池心石阶",
						"part_name_en": "Submerged Basin Steps",
						"verb": "凝听远方吟唱（切勿踏下深水）",
						"verb_en": "Listen to Distant Chants",
						"world_pos": Vector3(0.0, 0.55, -51.5),
						"action_id": "resist_distant_chants",
						"unlock_when": "rumor_notes_read",
						"dialogue_id": "dlg_chant_pull_resist",
					},
				],
			},
		],
		"triggers": [
			{
				"id": "trg_threshold_darkness",
				"how": "跨过入口衰减廊自动触发",
				"source_id": "l371_attenuation_threshold",
				"condition": "行进至 z < -6.0 且回头望向入口",
				"dialogue_id": "dlg_entry_fade",
				"effect": "后方来路被浓黑吞没，提灯与环境照明同步衰减",
			},
			{
				"id": "trg_viscous_drag",
				"how": "涉入猩红浅水道触发",
				"source_id": "l371_viscous_basin_edge",
				"condition": "双足浸入黏稠红水区",
				"dialogue_id": "dlg_viscous_water",
				"effect": "步速受黏稠拉拽感拖滞，水面泛起暗红迟缓涟漪",
			},
			{
				"id": "trg_sprout_glow_reveal",
				"how": "接近瓷砖缝发光红芽触发",
				"source_id": "l371_crimson_sprout_seam",
				"condition": "进入水道深处无白光区",
				"dialogue_id": "dlg_red_sprouts",
				"effect": "瓷砖缝与池底红芽成为唯一照明，照亮浸水拱门",
			},
			{
				"id": "trg_atrium_chant_lure",
				"how": "步入核心蓄水池大厅触发",
				"source_id": "l371_sanguine_steps_notes",
				"condition": "同伴林澈靠近池心石阶且未及时喊停",
				"dialogue_id": "dlg_lin_chant_pull",
				"effect": "4.0s 催眠吟唱前摇：同伴不由自主迈向猩红池心，需按 Q/E 唤回",
			},
		],
		"dialogues": [
			{
				"id": "dlg_entry_fade",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "冷白瓷砖和泳池拱门明明与上层如出一辙，可每往前走三步，头顶的光就像被湿布拧干一样暗下去。回头看——来时的走廊已经沉进无边浓黑。",
				"text_en": "The white tiles and arches mirror the Poolrooms above, yet every few steps the light drains away. Behind you, the corridor back is already swallowed by pitch darkness.",
			},
			{
				"id": "dlg_threshold_attenuation",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "提灯光束在瓷砖墙面上只能照出两步远，再往外就像撞上一层看不见的黑纱。这里吞掉的不只是头顶的灯，连随身光源也在持续衰减。",
				"text_en": "Your lantern barely reaches two paces before fading into an invisible veil. Every light source—native or carried—progressively attenuates the deeper you go.",
			},
			{
				"id": "dlg_viscous_water",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "池水不再清澈泛蓝，而是暗沉发红、稠得像冷却的糖浆。指尖刚抽出水面，水面仍粘着细长水丝往回拉扯，仿佛舍不得放手。",
				"text_en": "The water is no longer clear blue-green, but dark, reddish, and unsettlingly viscous—clinging to your fingers as if refusing to let go.",
			},
			{
				"id": "dlg_red_sprouts",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "白瓷砖缝隙与池底石砖间钻出成簇细长的红芽，散发着微弱却刺目的猩红荧光。越往深处，这些不祥的红芽成了唯一能看清轮廓的光源。",
				"text_en": "Slender bright red sprouts emerge from the tile grout and submerged floor, pulsing with an eerie crimson glow—the only light left in the deeper reservoir.",
			},
			{
				"id": "dlg_contradictory_notes",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "册子前页写着“红水能抚平一切疲惫与耳鸣，只需踏下第三级石阶”，后页却被急促划烂：“别信红水奇效的传闻！那歌声不是在安抚你，它在把人往池底拽！”",
				"text_en": "The first pages praise the rumored 'miracle of the red water' at the third step; the back pages are slashed across in panic: 'Do not trust the rumors—the chanting is pulling us under!'",
			},
			{
				"id": "dlg_chant_pull_resist",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "蓄水池尽头的红雾深处传来极轻的合唱吟唱，低缓而温柔。理智明知水下暗藏危险，双脚却莫名想顺着湿滑石阶再向下走一步——你用力攥紧栏杆才稳住呼吸。",
				"text_en": "From the red-lit depths drifts the faintest chorus of chants. You know the basin is perilous, yet an inexplicable urge tugs you toward the submerged steps until you grip the cold rail.",
			},
			{
				"id": "dlg_lin_entry",
				"speaker": "林澈",
				"voice_profile": "hale",
				"text_zh": "这片泳池廊道不太对劲……我刚回头看了一眼，入口那段白光全灭了，退路已经看不清。别离我太远。",
				"text_en": "Something is wrong with these tiled halls... I looked back and the white light at the entrance is gone. Stay close.",
			},
			{
				"id": "dlg_lin_sprouts",
				"speaker": "林澈",
				"voice_profile": "hale",
				"text_zh": "水变黏了，踩进去像有人扯着鞋底。墙缝里那些发红光的芽看着别碰——但没有它们，前面根本伸手不见五指。",
				"text_en": "The water feels thick—dragging at my boots. Don't touch those glowing red sprouts in the grout, even if they're the only light ahead.",
			},
			{
				"id": "dlg_lin_chant_pull",
				"speaker": "林澈",
				"voice_profile": "hale",
				"text_zh": "……你听见没，池子正中好像有人在轻轻哼歌。声音好熟悉，我下去石阶看一眼红水是不是真像笔记里说的那样……",
				"text_en": "...Do you hear that faint chorus from the center of the basin? It sounds so calm... let me step down into the red water just to check...",
			},
			{
				"id": "dlg_lin_snap_back",
				"speaker": "林澈",
				"voice_profile": "hale",
				"text_zh": "呼……谢谢你拉住我！刚才脑子里一片发白，差点真顺着石阶走下去了。离池心远点，我们贴着外侧白瓷柱廊绕行。",
				"text_en": "Hah... thanks for snapping me out of it! My head went completely blank for a second. Stay off the central steps—let's skirt the outer colonnade.",
			},
		],
		"ai_routes": [
			{
				"actor_id": "scout_lin",
				"actor_name": "林澈 (Lin Che)",
				"role": "partner",
				"waypoints": [
					{
						"pos": Vector3(-0.6, 0.05, -5.5),
						"action": "在光衰门槛驻足回望被黑暗吞噬的来路",
						"rule_tag": "Rule-37.1-Fade",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_lin_entry",
					},
					{
						"pos": Vector3(0.5, 0.05, -26.0),
						"action": "在猩红水道边蹲身察看黏稠池水与瓷砖缝红芽",
						"rule_tag": "Rule-37.1-Sprout",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_lin_sprouts",
					},
					{
						"pos": Vector3(-0.4, 0.25, -49.6),
						"action": "受远方吟唱催眠影响，神情恍惚地迈向禁忌池心石阶（需玩家喊停）",
						"rule_tag": "Rule-37.1-Chant",
						"is_rule_mistake": true,
						"foreshadow_sec": 4.0,
						"dialogue_id": "dlg_lin_chant_pull",
					},
					{
						"pos": Vector3(-5.8, 0.25, -52.5),
						"action": "被唤回清醒，退至西侧浸水白瓷柱廊边缘警戒",
						"rule_tag": "Rule-37.1-Safe",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_lin_snap_back",
					},
				],
			},
		],
	}

func _on_level_ready() -> void:
	_tune_sanguine_environment()
	_build_materials()
	_arch_root = Node3D.new()
	_arch_root.name = "SanguineReservoirArchitecture"
	add_child(_arch_root)

	_build_zone1_attenuation_corridor()
	_build_zone2_crimson_waterway()
	_build_zone3_sanguine_atrium()
	_build_global_sanguine_sprouts_and_details()

	_cam = Camera3D.new()
	_cam.name = "Level37_1Camera"
	_cam.fov = 66.0
	_cam.near = 0.08
	_cam.far = 140.0
	add_child(_cam)
	set_camera_view(Vector3(0.0, 1.65, -1.2), Vector3(0.0, 1.35, -16.0))
	_cam.current = true

func _process(delta: float) -> void:
	_elapsed += delta
	# Subtle ominous breathing pulse on the crimson sprouts so the reservoir feels alive
	for i in _sprout_lights.size():
		var lt := _sprout_lights[i]
		if is_instance_valid(lt):
			var base_e: float = float(lt.get_meta("base_energy", 2.2))
			lt.light_energy = base_e * (0.92 + 0.12 * sin(_elapsed * 1.45 + float(i) * 0.85))

func set_camera_view(eye: Vector3, target: Vector3, fov_deg: float = 66.0) -> void:
	if not is_instance_valid(_cam):
		return
	_cam.fov = fov_deg
	_cam.look_at_from_position(eye, target, Vector3.UP)
	_cam.current = true

func get_level_camera() -> Camera3D:
	return _cam

func get_player_position() -> Vector3:
	return _cam.global_position if is_instance_valid(_cam) else Vector3.ZERO

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"inspect_light_attenuation":
			unlocked_flags["attenuation_measured"] = true
		"sample_viscous_water":
			unlocked_flags["water_sampled"] = true
		"inspect_red_sprouts":
			unlocked_flags["sprouts_inspected"] = true
		"read_contradictory_notes":
			unlocked_flags["rumor_notes_read"] = true
		"resist_distant_chants":
			unlocked_flags["chants_resisted"] = true

func _tune_sanguine_environment() -> void:
	# Override the bright daytime AcademyStage defaults with oppressive Level 37.1 crimson gloom,
	# while preserving readable ceramic geometry and specular highlights in gl_compatibility.
	var world_env := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.028, 0.010, 0.014)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.30, 0.16, 0.19)
		env.ambient_light_energy = 0.28
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.08
		env.tonemap_white = 3.2
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.04
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.05
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_strength = 0.95
		env.glow_bloom = 0.08
		env.glow_hdr_threshold = 0.95
		env.fog_enabled = true
		env.fog_light_color = Color(0.11, 0.025, 0.032)
		env.fog_light_energy = 0.85
		env.fog_density = 0.021
		env.fog_aerial_perspective = 0.15
		env.fog_sky_affect = 0.0

	var compat_fill := find_child("CompatibilityFillLight", true, false) as DirectionalLight3D
	if compat_fill != null:
		compat_fill.light_color = Color(0.38, 0.24, 0.28)
		compat_fill.light_energy = 0.12

func _make_ceramic_tile_texture(base_col: Color, grout_col: Color, stain_col: Color, cells: int = 4) -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var cell_px := sz / cells
	var grout_w := 1
	for y in sz:
		var cy := y / cell_px
		var ly := y % cell_px
		for x in sz:
			var cx := x / cell_px
			var lx := x % cell_px
			var is_grout := (lx < grout_w or ly < grout_w)
			if is_grout:
				img.set_pixel(x, y, grout_col)
			else:
				var h := float(((cx * 37 + cy * 73) % 11) - 5) * 0.008
				var edge_fade := 1.0
				if lx == grout_w or ly == grout_w or lx == cell_px - 1 or ly == cell_px - 1:
					edge_fade = 0.92
				var c := Color(
					clampf(base_col.r * edge_fade + h, 0.0, 1.0),
					clampf(base_col.g * edge_fade + h, 0.0, 1.0),
					clampf(base_col.b * edge_fade + h, 0.0, 1.0),
					1.0
				)
				# Subtle mineral / crimson-water dampness mottling
				var noise_v := sin(float(x) * 0.08 + float(cy)) * cos(float(y) * 0.09 - float(cx))
				if noise_v > 0.48:
					c = c.lerp(stain_col, (noise_v - 0.48) * 0.45)
				img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _make_water_ripple_texture(base_col: Color, ridge_col: Color) -> ImageTexture:
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		var fy := float(y) / float(sz) * TAU
		for x in sz:
			var fx := float(x) / float(sz) * TAU
			var w := 0.5 + 0.25 * sin(fx * 3.0 + sin(fy * 2.0)) + 0.25 * cos(fy * 4.0 - cos(fx * 3.0))
			var c := base_col.lerp(ridge_col, clampf(w, 0.0, 1.0))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_materials() -> void:
	var tex_clean := _make_ceramic_tile_texture(Color(0.86, 0.89, 0.90), Color(0.32, 0.36, 0.39), Color(0.72, 0.78, 0.79), 4)
	_tile_clean_mat = StandardMaterial3D.new()
	_tile_clean_mat.albedo_texture = tex_clean
	_tile_clean_mat.albedo_color = Color(0.95, 0.97, 0.98)
	_tile_clean_mat.uv1_triplanar = true
	_tile_clean_mat.uv1_scale = Vector3(0.85, 0.85, 0.85)
	_tile_clean_mat.roughness = 0.24
	_tile_clean_mat.metallic = 0.05
	_tile_clean_mat.clearcoat_enabled = true
	_tile_clean_mat.clearcoat = 0.62
	_tile_clean_mat.clearcoat_roughness = 0.16

	var tex_damp := _make_ceramic_tile_texture(Color(0.76, 0.74, 0.75), Color(0.24, 0.14, 0.16), Color(0.46, 0.16, 0.18), 4)
	_tile_damp_mat = StandardMaterial3D.new()
	_tile_damp_mat.albedo_texture = tex_damp
	_tile_damp_mat.albedo_color = Color(0.88, 0.82, 0.83)
	_tile_damp_mat.uv1_triplanar = true
	_tile_damp_mat.uv1_scale = Vector3(0.85, 0.85, 0.85)
	_tile_damp_mat.roughness = 0.18
	_tile_damp_mat.metallic = 0.08
	_tile_damp_mat.clearcoat_enabled = true
	_tile_damp_mat.clearcoat = 0.78
	_tile_damp_mat.clearcoat_roughness = 0.12

	var tex_dark := _make_ceramic_tile_texture(Color(0.42, 0.36, 0.38), Color(0.14, 0.06, 0.08), Color(0.28, 0.07, 0.09), 4)
	_tile_dark_mat = StandardMaterial3D.new()
	_tile_dark_mat.albedo_texture = tex_dark
	_tile_dark_mat.uv1_triplanar = true
	_tile_dark_mat.uv1_scale = Vector3(0.85, 0.85, 0.85)
	_tile_dark_mat.roughness = 0.22
	_tile_dark_mat.clearcoat_enabled = true
	_tile_dark_mat.clearcoat = 0.65
	_tile_dark_mat.clearcoat_roughness = 0.18

	# Elongated distorted reflection material for mirrored ghost columns under the crimson water
	_tile_reflect_mat = StandardMaterial3D.new()
	_tile_reflect_mat.albedo_texture = tex_damp
	_tile_reflect_mat.albedo_color = Color(0.62, 0.22, 0.25)
	_tile_reflect_mat.uv1_triplanar = true
	_tile_reflect_mat.uv1_scale = Vector3(0.75, 0.45, 0.75)
	_tile_reflect_mat.roughness = 0.30
	_tile_reflect_mat.emission_enabled = true
	_tile_reflect_mat.emission = Color(0.38, 0.06, 0.08)
	_tile_reflect_mat.emission_energy_multiplier = 0.45

	_stainless_mat = StandardMaterial3D.new()
	_stainless_mat.albedo_color = Color(0.76, 0.78, 0.80)
	_stainless_mat.metallic = 0.88
	_stainless_mat.roughness = 0.22

	var tex_entry_water := _make_water_ripple_texture(Color(0.08, 0.22, 0.24), Color(0.16, 0.32, 0.30))
	_water_entry_mat = StandardMaterial3D.new()
	_water_entry_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_entry_mat.albedo_texture = tex_entry_water
	_water_entry_mat.albedo_color = Color(0.26, 0.42, 0.44, 0.74)
	_water_entry_mat.uv1_triplanar = true
	_water_entry_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_water_entry_mat.roughness = 0.08
	_water_entry_mat.metallic = 0.14
	_water_entry_mat.clearcoat_enabled = true
	_water_entry_mat.clearcoat = 0.92
	_water_entry_mat.clearcoat_roughness = 0.06

	var tex_crimson_water := _make_water_ripple_texture(Color(0.16, 0.015, 0.022), Color(0.44, 0.045, 0.058))
	_water_crimson_mat = StandardMaterial3D.new()
	_water_crimson_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_water_crimson_mat.albedo_texture = tex_crimson_water
	_water_crimson_mat.albedo_color = Color(0.42, 0.035, 0.048, 0.68)
	_water_crimson_mat.uv1_triplanar = true
	_water_crimson_mat.uv1_scale = Vector3(0.38, 0.38, 0.38)
	_water_crimson_mat.roughness = 0.05
	_water_crimson_mat.metallic = 0.16
	_water_crimson_mat.clearcoat_enabled = true
	_water_crimson_mat.clearcoat = 0.96
	_water_crimson_mat.clearcoat_roughness = 0.05
	_water_crimson_mat.emission_enabled = true
	_water_crimson_mat.emission = Color(0.16, 0.012, 0.018)
	_water_crimson_mat.emission_energy_multiplier = 0.55
	_water_mats.append(_water_crimson_mat)

	_abyss_mat = StandardMaterial3D.new()
	_abyss_mat.albedo_color = Color(0.01, 0.005, 0.008)
	_abyss_mat.roughness = 1.0
	_abyss_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _add_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_pool_arch(parent: Node3D, arch_name: String, center_z: float, span_x: float, height: float, thickness: float, mat: Material) -> void:
	var grp := Node3D.new()
	grp.name = arch_name
	grp.position = Vector3(0.0, 0.0, center_z)
	parent.add_child(grp)

	var pier_w := 0.72
	var side_x := span_x * 0.5 - pier_w * 0.5
	var spring_h := height * 0.62
	_add_box(grp, "PierL", Vector3(pier_w, spring_h, thickness), Vector3(-side_x, spring_h * 0.5, 0.0), mat)
	_add_box(grp, "PierR", Vector3(pier_w, spring_h, thickness), Vector3(side_x, spring_h * 0.5, 0.0), mat)

	# Stepped Poolrooms semicircular arch segments
	var inner_r := (span_x - pier_w * 2.0) * 0.5
	var segs := 9
	for i in segs:
		var a0 := PI * float(i) / float(segs)
		var a1 := PI * float(i + 1) / float(segs)
		var am := (a0 + a1) * 0.5
		var seg_len := inner_r * (a1 - a0) * 1.18
		var rx := cos(am) * (inner_r + 0.24)
		var ry := spring_h + sin(am) * (inner_r + 0.24)
		var rot_z := rad_to_deg(am - PI * 0.5)
		_add_box(grp, "Voussoir_%d" % i, Vector3(seg_len, 0.50, thickness), Vector3(rx, ry, 0.0), mat, Vector3(0.0, 0.0, rot_z))

	# Spandrel header bar up to ceiling
	var top_bar_y := spring_h + inner_r + 0.55
	var rem_h := maxf(0.45, height - top_bar_y + 0.45)
	_add_box(grp, "SpandrelTop", Vector3(span_x, rem_h, thickness), Vector3(0.0, top_bar_y + rem_h * 0.5 - 0.2, 0.0), mat)

func _add_pool_ladder(parent: Node3D, ladder_name: String, pos: Vector3, yaw_deg: float = 0.0) -> void:
	var grp := Node3D.new()
	grp.name = ladder_name
	grp.position = pos
	grp.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(grp)

	for sx: float in [-0.26, 0.26]:
		var rail := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.025
		cm.bottom_radius = 0.025
		cm.height = 1.95
		rail.mesh = cm
		rail.position = Vector3(sx, 0.45, 0.0)
		rail.material_override = _stainless_mat
		grp.add_child(rail)

		var top_loop := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.05, 0.05, 0.38)
		top_loop.mesh = lm
		top_loop.position = Vector3(sx, 1.42, -0.18)
		top_loop.material_override = _stainless_mat
		grp.add_child(top_loop)

	for r in 4:
		var rung := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.52, 0.045, 0.08)
		rung.mesh = bm
		rung.position = Vector3(0.0, -0.32 + float(r) * 0.34, 0.0)
		rung.material_override = _stainless_mat
		grp.add_child(rung)

func _add_omni(parent: Node3D, light_name: String, pos: Vector3, col: Color, energy: float, rng: float, atten: float = 1.35, track_pulse: bool = false) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.name = light_name
	lt.position = pos
	lt.light_color = col
	lt.light_energy = energy
	lt.omni_range = rng
	lt.omni_attenuation = atten
	lt.shadow_enabled = false
	lt.set_meta("base_energy", energy)
	parent.add_child(lt)
	if track_pulse:
		_sprout_lights.append(lt)
	return lt

func _add_red_sprout_cluster(parent: Node3D, cluster_name: String, pos: Vector3, count: int = 7, scale_mul: float = 1.0, add_light: bool = true, light_energy: float = 2.4, light_range: float = 8.5, normal_dir: Vector3 = Vector3.UP) -> void:
	var grp := Node3D.new()
	grp.name = cluster_name
	grp.position = pos
	parent.add_child(grp)

	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.45, 0.04, 0.05)
	stem_mat.emission_enabled = true
	stem_mat.emission = Color(0.95, 0.09, 0.08)
	stem_mat.emission_energy_multiplier = 2.2
	stem_mat.roughness = 0.35

	var bud_mat := StandardMaterial3D.new()
	bud_mat.albedo_color = Color(1.0, 0.22, 0.18)
	bud_mat.emission_enabled = true
	bud_mat.emission = Color(1.0, 0.14, 0.11)
	bud_mat.emission_energy_multiplier = 4.4
	bud_mat.roughness = 0.20
	_sprout_materials.append(bud_mat)

	var basis_align := Basis.IDENTITY
	if not normal_dir.is_equal_approx(Vector3.UP):
		var up_v := normal_dir.normalized()
		var side_v := Vector3.FORWARD.cross(up_v)
		if side_v.length_squared() < 0.001:
			side_v = Vector3.RIGHT.cross(up_v)
		side_v = side_v.normalized()
		var fwd_v := up_v.cross(side_v).normalized()
		basis_align = Basis(side_v, up_v, fwd_v)
	grp.basis = basis_align

	for i in count:
		var ang := TAU * float(i) / float(count) + float(i % 3) * 0.27
		var rad := (0.04 + 0.14 * float((i * 5) % 7) / 6.0) * scale_mul
		var h := (0.28 + 0.34 * float((i * 3 + 1) % 5) / 4.0) * scale_mul
		var tilt_x := sin(ang) * 22.0
		var tilt_z := cos(ang) * 22.0

		var stalk_holder := Node3D.new()
		stalk_holder.position = Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		stalk_holder.rotation_degrees = Vector3(tilt_x, rad_to_deg(ang), tilt_z)
		grp.add_child(stalk_holder)

		var stem := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.011 * scale_mul
		cm.bottom_radius = 0.024 * scale_mul
		cm.height = h
		stem.mesh = cm
		stem.position = Vector3(0.0, h * 0.5, 0.0)
		stem.material_override = stem_mat
		stalk_holder.add_child(stem)

		var bud := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = (0.036 + 0.014 * float(i % 3)) * scale_mul
		sm.height = sm.radius * 2.3
		bud.mesh = sm
		bud.position = Vector3(0.0, h + sm.radius * 0.5, 0.0)
		bud.material_override = bud_mat
		stalk_holder.add_child(bud)

	if add_light:
		_add_omni(grp, "SproutGlow", Vector3(0.0, 0.38 * scale_mul, 0.0), Color(1.0, 0.16, 0.14), light_energy, light_range, 1.3, true)

func _build_zone1_attenuation_corridor() -> void:
	# Zone 1: z = +2.5 to -18.0 (Width 6.4m, Height 4.6m)
	# Entry retains faint cool-white ceramic Poolrooms look, then light progressively attenuates.
	var z1 := Node3D.new()
	z1.name = "Zone1_AttenuationThreshold"
	_arch_root.add_child(z1)

	# Pitch-black encroaching void behind the entrance (z = +2.5)
	_add_box(z1, "BackAbyssWall", Vector3(6.8, 5.2, 0.4), Vector3(0.0, 2.3, 2.6), _abyss_mat)

	# Side walkways + central shallow water trough
	_add_box(z1, "WalkwayL", Vector3(1.5, 0.55, 20.8), Vector3(-2.45, -0.25, -7.8), _tile_clean_mat)
	_add_box(z1, "WalkwayR", Vector3(1.5, 0.55, 20.8), Vector3(2.45, -0.25, -7.8), _tile_clean_mat)
	_add_box(z1, "TroughFloor", Vector3(3.6, 0.25, 20.8), Vector3(0.0, -0.78, -7.8), _tile_damp_mat)

	# Transitioning water: murky cool-teal near entry -> dark reddish-murk deeper in
	_add_box(z1, "EntryWaterClear", Vector3(3.45, 0.04, 10.5), Vector3(0.0, -0.14, -2.6), _water_entry_mat)
	_add_box(z1, "EntryWaterCrimsonTransition", Vector3(3.45, 0.04, 10.6), Vector3(0.0, -0.135, -13.0), _water_crimson_mat)

	# Walls & vaulted ceiling
	_add_box(z1, "WallL", Vector3(0.35, 4.9, 20.8), Vector3(-3.35, 2.35, -7.8), _tile_clean_mat)
	_add_box(z1, "WallR", Vector3(0.35, 4.9, 20.8), Vector3(3.35, 2.35, -7.8), _tile_clean_mat)
	_add_box(z1, "Ceiling", Vector3(7.0, 0.35, 20.8), Vector3(0.0, 4.75, -7.8), _tile_clean_mat)

	# Skylight-like recessed cold-white luminaire near entry (the only dying white light)
	var skylight_mat := StandardMaterial3D.new()
	skylight_mat.albedo_color = Color(0.85, 0.94, 0.98)
	skylight_mat.emission_enabled = true
	skylight_mat.emission = Color(0.76, 0.90, 0.96)
	skylight_mat.emission_energy_multiplier = 2.6
	_add_box(z1, "EntrySkylightPanel", Vector3(2.4, 0.08, 3.0), Vector3(0.0, 4.55, -2.4), skylight_mat)

	# Dimmed second skylight panel halfway down (fading out)
	var fading_mat := StandardMaterial3D.new()
	fading_mat.albedo_color = Color(0.36, 0.42, 0.45)
	fading_mat.emission_enabled = true
	fading_mat.emission = Color(0.30, 0.38, 0.42)
	fading_mat.emission_energy_multiplier = 0.65
	_add_box(z1, "FadingSkylightPanel", Vector3(2.2, 0.08, 2.6), Vector3(0.0, 4.55, -9.8), fading_mat)

	# Repeating Poolrooms arches framing the progressive attenuation
	for az: float in [-1.8, -6.4, -11.0, -15.6]:
		var mat_use := _tile_clean_mat if az > -9.0 else _tile_damp_mat
		_add_pool_arch(z1, "CorridorArch_%.0f" % absf(az), az, 6.4, 4.6, 0.55, mat_use)

	# Pool ladder descending into the shallow channel near the threshold
	_add_pool_ladder(z1, "EntryPoolLadder", Vector3(1.68, -0.05, -6.0), 90.0)

	# Progressive light attenuation: bright cool-white -> faint sickly grey-teal -> ominous crimson hint
	_add_omni(z1, "Light_EntryCool", Vector3(0.0, 3.8, -2.5), Color(0.76, 0.90, 0.96), 4.2, 14.0, 1.35)
	_add_omni(z1, "Light_MidAttenuated", Vector3(0.0, 3.5, -9.8), Color(0.55, 0.68, 0.72), 1.45, 10.0, 1.55)
	_add_omni(z1, "Light_DeepRedBleed", Vector3(0.0, 2.4, -16.8), Color(0.95, 0.22, 0.20), 1.55, 10.5, 1.4, true)

	# First small warning cluster of red sprouts emerging from the tile seam at z = -15.8
	_add_red_sprout_cluster(z1, "ThresholdSproutHint_L", Vector3(-1.68, -0.08, -14.8), 5, 0.85, true, 1.6, 6.5, Vector3.UP)
	_add_red_sprout_cluster(z1, "ThresholdSproutHint_R", Vector3(1.68, -0.08, -17.0), 6, 0.95, true, 1.8, 7.0, Vector3.UP)

func _build_zone2_crimson_waterway() -> void:
	# Zone 2: z = -18.0 to -38.0 (Width 7.4m, Height 5.0m)
	# Fully viscous crimson waterway lit exclusively by bright red sprouts in tile seams and submerged floor.
	var z2 := Node3D.new()
	z2.name = "Zone2_CrimsonWaterway"
	_arch_root.add_child(z2)

	# Side walkways + deeper crimson basin trough
	_add_box(z2, "WalkwayL", Vector3(1.35, 0.55, 20.4), Vector3(-3.02, -0.22, -28.0), _tile_damp_mat)
	_add_box(z2, "WalkwayR", Vector3(1.35, 0.55, 20.4), Vector3(3.02, -0.22, -28.0), _tile_damp_mat)
	_add_box(z2, "SubmergedFloor", Vector3(5.2, 0.30, 20.4), Vector3(0.0, -1.25, -28.0), _tile_dark_mat)
	_add_box(z2, "CrimsonWaterSurface", Vector3(4.85, 0.04, 20.4), Vector3(0.0, -0.12, -28.0), _water_crimson_mat)

	# Submerged nonsensical Poolrooms tiled divider blocks & stepped plinths
	_add_box(z2, "SubmergedPlinth1", Vector3(1.6, 0.95, 2.2), Vector3(-1.15, -0.62, -23.2), _tile_damp_mat)
	_add_box(z2, "SubmergedPlinth2", Vector3(1.5, 1.05, 2.0), Vector3(1.25, -0.58, -31.8), _tile_damp_mat)
	_add_box(z2, "CentralSteppingBlock", Vector3(1.8, 0.85, 1.8), Vector3(0.0, -0.46, -27.6), _tile_damp_mat)

	# Mirrored reflection strips under the water for arches & dividers
	_add_box(z2, "WaterReflectPlinth1", Vector3(1.5, 1.6, 2.1), Vector3(-1.15, -1.02, -23.2), _tile_reflect_mat)
	_add_box(z2, "WaterReflectPlinth2", Vector3(1.4, 1.6, 1.9), Vector3(1.25, -1.02, -31.8), _tile_reflect_mat)

	# Outer tiled walls & high ceiling
	_add_box(z2, "WallL", Vector3(0.4, 5.4, 20.4), Vector3(-3.85, 2.55, -28.0), _tile_damp_mat)
	_add_box(z2, "WallR", Vector3(0.4, 5.4, 20.4), Vector3(3.85, 2.55, -28.0), _tile_damp_mat)
	_add_box(z2, "Ceiling", Vector3(8.1, 0.4, 20.4), Vector3(0.0, 5.15, -28.0), _tile_dark_mat)

	# Side dark alcove doorways (nonsensical Poolrooms side passages swallowed in blackness)
	for side_z: float in [-22.5, -33.0]:
		_add_box(z2, "DarkAlcoveL_%.0f" % absf(side_z), Vector3(0.18, 2.8, 2.2), Vector3(-3.62, 1.4, side_z), _abyss_mat)
		_add_box(z2, "DarkAlcoveR_%.0f" % absf(side_z), Vector3(0.18, 2.8, 2.2), Vector3(3.62, 1.4, side_z), _abyss_mat)

	# Monumental Poolrooms arches along the crimson waterway
	for az: float in [-20.0, -25.6, -31.2, -36.8]:
		_add_pool_arch(z2, "WaterwayArch_%.0f" % absf(az), az, 7.4, 5.0, 0.65, _tile_damp_mat)

	# Pool ladder descending into the viscous crimson water
	_add_pool_ladder(z2, "WaterwayLadderR", Vector3(2.32, -0.05, -24.2), 90.0)

	# Bright Red Sprout clusters erupting from grout seams, submerged plinths, and walls
	_add_red_sprout_cluster(z2, "WaterwaySprout_Floor1", Vector3(-1.15, -0.14, -22.6), 9, 1.25, true, 3.2, 10.5, Vector3.UP)
	_add_red_sprout_cluster(z2, "WaterwaySprout_WallL1", Vector3(-3.58, 0.92, -25.2), 7, 1.05, true, 2.5, 9.0, Vector3.RIGHT)
	_add_red_sprout_cluster(z2, "WaterwaySprout_Center", Vector3(0.15, -0.06, -27.5), 10, 1.35, true, 3.6, 11.5, Vector3.UP)
	_add_red_sprout_cluster(z2, "WaterwaySprout_WallL2", Vector3(-3.58, 0.85, -30.5), 8, 1.15, true, 2.9, 9.5, Vector3.RIGHT)
	_add_red_sprout_cluster(z2, "WaterwaySprout_Floor2", Vector3(1.25, -0.10, -31.8), 9, 1.28, true, 3.4, 11.0, Vector3.UP)
	_add_red_sprout_cluster(z2, "WaterwaySprout_WallR2", Vector3(3.58, 1.05, -34.6), 7, 1.05, true, 2.6, 9.5, Vector3.LEFT)

func _build_zone3_sanguine_atrium() -> void:
	# Zone 3: z = -38.0 to -66.0 (Width 26.0m, Height 9.6m)
	# Cavernous Sanguine Basin hall: towering submerged white-ceramic columns casting elongated
	# distorted reflections in the crimson water, forbidden central steps, hypnotic red glow.
	var z3 := Node3D.new()
	z3.name = "Zone3_SanguineAtrium"
	_arch_root.add_child(z3)

	# Outer perimeter raised tiled promenade + deep basin floor
	_add_box(z3, "AtriumBasinFloor", Vector3(26.0, 0.4, 28.0), Vector3(0.0, -3.6, -52.0), _tile_dark_mat)
	_add_box(z3, "AtriumCrimsonWater", Vector3(25.2, 0.05, 27.6), Vector3(0.0, -0.10, -52.0), _water_crimson_mat)

	# Perimeter tiled walkways (West, East, South entry ledge, North far sanctuary ledge)
	_add_box(z3, "PromenadeW", Vector3(3.2, 0.65, 28.0), Vector3(-11.4, -0.08, -52.0), _tile_damp_mat)
	_add_box(z3, "PromenadeE", Vector3(3.2, 0.65, 28.0), Vector3(11.4, -0.08, -52.0), _tile_damp_mat)
	_add_box(z3, "PromenadeS_L", Vector3(9.4, 0.65, 3.4), Vector3(-8.3, -0.08, -39.7), _tile_damp_mat)
	_add_box(z3, "PromenadeS_R", Vector3(9.4, 0.65, 3.4), Vector3(8.3, -0.08, -39.7), _tile_damp_mat)
	_add_box(z3, "PromenadeN", Vector3(26.0, 0.65, 4.0), Vector3(0.0, -0.08, -64.0), _tile_damp_mat)

	# Atrium enclosing walls & coffered high ceiling
	_add_box(z3, "AtriumWallW", Vector3(0.5, 10.2, 28.4), Vector3(-13.2, 4.9, -52.0), _tile_damp_mat)
	_add_box(z3, "AtriumWallE", Vector3(0.5, 10.2, 28.4), Vector3(13.2, 4.9, -52.0), _tile_damp_mat)
	_add_box(z3, "AtriumWallN", Vector3(26.8, 10.2, 0.5), Vector3(0.0, 4.9, -66.1), _tile_damp_mat)
	_add_box(z3, "AtriumWallS_L", Vector3(9.6, 10.2, 0.5), Vector3(-8.5, 4.9, -37.9), _tile_damp_mat)
	_add_box(z3, "AtriumWallS_R", Vector3(9.6, 10.2, 0.5), Vector3(8.5, 4.9, -37.9), _tile_damp_mat)
	_add_box(z3, "AtriumWallS_Top", Vector3(8.0, 5.0, 0.5), Vector3(0.0, 7.5, -37.9), _tile_damp_mat)
	_add_box(z3, "AtriumCeiling", Vector3(27.0, 0.5, 28.6), Vector3(0.0, 9.85, -52.0), _tile_dark_mat)

	# Upper Poolrooms gallery arches along East & West walls for vertical scale
	for gz: float in [-43.0, -49.0, -55.0, -61.0]:
		_add_box(z3, "WestBlindArch_%.0f" % absf(gz), Vector3(0.45, 5.2, 3.2), Vector3(-12.75, 2.8, gz), _abyss_mat)
		_add_box(z3, "EastBlindArch_%.0f" % absf(gz), Vector3(0.45, 5.2, 3.2), Vector3(12.75, 2.8, gz), _abyss_mat)
		# Ceiling tie-beams spanning the atrium
		_add_box(z3, "CeilingBeam_%.0f" % absf(gz), Vector3(26.0, 0.75, 0.85), Vector3(0.0, 9.25, gz), _tile_damp_mat)

	# Monumental submerged white-ceramic colonnade (2 rows x 4 tall columns)
	# + elongated distorted reflection columns beneath the semi-translucent crimson water!
	var col_xs: Array[float] = [-6.2, 6.2]
	var col_zs: Array[float] = [-43.5, -49.5, -55.5, -61.2]
	for cx in col_xs:
		for cz in col_zs:
			var col_tag := "Col_%s_%.0f" % ["W" if cx < 0.0 else "E", absf(cz)]
			# Plinth just breaking the crimson waterline
			_add_box(z3, col_tag + "_Plinth", Vector3(1.65, 0.85, 1.65), Vector3(cx, 0.15, cz), _tile_damp_mat)
			# Tall white ceramic shaft reaching the ceiling
			_add_box(z3, col_tag + "_Shaft", Vector3(1.22, 8.95, 1.22), Vector3(cx, 5.05, cz), _tile_clean_mat)
			# Capital under ceiling beam
			_add_box(z3, col_tag + "_Cap", Vector3(1.68, 0.55, 1.68), Vector3(cx, 9.15, cz), _tile_damp_mat)
			# Elongated distorted reflection beneath the crimson water surface
			_add_box(z3, col_tag + "_Reflection", Vector3(1.12, 3.35, 1.12), Vector3(cx, -1.85, cz), _tile_reflect_mat, Vector3(1.8, 0.0, -1.5))

	# Longitudinal overhead architrave beams linking each colonnade row
	for cx in col_xs:
		_add_box(z3, "ColonnadeBeam_%s" % ("W" if cx < 0.0 else "E"), Vector3(1.35, 0.95, 24.5), Vector3(cx, 8.95, -52.2), _tile_damp_mat)

	# Central approach bridge & Forbidden Sanguine Basin Steps (禁忌池心石阶)
	# Bridge leads from corridor exit (z = -38.0) to the central platform (z = -48.5)
	_add_box(z3, "CentralCauseway", Vector3(3.8, 0.65, 11.4), Vector3(0.0, -0.04, -43.5), _tile_damp_mat)
	_add_box(z3, "CentralCausewayReflect", Vector3(3.6, 1.4, 11.2), Vector3(0.0, -1.05, -43.5), _tile_reflect_mat)

	# Central ritual/pool platform where contradictory rumor notes rest
	_add_box(z3, "CentralPlatform", Vector3(5.6, 0.72, 3.6), Vector3(0.0, 0.02, -48.8), _tile_damp_mat)

	# 4 wide tiled steps descending directly into the deep crimson reservoir toward the chants
	for s in 4:
		var step_y := 0.14 - float(s) * 0.24
		var step_z := -50.9 - float(s) * 0.95
		var step_w := 4.8 + float(s) * 0.5
		_add_box(z3, "ForbiddenStep_%d" % s, Vector3(step_w, 0.32, 1.05), Vector3(0.0, step_y, step_z), _tile_damp_mat)

	# Stainless handrail beside the descending steps
	_add_pool_ladder(z3, "AtriumBasinLadder", Vector3(2.55, 0.10, -50.6), 180.0)

	# Distant hypnotic crimson altar/archway at the far north end (source of the faintest chorus of chants)
	_add_pool_arch(z3, "FarChantSanctuaryArch", -63.4, 8.4, 7.6, 0.95, _tile_damp_mat)
	_add_box(z3, "FarChantAbyssPortal", Vector3(6.2, 6.2, 0.35), Vector3(0.0, 3.0, -65.5), _abyss_mat)

	# Layered crimson lighting across the atrium so columns, reflections, and steps read clearly
	_add_omni(z3, "AtriumCoreRedGlow", Vector3(0.0, 2.2, -52.5), Color(1.0, 0.14, 0.14), 5.6, 22.0, 1.18, true)
	_add_omni(z3, "AtriumUpperRedWash", Vector3(0.0, 7.4, -51.0), Color(0.88, 0.16, 0.18), 4.2, 26.0, 1.12)
	_add_omni(z3, "AtriumColonnadeW", Vector3(-6.2, 3.4, -49.5), Color(0.95, 0.20, 0.18), 3.4, 16.0, 1.25, true)
	_add_omni(z3, "AtriumColonnadeE", Vector3(6.2, 3.4, -49.5), Color(0.95, 0.20, 0.18), 3.4, 16.0, 1.25, true)
	_add_omni(z3, "AtriumColonnadeFarW", Vector3(-6.2, 3.6, -58.5), Color(0.92, 0.14, 0.16), 3.2, 16.0, 1.25)
	_add_omni(z3, "AtriumColonnadeFarE", Vector3(6.2, 3.6, -58.5), Color(0.92, 0.14, 0.16), 3.2, 16.0, 1.25)
	_add_omni(z3, "AtriumFarChantHalo", Vector3(0.0, 3.4, -62.5), Color(1.0, 0.11, 0.12), 5.0, 18.0, 1.20, true)
	# Subtle cool rim near the south causeway transition so foreground white tile edges catch contrast
	_add_omni(z3, "AtriumEntryRim", Vector3(0.0, 3.8, -41.0), Color(0.72, 0.42, 0.46), 2.4, 15.0, 1.35)

func _build_global_sanguine_sprouts_and_details() -> void:
	# Dense glowing crimson sprouts ringing the central steps, column bases, and far chant arch
	var sroot := Node3D.new()
	sroot.name = "AtriumCrimsonSprouts"
	_arch_root.add_child(sroot)

	# Ringing the forbidden central steps
	_add_red_sprout_cluster(sroot, "StepSprout_L1", Vector3(-2.55, 0.06, -50.2), 10, 1.35, true, 3.0, 10.0, Vector3.UP)
	_add_red_sprout_cluster(sroot, "StepSprout_R1", Vector3(2.55, 0.06, -50.2), 10, 1.35, true, 3.0, 10.0, Vector3.UP)
	_add_red_sprout_cluster(sroot, "StepSprout_L2", Vector3(-3.05, -0.10, -53.0), 11, 1.50, false)
	_add_red_sprout_cluster(sroot, "StepSprout_R2", Vector3(3.05, -0.10, -53.0), 11, 1.50, false)
	_add_red_sprout_cluster(sroot, "BasinCenterSprout", Vector3(0.0, -0.12, -55.8), 14, 1.75, true, 4.2, 13.0, Vector3.UP)

	# Sprouts clinging to submerged white column plinths
	for cz: float in [-43.5, -49.5, -55.5, -61.2]:
		_add_red_sprout_cluster(sroot, "ColSproutW_%.0f" % absf(cz), Vector3(-5.32, 0.02, cz), 8, 1.20, false)
		_add_red_sprout_cluster(sroot, "ColSproutE_%.0f" % absf(cz), Vector3(5.32, 0.02, cz), 8, 1.20, false)

	# Far chant arch sprouts framing the hypnotic depths
	_add_red_sprout_cluster(sroot, "FarArchSprout_L", Vector3(-3.4, 0.10, -62.6), 12, 1.60, false)
	_add_red_sprout_cluster(sroot, "FarArchSprout_R", Vector3(3.4, 0.10, -62.6), 12, 1.60, false)
