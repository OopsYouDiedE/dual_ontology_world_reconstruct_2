extends "res://framework/level/AcademyLevelBase.gd"
class_name Level37_1SanguineReservoirLevel
## Backrooms Sub-Level 37.1 — "The Sanguine Reservoir" (猩红蓄水池).
## Modular scene-first architecture built on the AcademyLevelBase declarative pipeline.
## All architectural geometry is authored in `level_37_1.tscn` via modular `rooms/*.tscn`,
## `parts/*.tscn`, and editor-live `@tool` `Level37_1ProceduralReservoir3D`.
## This script declares the level manifest, resolves the Visitor camera, handles
## level interactions, and tunes lightweight runtime atmosphere for OpenGL Compatibility.

var _visitor: CharacterBody3D
var _override_cam: Camera3D


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_37_1",
		"title": "Level 37.1 · The Sanguine Reservoir（猩红蓄水池）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Modular architectural zones authored in level_37_1.tscn
			{
				"id": "l371_transition_hall_shell",
				"kind": "architectural",
				"catalog_id": "sanguine_transition_hall",
				"pos": Vector3(0.0, 0.0, 0.0),
				"yaw": 0.0,
				"zone": "光源衰减过渡廊",
			},
			{
				"id": "l371_sanguine_channels_shell",
				"kind": "architectural",
				"catalog_id": "sanguine_channels_junction",
				"pos": Vector3(0.0, 0.0, -14.0),
				"yaw": 0.0,
				"zone": "黏稠猩红水道",
			},
			{
				"id": "l371_chanting_atrium_shell",
				"kind": "architectural",
				"catalog_id": "sanguine_chanting_atrium",
				"pos": Vector3(0.0, 0.0, -29.0),
				"yaw": 0.0,
				"zone": "核心蓄水池大厅",
			},
			{
				"id": "l371_procedural_sanguine_wing",
				"kind": "architectural",
				"catalog_id": "sanguine_procedural_wing",
				"pos": Vector3(14.0, 0.0, -14.0),
				"yaw": 0.0,
				"zone": "东侧程序化猩红水道侧翼",
			},
			# Catalog recipe props positioned cleanly along side walkways
			{
				"id": "l371_entry_bench",
				"kind": "recipe",
				"catalog_id": "bench",
				"pos": Vector3(-5.6, 0.0, 4.6),
				"yaw": PI * 0.5,
				"params": {"width": 1.9},
				"material_preset": "slate_honed",
				"zone": "光源衰减过渡廊",
			},
			{
				"id": "l371_threshold_lamp",
				"kind": "recipe",
				"catalog_id": "caged_lamp",
				"pos": Vector3(5.6, 2.45, 3.2),
				"yaw": -PI * 0.5,
				"params": {"light_energy": 0.85},
				"material_preset": "iron_wrought",
				"zone": "光源衰减过渡廊",
			},
			{
				"id": "l371_entry_notes",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(-5.55, 0.50, 4.55),
				"yaw": 0.35,
				"material_preset": "linen_cream",
				"zone": "光源衰减过渡廊",
			},
			{
				"id": "l371_waterway_lamp",
				"kind": "recipe",
				"catalog_id": "caged_lamp",
				"pos": Vector3(-5.8, 2.35, -14.0),
				"yaw": PI * 0.5,
				"params": {"light_energy": 0.35},
				"material_preset": "iron_wrought",
				"zone": "黏稠猩红水道",
			},
			{
				"id": "l371_waterway_crates",
				"kind": "recipe",
				"catalog_id": "crates",
				"pos": Vector3(5.85, 0.46, -19.8),
				"yaw": -0.25,
				"material_preset": "oak_aged",
				"zone": "黏稠猩红水道",
			},
			{
				"id": "l371_atrium_bench_w",
				"kind": "recipe",
				"catalog_id": "bench",
				"pos": Vector3(-6.8, 0.0, -29.0),
				"yaw": PI * 0.5,
				"params": {"width": 2.1},
				"material_preset": "slate_honed",
				"zone": "核心蓄水池大厅",
			},
			{
				"id": "l371_rumor_booklet",
				"kind": "recipe",
				"catalog_id": "rules_booklet",
				"pos": Vector3(-4.15, 0.88, -22.45),
				"yaw": 0.42,
				"material_preset": "leather_oxblood",
				"zone": "禁忌池心石阶",
			},
			{
				"id": "l371_contradict_pages",
				"kind": "recipe",
				"catalog_id": "loose_papers",
				"pos": Vector3(4.15, 0.88, -22.45),
				"yaw": -0.55,
				"material_preset": "linen_cream",
				"zone": "禁忌池心石阶",
			},
			{
				"id": "l371_atrium_lamp_n",
				"kind": "recipe",
				"catalog_id": "caged_lamp",
				"pos": Vector3(0.0, 4.4, -36.2),
				"yaw": 0.0,
				"params": {"light_energy": 0.25},
				"material_preset": "iron_wrought",
				"zone": "核心蓄水池大厅",
			},
		],
		"interactables": [
			{
				"id": "l371_attenuation_threshold",
				"title": "光影衰减临界门槛",
				"title_en": "Attenuation Threshold",
				"anchor_world": Vector3(0.0, 1.35, -2.0),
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
						"world_pos": Vector3(0.0, 1.35, -2.0),
						"action_id": "inspect_light_attenuation",
						"dialogue_id": "dlg_threshold_attenuation",
					},
				],
			},
			{
				"id": "l371_viscous_basin_edge",
				"title": "黏稠猩红池沿",
				"title_en": "Viscous Crimson Waterline",
				"anchor_world": Vector3(0.8, 0.55, -14.0),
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
						"world_pos": Vector3(0.8, 0.55, -14.0),
						"action_id": "sample_viscous_water",
						"dialogue_id": "dlg_viscous_water",
					},
				],
			},
			{
				"id": "l371_crimson_sprout_seam",
				"title": "瓷砖缝发光猩红芽",
				"title_en": "Glowing Red Sprouts",
				"anchor_world": Vector3(-1.68, 0.95, -17.38),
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
						"world_pos": Vector3(-1.68, 0.95, -17.38),
						"action_id": "inspect_red_sprouts",
						"dialogue_id": "dlg_red_sprouts",
					},
				],
			},
			{
				"id": "l371_sanguine_steps_notes",
				"title": "禁忌池心石阶与传闻笔记",
				"title_en": "Forbidden Steps & Rumor Notes",
				"anchor_world": Vector3(0.0, 0.75, -23.4),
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
						"world_pos": Vector3(-4.15, 0.85, -22.45),
						"action_id": "read_contradictory_notes",
						"dialogue_id": "dlg_contradictory_notes",
					},
					{
						"id": "hs_chant_steps_resist",
						"part_name": "浸水池心石阶",
						"part_name_en": "Submerged Basin Steps",
						"verb": "凝听远方吟唱（切勿踏下深水）",
						"verb_en": "Listen to Distant Chants",
						"world_pos": Vector3(0.0, 0.45, -24.2),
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
				"condition": "行进至 z < -2.0 且回头望向入口",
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
						"pos": Vector3(-0.8, 0.05, 1.5),
						"action": "在光衰门槛驻足回望被黑暗吞噬的来路",
						"rule_tag": "Rule-37.1-Fade",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_lin_entry",
					},
					{
						"pos": Vector3(0.6, 0.05, -13.5),
						"action": "在猩红水道边蹲身察看黏稠池水与瓷砖缝红芽",
						"rule_tag": "Rule-37.1-Sprout",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_lin_sprouts",
					},
					{
						"pos": Vector3(-0.4, 0.05, -23.6),
						"action": "受远方吟唱催眠影响，神情恍惚地迈向禁忌池心石阶（需玩家喊停）",
						"rule_tag": "Rule-37.1-Chant",
						"is_rule_mistake": true,
						"foreshadow_sec": 4.0,
						"dialogue_id": "dlg_lin_chant_pull",
					},
					{
						"pos": Vector3(-6.4, 0.05, -29.0),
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


func set_camera_view(eye: Vector3, target: Vector3, fov_deg: float = 68.0) -> void:
	if not is_instance_valid(_override_cam):
		_override_cam = Camera3D.new()
		_override_cam.name = "Level37_1PreviewCamera"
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


func _resolve_visitor() -> CharacterBody3D:
	if is_instance_valid(_visitor):
		return _visitor
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	return _visitor


func _tune_sanguine_environment() -> void:
	if RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		var vp := get_viewport()
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024

	var world_env := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.045, 0.014, 0.018)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.42, 0.22, 0.25)
		env.ambient_light_energy = 0.38
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.12
		env.tonemap_white = 3.2
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.05
		env.adjustment_contrast = 1.10
		env.adjustment_saturation = 1.08
		env.glow_enabled = true
		env.glow_intensity = 0.50
		env.glow_strength = 0.90
		env.glow_bloom = 0.08
		env.glow_hdr_threshold = 0.95
		env.fog_enabled = true
		env.fog_light_color = Color(0.16, 0.036, 0.046)
		env.fog_light_energy = 0.85
		env.fog_density = 0.014
		env.fog_aerial_perspective = 0.14
		env.fog_sky_affect = 0.0

	var dir_fill := get_node_or_null("SanguineMistDirLight") as DirectionalLight3D
	if dir_fill != null:
		dir_fill.light_color = Color(0.62, 0.34, 0.38)
		dir_fill.light_energy = 0.26
		dir_fill.rotation_degrees = Vector3(-62.0, -24.0, 0.0)
