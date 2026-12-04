extends "res://framework/level/AcademyLevelBase.gd"
class_name Level1_1CorruptedCorridorLevel
## Backrooms Level 1.1 — "Corrupted Corridor" (腐化回廊 · 500m 压缩版).
## Modular scene-first architecture built on AcademyLevelBase declarative pipeline.
## All architectural geometry is authored in `level_1_1.tscn` via 5 modular Sector scenes
## (`rooms/sector_1_stable.tscn` .. `rooms/sector_5_uncompiled_seam.tscn`), reusable parts,
## and the editor-live `@tool` `Level1_1ProceduralAlcoves3D`.
## Z-axis progression from z = 0m to z = -500m across 5 distinct corruption sectors:
##   Sector 1 (   0m -> -120m): Safe Stable Zone — white painted cinder blocks, blue tile floor,
##                              Outpost 1 (M.E.G. Trading Post) & Outpost 2 (All-White Tile Checkpoint).
##   Sector 2 (-120m -> -240m): Mildly Glitched Zone — tilted floors/ramps, discolored patches,
##                              blocking metal pipes/ducts, untranslatable graffiti, noclip rifts,
##                              midway refuge alcove.
##   Sector 3 (-240m -> -350m): Dark High-Pressure Zone — 6.0m tall ceiling, irregular width,
##                              deep darkness, inexplicably lit patches, cold grey-green preservative
##                              mist, isolated outpost & M.E.G. blockade sign.
##   Sector 4 (-350m -> -440m): Writhing Monochrome Abyss — corroded fractured B&W concrete,
##                              real-time undulating walls & ribs, torn abyssal floor with
##                              jagged narrow bridge, floating debris & pale-rimmed shadow figures.
##   Sector 5 (-440m -> -500m): Peristaltic Crushing Void (吞咽式畸变肋骨深渊) —
##                              escalated monochrome writhing horror, counter-rotating giant
##                              rib-rings, towering gazing silhouettes, and an isolated stark-pale
##                              impossible doorframe enclosing a pitch-black singularity slit.

const TOTAL_LENGTH := 500.0

var _visitor: CharacterBody3D
var _override_cam: Camera3D
var _world_env: WorldEnvironment
var _fill_light: DirectionalLight3D
var _current_sector := 0
var _strobe_light: OmniLight3D
var _strobe_time := 0.0

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_1_1",
		"title": "Level 1.1 · Corrupted Corridor（腐化回廊 · 500m）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Sector 1 — Outpost 1 (M.E.G. Trading Post, z = -30m..-40m)
			{"id": "s1_outpost1_alcove", "kind": "architectural", "catalog_id": "outpost_alcove", "pos": Vector3(3.2, 0.0, -35.0), "yaw": 0.0, "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(3.1, 0.0, -35.0), "yaw": -PI * 0.5, "params": {"width": 1.8}, "material_preset": "oak_aged", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_board", "kind": "recipe", "catalog_id": "chalkboard", "pos": Vector3(4.5, 0.0, -33.2), "yaw": -PI * 0.5, "material_preset": "slate_honed", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-1.25, 0.0, -36.5), "yaw": PI * 0.5, "params": {"width": 1.8}, "material_preset": "oak_aged", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(3.5, 0.0, -38.5), "yaw": 0.25, "material_preset": "oak_aged", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_lamp", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(3.1, 1.12, -34.2), "yaw": 0.0, "material_preset": "brass_antique", "zone": "Sector 1 · Outpost 1 交易大厅"},
			# Sector 1 — Scattered supplies & Outpost 2 (All-White Tile Checkpoint, z = -100m..-110m)
			{"id": "s1_mid_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(-1.2, 0.0, -74.0), "yaw": 0.15, "material_preset": "oak_aged", "zone": "Sector 1 · 中段稳定廊"},
			{"id": "s1_outpost2_gate", "kind": "architectural", "catalog_id": "white_tile_checkpoint", "pos": Vector3(0.0, 0.0, -105.0), "yaw": 0.0, "zone": "Sector 1 · Outpost 2 全白瓷砖前哨"},
			{"id": "s1_outpost2_counter", "kind": "recipe", "catalog_id": "work_counter", "pos": Vector3(1.15, 0.0, -105.0), "yaw": -PI * 0.5, "material_preset": "slate_honed", "zone": "Sector 1 · Outpost 2 全白瓷砖前哨"},
			{"id": "s1_outpost2_medcab", "kind": "recipe", "catalog_id": "medicine_cabinet", "pos": Vector3(-1.35, 0.0, -106.2), "yaw": PI * 0.5, "material_preset": "linen_cream", "zone": "Sector 1 · Outpost 2 全白瓷砖前哨"},
			# Sector 2 — Glitch Corridor & Refuge Alcove (z = -120m..-240m)
			{"id": "s2_glitch_pipes", "kind": "architectural", "catalog_id": "pipe_obstruction", "pos": Vector3(0.0, 1.4, -158.0), "yaw": 0.0, "zone": "Sector 2 · 管道阻挡段"},
			{"id": "s2_graffiti_wall", "kind": "architectural", "catalog_id": "graffiti_panel", "pos": Vector3(-1.65, 1.48, -165.0), "yaw": 0.0, "zone": "Sector 2 · 未知涂鸦墙"},
			{"id": "s2_noclip_rift", "kind": "architectural", "catalog_id": "noclip_rift", "pos": Vector3(1.66, 1.35, -166.5), "yaw": 0.0, "zone": "Sector 2 · 切出失真裂隙"},
			{"id": "s2_refuge_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-2.6, 0.0, -180.0), "yaw": PI * 0.5, "params": {"width": 1.6}, "material_preset": "iron_wrought", "zone": "Sector 2 · 简易避难凹室"},
			{"id": "s2_refuge_lamp", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(-2.4, 0.52, -178.4), "yaw": 0.0, "material_preset": "brass_antique", "zone": "Sector 2 · 简易避难凹室"},
			# Sector 3 — Dark High-Pressure Zone & M.E.G. Blockade (z = -240m..-350m)
			{"id": "s3_isolated_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(3.35, 0.0, -294.0), "yaw": 0.4, "material_preset": "iron_wrought", "zone": "Sector 3 · 孤立前哨"},
			{"id": "s3_isolated_lamp", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(3.1, 0.92, -293.2), "yaw": 0.0, "material_preset": "brass_antique", "zone": "Sector 3 · 孤立前哨"},
			{"id": "s3_meg_barricade", "kind": "architectural", "catalog_id": "meg_blockade", "pos": Vector3(-0.75, 0.0, -342.0), "yaw": 0.0, "zone": "Sector 3 · M.E.G. 封锁路障"},
			# Sector 4 — Black-and-White Undulating Void (z = -350m..-440m)
			{"id": "s4_void_chasm", "kind": "architectural", "catalog_id": "undulating_void_gap", "pos": Vector3(-0.35, 0.30, -396.0), "yaw": 0.0, "zone": "Sector 4 · 蠕动单色深渊断层"},
			# Sector 5 — The Uncompiled Seam (z = -440m..-500m)
			{"id": "s5_uncompiled_arch", "kind": "architectural", "catalog_id": "uncompiled_terminal_arch", "pos": Vector3(0.0, 0.0, -496.0), "yaw": 0.0, "zone": "Sector 5 · 吞咽深渊尽头门扉"},
		],
		"interactables": [
			{
				"id": "int_outpost1_ledger",
				"title": "Outpost 1 · M.E.G. 物资登记台",
				"title_en": "Outpost 1 · M.E.G. Supply Ledger",
				"anchor_world": Vector3(3.1, 1.15, -35.0),
				"hotspots": [
					{
						"id": "hs_outpost1_register",
						"part_name": "交易与物资登记簿",
						"part_name_en": "Trade & Supply Ledger",
						"verb": "核对 500m 分段里程与补给记录",
						"verb_en": "Inspect 500m sector log & supplies",
						"world_pos": Vector3(3.1, 1.15, -35.0),
						"action_id": "read_outpost1_ledger",
						"dialogue_id": "dlg_outpost1_ledger",
					},
				],
			},
			{
				"id": "int_outpost2_checkpoint",
				"title": "Outpost 2 · 全白瓷砖边界牌",
				"title_en": "Outpost 2 · All-White Tile Checkpoint",
				"anchor_world": Vector3(1.15, 1.15, -105.0),
				"hotspots": [
					{
						"id": "hs_outpost2_note",
						"part_name": "最后稳定点日志",
						"part_name_en": "Last Stable Point Log",
						"verb": "查看前方故障段警告",
						"verb_en": "Read forward glitch-zone advisory",
						"world_pos": Vector3(1.15, 1.15, -105.0),
						"action_id": "read_outpost2_log",
						"dialogue_id": "dlg_outpost2_log",
					},
				],
			},
			{
				"id": "int_sector2_graffiti",
				"title": "Sector 2 · 无法破译的墙面涂鸦",
				"title_en": "Sector 2 · Untranslatable Wall Graffiti",
				"anchor_world": Vector3(-1.55, 1.35, -165.0),
				"hotspots": [
					{
						"id": "hs_s2_graffiti_scan",
						"part_name": "未知符号涂鸦",
						"part_name_en": "Unknown Glyph Graffiti",
						"verb": "拓印符号并观察旁侧裂隙",
						"verb_en": "Inspect symbols & nearby noclip rift",
						"world_pos": Vector3(-1.55, 1.35, -165.0),
						"action_id": "inspect_s2_graffiti",
						"dialogue_id": "dlg_s2_graffiti",
					},
				],
			},
			{
				"id": "int_sector3_blockade",
				"title": "Sector 3 · M.E.G. 封锁警告牌",
				"title_en": "Sector 3 · M.E.G. Blockade Sign",
				"anchor_world": Vector3(-0.75, 1.55, -341.2),
				"hotspots": [
					{
						"id": "hs_s3_sign_read",
						"part_name": "封锁通告牌",
						"part_name_en": "Blockade Notice",
						"verb": "阅读第四区致命警告",
						"verb_en": "Read Sector 4 lethal warning",
						"world_pos": Vector3(-0.75, 1.55, -341.2),
						"action_id": "read_s3_blockade",
						"dialogue_id": "dlg_s3_blockade",
					},
				],
			},
			{
				"id": "int_sector4_void_edge",
				"title": "Sector 4 · 蠕动深渊锯齿窄桥边沿",
				"title_en": "Sector 4 · Writhing Abyss Bridge Edge",
				"anchor_world": Vector3(-0.45, 0.85, -393.5),
				"hotspots": [
					{
						"id": "hs_s4_void_probe",
						"part_name": "撕裂混凝土桥沿",
						"part_name_en": "Torn Concrete Bridge Rim",
						"verb": "凝视下方漆黑深渊与蠕动断壁",
						"verb_en": "Peer into pitch-black chasm & writhing walls",
						"world_pos": Vector3(-0.45, 0.85, -393.5),
						"action_id": "probe_s4_void",
						"dialogue_id": "dlg_s4_void",
					},
				],
			},
			{
				"id": "int_sector5_terminal_door",
				"title": "Sector 5 · 深渊尽头孤立惨白巨门",
				"title_en": "Sector 5 · Isolated Pale Abyssal Doorframe",
				"anchor_world": Vector3(0.0, 1.6, -496.0),
				"hotspots": [
					{
						"id": "hs_s5_door_touch",
						"part_name": "漆黑奇点裂口与惨白冷边巨门框",
						"part_name_en": "Pitch-Black Rift & Pale Megalithic Doorframe",
						"verb": "凝视肋骨深渊尽头的漆黑门洞",
						"verb_en": "Gaze into the pitch-black singularity threshold",
						"world_pos": Vector3(0.0, 1.6, -496.0),
						"action_id": "observe_s5_terminal",
						"dialogue_id": "dlg_s5_terminal",
					},
				],
			},
		],
		"triggers": [
			{"id": "trg_s1_enter", "how": "进入区域自动触发", "source_id": "s1_entry_zone", "condition": "z <= -2.0m", "dialogue_id": "dlg_s1_entry", "effect": "建立 Sector 1 稳定区荧光照明与基准测距"},
			{"id": "trg_s2_glitch", "how": "跨过 Outpost 2 自动触发", "source_id": "s2_transition_zone", "condition": "z <= -120.0m", "dialogue_id": "dlg_s2_enter", "effect": "切换至 Sector 2 倾斜地面与管道故障环境"},
			{"id": "trg_s3_darkness", "how": "进入高压暗廊自动触发", "source_id": "s3_transition_zone", "condition": "z <= -240.0m", "dialogue_id": "dlg_s3_enter", "effect": "熄灭顶灯、展开冷灰绿黑雾，激活 1.8m/6.0m 交替压迫廊道与无光源孤立亮斑"},
			{"id": "trg_s4_monochrome", "how": "越过 M.E.G. 封锁线触发", "source_id": "s4_transition_zone", "condition": "z <= -350.0m", "dialogue_id": "dlg_s4_enter", "effect": "抽干色彩进入实时蠕动的破碎黑白深渊，暴露撕裂虚空与锯齿窄混凝土桥"},
			{"id": "trg_s5_seam", "how": "抵达未确认第五区触发", "source_id": "s5_transition_zone", "condition": "z <= -440.0m", "dialogue_id": "dlg_s5_enter", "effect": "步入吞咽式畸变肋骨深渊，反向扭转巨环向内挤压，尽头矗立漆黑奇点孤门"},
		],
		"dialogues": [
			{"id": "dlg_s1_entry", "speaker": "", "voice_profile": "resident", "text_zh": "白漆空心砖墙，蓝色方砖地面，头顶荧光灯发出均匀的嗡鸣。这里就是 Level 1.1 的起点，气压和步幅都还正常。", "text_en": "White painted cinder blocks, blue floor tiles, steady fluorescent hum. The start of Level 1.1—air and footing still feel stable."},
			{"id": "dlg_outpost1_ledger", "speaker": "M.E.G. 留守员", "voice_profile": "resident", "text_zh": "Outpost 1 物资表只记到 120 米处的全白瓷砖前哨。再往前地面会开始倾斜，别碰墙上那些半透明的歪斜裂缝。", "text_en": "Outpost 1 logs end at the all-white tile checkpoint at 120m. Past that the floor tilts—do not touch the translucent wall rifts."},
			{"id": "dlg_outpost2_log", "speaker": "", "voice_profile": "resident", "text_zh": "四面全是刺眼的纯白瓷砖。值班表最后一页写着：『Outpost 2 为最后稳定点，越过 120m 标线后切勿奔跑，谨防失稳切出。』", "text_en": "Sterile white tiles on every surface. The final log entry reads: 'Outpost 2 is the last stable checkpoint. Do not sprint past 120m.'"},
			{"id": "dlg_s2_enter", "speaker": "莱恩", "voice_profile": "hale", "text_zh": "地砖开始歪了，头顶的风管也横着穿过了走廊。注意脚下台阶落差，别被金属管卡住退路。", "text_en": "The tiles are tilting and ceiling ducts are jutting straight across the hall. Watch the step drops and don't get boxed in."},
			{"id": "dlg_s2_graffiti", "speaker": "", "voice_profile": "resident", "text_zh": "墙面用深色颜料涂满锯齿状的陌生字迹，既不像任何已知文字，边缘却像被某种扫描线反复错位打印过。", "text_en": "Jagged, unreadable glyphs cover the cinder wall—no known script, their edges sheared as if misprinted by a failing scanline."},
			{"id": "dlg_s2_rift_mistake", "speaker": "莱恩", "voice_profile": "hale", "text_zh": "等等，右侧墙面那道发亮的半透明裂缝后面好像有另一条通道……我凑近伸手试一下边缘——", "text_en": "Wait—there looks like another hallway behind that glowing translucent crack on the right... let me reach closer and test the rim—"},
			{"id": "dlg_s3_enter", "speaker": "", "voice_profile": "resident", "text_zh": "顶灯彻底熄灭，通道在 1.8 米的窒息窄缝与 6 米挑高黑洞井之间反复骤变，墙顶彻底隐没在冷灰绿黑雾里。地面与墙面却凭空浮着几块边界锐利的苍白冷绿亮斑——抬头看去，上方根本没有任何灯具。", "text_en": "Overhead lights die as the hall snaps between 1.8m claustrophobic slots and 6m abyssal shafts lost in cold grey-green fog. Sharp pale-green patches glow on the floor and walls with no fixture anywhere above."},
			{"id": "dlg_s3_blockade", "speaker": "", "voice_profile": "resident", "text_zh": "倾斜的黄黑路障与频闪微弱红灯封死了暗廊尽头，警示牌赫然写着：『DO NOT PASS — IMMINENT DEATH IN SECTOR 4』。透过歪斜的路障缝隙，已经能窥见前方纯黑白扭曲的深渊轮廓。", "text_en": "Tilted hazard barricades and a weak strobing red beacon seal the dark hall: 'DO NOT PASS — IMMINENT DEATH IN SECTOR 4.' Through the skewed gap, Sector 4's stark monochrome abyss already looms."},
			{"id": "dlg_s4_enter", "speaker": "", "voice_profile": "resident", "text_zh": "色彩被彻底抽干，四周焦黑与惨白剥落的混凝土墙体像活物一样沿着走廊缓慢起伏蠕动。左右地面早已撕裂塌入无底黑雾，脚下只剩一条边缘锯齿化的残缺窄桥。", "text_en": "All color drains away as charred, peeling monochrome concrete walls writhe and heave like a living throat. Both sides of the floor are torn into bottomless black fog, leaving only a jagged narrow concrete bridge."},
			{"id": "dlg_s4_void", "speaker": "", "voice_profile": "resident", "text_zh": "断裂的混凝土残片与倒悬墙板在浓黑雾气中缓缓翻卷。深渊两侧悬立着细长的纯黑剪影，边缘透出一层刺骨的惨白冷边，仿佛一直在沉默注视桥上的每一步。", "text_en": "Shattered concrete chunks and inverted wall slabs curl slowly through dense black mist. Slender pitch-black silhouettes with razor-thin pale cold rims hover along both flanks, silently watching every step."},
			{"id": "dlg_s5_enter", "speaker": "", "voice_profile": "resident", "text_zh": "越过 440 米，走廊外壳彻底碎裂成一圈圈反向扭转的黑白巨型肋环。它们像巨兽的食道一样向内剧烈挤压又骤然张开，浓重黑雾里更高的漆黑剪影正朝窄桥缓缓倾身。", "text_en": "Past 440m, the corridor shell fractures into counter-rotating monochrome rib rings that constrict inward and snap open like a living gullet, while taller pitch-black silhouettes lean in from the suffocating fog."},
			{"id": "dlg_s5_terminal", "speaker": "", "voice_profile": "resident", "text_zh": "焦黑窄桥尽头，三圈剧烈抽搐扭转的黑白断骨肋环围住了一座孤立的惨白巨门框。门框之内没有任何光亮，只有一道深不见底、被极细惨白冷边割开的纯黑裂口。", "text_en": "At the end of the charred narrow bridge, three violently twisting monochrome rib-halos surround an isolated stark-pale doorframe. Inside is no light at all—only a bottomless pitch-black slit edged with a razor-thin cold white rim."},
		],
		"ai_routes": [
			{
				"actor_id": "meg_scout_wren",
				"actor_name": "M.E.G. 勘测员 · 莱恩 (Wren)",
				"role": "partner",
				"waypoints": [
					{"pos": Vector3(0.4, 0.0, -35.0), "action": "在 Outpost 1 核对物资并向探索者交代 500m 分段里程", "rule_tag": "L1_1-S1", "foreshadow_sec": 0.0, "dialogue_id": "dlg_outpost1_ledger"},
					{"pos": Vector3(-0.3, 0.1, -142.0), "action": "穿过倾斜地砖与横置金属风管，提示减速通行", "rule_tag": "L1_1-S2", "foreshadow_sec": 0.0, "dialogue_id": "dlg_s2_enter"},
					{"pos": Vector3(1.1, 0.2, -166.5), "action": "被半透明失真墙裂吸引并准备徒手触碰（需玩家在 4.5s 内喊停）", "rule_tag": "L1_1-NOCLIP", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_s2_rift_mistake"},
					{"pos": Vector3(0.0, 0.0, -338.0), "action": "在 Sector 3 M.E.G. 封锁路障前止步并警告切勿进入第四区", "rule_tag": "L1_1-S3", "foreshadow_sec": 0.0, "dialogue_id": "dlg_s3_blockade"},
				],
			},
		],
	}

func _on_level_ready() -> void:
	if RenderingServer.get_current_rendering_method() == &"gl_compatibility":
		var vp := get_viewport()
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024

	_world_env = find_child("WorldEnvironment", true, false) as WorldEnvironment
	_fill_light = find_child("CorridorFillLight", true, false) as DirectionalLight3D
	if _fill_light == null:
		_fill_light = find_child("DirectionalLight3D", true, false) as DirectionalLight3D
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	_strobe_light = find_child("BlockadeStrobeLight", true, false) as OmniLight3D

	apply_sector_atmosphere(get_player_position().z)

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

func _resolve_visitor() -> CharacterBody3D:
	if is_instance_valid(_visitor):
		return _visitor
	_visitor = get_node_or_null("Visitor") as CharacterBody3D
	return _visitor

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	unlocked_flags[action_id] = true

func _process(delta: float) -> void:
	_strobe_time += delta
	if is_instance_valid(_strobe_light):
		var pulse := 0.55 + 0.45 * sin(_strobe_time * 7.5)
		_strobe_light.light_energy = 1.85 + 1.85 * pulse
	var active_cam := get_level_camera()
	if is_instance_valid(active_cam):
		var z := active_cam.global_position.z
		var sec := _sector_for_z(z)
		if sec != _current_sector:
			apply_sector_atmosphere(z)

func _sector_for_z(z: float) -> int:
	if z > -120.0:
		return 1
	elif z > -240.0:
		return 2
	elif z > -350.0:
		return 3
	elif z > -440.0:
		return 4
	return 5

## Public helper used both interactively and by capture scripts to position camera + snap sector mood.
func set_view_pose(pos: Vector3, target: Vector3, fov_deg := 68.0) -> void:
	if not is_instance_valid(_override_cam):
		_override_cam = Camera3D.new()
		_override_cam.name = "CorridorPreviewCamera"
		_override_cam.near = 0.08
		_override_cam.far = 320.0
		add_child(_override_cam)
	_override_cam.fov = fov_deg
	_override_cam.look_at_from_position(pos, target, Vector3.UP)
	_override_cam.current = true
	apply_sector_atmosphere(pos.z)

func set_camera_view(pos: Vector3, target: Vector3, fov_deg := 68.0) -> void:
	set_view_pose(pos, target, fov_deg)

func restore_visitor_camera() -> void:
	if is_instance_valid(_override_cam):
		_override_cam.current = false
	var cam := get_level_camera()
	if is_instance_valid(cam):
		cam.current = true
	apply_sector_atmosphere(get_player_position().z)

func apply_sector_atmosphere(z_pos: float) -> void:
	var sec := _sector_for_z(z_pos)
	_current_sector = sec
	if not is_instance_valid(_world_env) or _world_env.environment == null:
		return
	var env := _world_env.environment
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_aerial_perspective = 0.0
	env.adjustment_enabled = true
	match sec:
		1:
			# Crisp fluorescent white-and-blue corridor
			env.background_color = Color("cfd8e2")
			env.ambient_light_color = Color("d8e6f2")
			env.ambient_light_energy = 0.56
			env.fog_light_color = Color("cfdbe6")
			env.fog_density = 0.0052
			env.tonemap_exposure = 0.96
			env.adjustment_contrast = 1.06
			env.adjustment_saturation = 0.98
			if is_instance_valid(_fill_light):
				_fill_light.light_color = Color("e2ecf8")
				_fill_light.light_energy = 0.34
		2:
			# Slightly desaturated, uneasy glitch tint
			env.background_color = Color("2b2f33")
			env.ambient_light_color = Color("a6b0a7")
			env.ambient_light_energy = 0.38
			env.fog_light_color = Color("3a403d")
			env.fog_density = 0.0095
			env.tonemap_exposure = 0.94
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 0.86
			if is_instance_valid(_fill_light):
				_fill_light.light_color = Color("cfd8c9")
				_fill_light.light_energy = 0.24
		3:
			# Oppressive near-black cold grey-green mist so 6m ceiling vanishes while sourceless patches pop
			env.background_color = Color("070d0b")
			env.ambient_light_color = Color("243c34")
			env.ambient_light_energy = 0.14
			env.fog_light_color = Color("12211c")
			env.fog_density = 0.022
			env.tonemap_exposure = 0.98
			env.adjustment_contrast = 1.24
			env.adjustment_saturation = 0.80
			if is_instance_valid(_fill_light):
				_fill_light.light_color = Color("446357")
				_fill_light.light_energy = 0.07
		4:
			# Writhing fractured monochrome abyss: dense pitch-black fog & stark corroded B&W contrast
			env.background_color = Color("030304")
			env.ambient_light_color = Color("c8cbd0")
			env.ambient_light_energy = 0.22
			env.fog_light_color = Color("060608")
			env.fog_density = 0.024
			env.tonemap_exposure = 1.02
			env.adjustment_contrast = 1.38
			env.adjustment_saturation = 0.0
			if is_instance_valid(_fill_light):
				_fill_light.light_color = Color("eceff4")
				_fill_light.light_energy = 0.24
		5:
			# Peristaltic Crushing Void: escalated monochrome dread, suffocating pitch-black fog, zero cyan/blue
			env.background_color = Color("010102")
			env.ambient_light_color = Color("b2b5bc")
			env.ambient_light_energy = 0.16
			env.fog_light_color = Color("030304")
			env.fog_density = 0.032
			env.tonemap_exposure = 1.04
			env.adjustment_contrast = 1.48
			env.adjustment_saturation = 0.0
			if is_instance_valid(_fill_light):
				_fill_light.light_color = Color("e2e5ea")
				_fill_light.light_energy = 0.19
