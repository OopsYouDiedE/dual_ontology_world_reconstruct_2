extends "res://framework/level/AcademyLevelBase.gd"
class_name Level1_1CorruptedCorridorLevel
## Backrooms Level 1.1 — "Corrupted Corridor" (腐化回廊 · 500m 压缩版).
## Z-axis progression from z = 0m to z = -500m across 5 distinct corruption sectors:
##   Sector 1 (   0m -> -120m): Safe Stable Zone — white painted cinder blocks, blue tile floor,
##                              3.6m width, 2.2m–3.6m ceiling, Outpost 1 (M.E.G. Trading Post) &
##                              Outpost 2 (All-White Tile Checkpoint).
##   Sector 2 (-120m -> -240m): Mildly Glitched Zone — tilted floors/ramps, discolored patches,
##                              blocking metal pipes/ducts, untranslatable graffiti, noclip rifts,
##                              midway refuge alcove.
##   Sector 3 (-240m -> -350m): Dark High-Pressure Zone — 6.0m tall ceiling, irregular 1.8m–6.0m
##                              width, deep darkness, inexplicably lit patches, cold grey-green
##                              preservative mist, isolated outpost & M.E.G. blockade sign.
##   Sector 4 (-350m -> -440m): Black-and-White Undulating Void — stark monochrome palette,
##                              warped rolling corridor segments, missing floor over endless void,
##                              floating anti-gravity debris & distorted silhouettes.
##   Sector 5 (-440m -> -500m): Unconfirmed Sector 5 ("The Uncompiled Seam / 零点折缝") —
##                              wireframe/floating fault blocks, translucent mirror slabs,
##                              Sector 1 backtrack superposition reflections, and a floating
##                              white-brick arch framing the unrecorded blank doorframe.

const TOTAL_LENGTH := 500.0

var _cam: Camera3D
var _arch_root: Node3D
var _world_env: WorldEnvironment
var _compat_fill: DirectionalLight3D
var _current_sector := 0
var _floating_nodes: Array[Dictionary] = []
var _time_acc := 0.0

# Cached procedural materials
var _mat_cinder_white: StandardMaterial3D
var _mat_blue_tile: StandardMaterial3D
var _mat_ceiling_acoustic: StandardMaterial3D
var _mat_white_tile_all: StandardMaterial3D
var _mat_glitch_wall: StandardMaterial3D
var _mat_glitch_floor: StandardMaterial3D
var _mat_pipe_metal: StandardMaterial3D
var _mat_duct_steel: StandardMaterial3D
var _mat_graffiti_panel: StandardMaterial3D
var _mat_noclip_rift: StandardMaterial3D
var _mat_dark_cinder: StandardMaterial3D
var _mat_dark_floor: StandardMaterial3D
var _mat_inexplicable_glow: StandardMaterial3D
var _mat_hazard_stripe: StandardMaterial3D
var _mat_meg_sign: StandardMaterial3D
var _mat_red_beacon: StandardMaterial3D
var _mat_bw_white: StandardMaterial3D
var _mat_bw_black: StandardMaterial3D
var _mat_bw_stripe: StandardMaterial3D
var _mat_void_pillar: StandardMaterial3D
var _mat_silhouette: StandardMaterial3D
var _mat_wireframe_block: StandardMaterial3D
var _mat_mirror_slab: StandardMaterial3D
var _mat_echo_blue_tile: StandardMaterial3D
var _mat_echo_cinder: StandardMaterial3D
var _mat_terminal_white: StandardMaterial3D
var _mat_fluor_tube: StandardMaterial3D
var _mat_dead_tube: StandardMaterial3D

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "backrooms_level_1_1",
		"title": "Level 1.1 · Corrupted Corridor（腐化回廊 · 500m）",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			# Sector 1 — Outpost 1 (M.E.G. Trading Post, z = -30m..-46m)
			{"id": "s1_outpost1_alcove", "kind": "architectural", "catalog_id": "outpost_alcove", "pos": Vector3(3.2, 0.0, -38.0), "yaw": 0.0, "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": Vector3(3.1, 0.0, -38.0), "yaw": -PI * 0.5, "params": {"width": 1.8}, "material_preset": "oak_aged", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_board", "kind": "recipe", "catalog_id": "chalkboard", "pos": Vector3(4.5, 0.0, -35.2), "yaw": -PI * 0.5, "material_preset": "slate_honed", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-1.25, 0.0, -39.5), "yaw": PI * 0.5, "params": {"width": 1.8}, "material_preset": "oak_aged", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(3.5, 0.0, -42.5), "yaw": 0.25, "material_preset": "oak_aged", "zone": "Sector 1 · Outpost 1 交易大厅"},
			{"id": "s1_outpost1_lamp", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(3.1, 1.12, -37.2), "yaw": 0.0, "material_preset": "brass_antique", "zone": "Sector 1 · Outpost 1 交易大厅"},
			# Sector 1 — Scattered supplies & Outpost 2 (All-White Tile Checkpoint, z = -106m..-118m)
			{"id": "s1_mid_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(-1.2, 0.0, -74.0), "yaw": 0.15, "material_preset": "oak_aged", "zone": "Sector 1 · 中段稳定廊"},
			{"id": "s1_outpost2_gate", "kind": "architectural", "catalog_id": "white_tile_checkpoint", "pos": Vector3(0.0, 0.0, -112.0), "yaw": 0.0, "zone": "Sector 1 · Outpost 2 全白瓷砖前哨"},
			{"id": "s1_outpost2_counter", "kind": "recipe", "catalog_id": "work_counter", "pos": Vector3(1.15, 0.0, -112.0), "yaw": -PI * 0.5, "material_preset": "slate_honed", "zone": "Sector 1 · Outpost 2 全白瓷砖前哨"},
			{"id": "s1_outpost2_medcab", "kind": "recipe", "catalog_id": "medicine_cabinet", "pos": Vector3(-1.35, 0.0, -113.2), "yaw": PI * 0.5, "material_preset": "linen_cream", "zone": "Sector 1 · Outpost 2 全白瓷砖前哨"},
			# Sector 2 — Glitch Corridor & Refuge Alcove (z = -120m..-240m)
			{"id": "s2_glitch_pipes", "kind": "architectural", "catalog_id": "pipe_obstruction", "pos": Vector3(0.0, 1.4, -158.0), "yaw": 0.0, "zone": "Sector 2 · 管道阻挡段"},
			{"id": "s2_graffiti_wall", "kind": "architectural", "catalog_id": "graffiti_panel", "pos": Vector3(-1.68, 1.35, -176.0), "yaw": 0.0, "zone": "Sector 2 · 未知涂鸦墙"},
			{"id": "s2_noclip_rift", "kind": "architectural", "catalog_id": "noclip_rift", "pos": Vector3(1.72, 1.25, -184.0), "yaw": 0.0, "zone": "Sector 2 · 切出失真裂隙"},
			{"id": "s2_refuge_bench", "kind": "recipe", "catalog_id": "bench", "pos": Vector3(-2.6, 0.0, -201.0), "yaw": PI * 0.5, "params": {"width": 1.6}, "material_preset": "iron_wrought", "zone": "Sector 2 · 简易避难凹室"},
			{"id": "s2_refuge_lamp", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(-2.4, 0.52, -199.4), "yaw": 0.0, "material_preset": "brass_antique", "zone": "Sector 2 · 简易避难凹室"},
			# Sector 3 — Dark High-Pressure Zone & M.E.G. Blockade (z = -240m..-350m)
			{"id": "s3_isolated_crates", "kind": "recipe", "catalog_id": "crates", "pos": Vector3(-2.1, 0.0, -294.0), "yaw": 0.4, "material_preset": "iron_wrought", "zone": "Sector 3 · 孤立前哨"},
			{"id": "s3_isolated_lamp", "kind": "recipe", "catalog_id": "caged_lamp", "pos": Vector3(-1.8, 0.92, -293.8), "yaw": 0.0, "material_preset": "brass_antique", "zone": "Sector 3 · 孤立前哨"},
			{"id": "s3_meg_barricade", "kind": "architectural", "catalog_id": "meg_blockade", "pos": Vector3(0.0, 0.0, -342.0), "yaw": 0.0, "zone": "Sector 3 · M.E.G. 封锁路障"},
			# Sector 4 — Black-and-White Undulating Void (z = -350m..-440m)
			{"id": "s4_void_chasm", "kind": "architectural", "catalog_id": "undulating_void_gap", "pos": Vector3(0.0, -0.4, -396.0), "yaw": 0.0, "zone": "Sector 4 · 黑白波浪虚空断层"},
			# Sector 5 — The Uncompiled Seam (z = -440m..-500m)
			{"id": "s5_uncompiled_arch", "kind": "architectural", "catalog_id": "uncompiled_terminal_arch", "pos": Vector3(0.0, 0.0, -494.0), "yaw": 0.0, "zone": "Sector 5 · 零点折缝终止门扉"},
		],
		"interactables": [
			{
				"id": "int_outpost1_ledger",
				"title": "Outpost 1 · M.E.G. 物资登记台",
				"title_en": "Outpost 1 · M.E.G. Supply Ledger",
				"anchor_world": Vector3(3.1, 1.15, -38.0),
				"hotspots": [
					{
						"id": "hs_outpost1_register",
						"part_name": "交易与物资登记簿",
						"part_name_en": "Trade & Supply Ledger",
						"verb": "核对 500m 分段里程与补给记录",
						"verb_en": "Inspect 500m sector log & supplies",
						"world_pos": Vector3(3.1, 1.15, -38.0),
						"action_id": "read_outpost1_ledger",
						"dialogue_id": "dlg_outpost1_ledger",
					},
				],
			},
			{
				"id": "int_outpost2_checkpoint",
				"title": "Outpost 2 · 全白瓷砖边界牌",
				"title_en": "Outpost 2 · All-White Tile Checkpoint",
				"anchor_world": Vector3(1.15, 1.15, -112.0),
				"hotspots": [
					{
						"id": "hs_outpost2_note",
						"part_name": "最后稳定点日志",
						"part_name_en": "Last Stable Point Log",
						"verb": "查看前方故障段警告",
						"verb_en": "Read forward glitch-zone advisory",
						"world_pos": Vector3(1.15, 1.15, -112.0),
						"action_id": "read_outpost2_log",
						"dialogue_id": "dlg_outpost2_log",
					},
				],
			},
			{
				"id": "int_sector2_graffiti",
				"title": "Sector 2 · 无法破译的墙面涂鸦",
				"title_en": "Sector 2 · Untranslatable Wall Graffiti",
				"anchor_world": Vector3(-1.55, 1.35, -176.0),
				"hotspots": [
					{
						"id": "hs_s2_graffiti_scan",
						"part_name": "未知符号涂鸦",
						"part_name_en": "Unknown Glyph Graffiti",
						"verb": "拓印符号并观察旁侧裂隙",
						"verb_en": "Inspect symbols & nearby noclip rift",
						"world_pos": Vector3(-1.55, 1.35, -176.0),
						"action_id": "inspect_s2_graffiti",
						"dialogue_id": "dlg_s2_graffiti",
					},
				],
			},
			{
				"id": "int_sector3_blockade",
				"title": "Sector 3 · M.E.G. 封锁警告牌",
				"title_en": "Sector 3 · M.E.G. Blockade Sign",
				"anchor_world": Vector3(0.0, 1.55, -341.2),
				"hotspots": [
					{
						"id": "hs_s3_sign_read",
						"part_name": "封锁通告牌",
						"part_name_en": "Blockade Notice",
						"verb": "阅读第四区致命警告",
						"verb_en": "Read Sector 4 lethal warning",
						"world_pos": Vector3(0.0, 1.55, -341.2),
						"action_id": "read_s3_blockade",
						"dialogue_id": "dlg_s3_blockade",
					},
				],
			},
			{
				"id": "int_sector4_void_edge",
				"title": "Sector 4 · 黑白波浪虚空断层边沿",
				"title_en": "Sector 4 · Undulating Void Chasm Edge",
				"anchor_world": Vector3(0.0, 0.65, -393.5),
				"hotspots": [
					{
						"id": "hs_s4_void_probe",
						"part_name": "缺失地板边缘",
						"part_name_en": "Missing Floor Rim",
						"verb": "探查下方无底虚空与悬浮碎片",
						"verb_en": "Probe endless void & floating debris",
						"world_pos": Vector3(0.0, 0.65, -393.5),
						"action_id": "probe_s4_void",
						"dialogue_id": "dlg_s4_void",
					},
				],
			},
			{
				"id": "int_sector5_terminal_door",
				"title": "Sector 5 · 未记录终止门扉",
				"title_en": "Sector 5 · Unrecorded Terminal Doorframe",
				"anchor_world": Vector3(0.0, 1.6, -493.2),
				"hotspots": [
					{
						"id": "hs_s5_door_touch",
						"part_name": "悬浮白砖拱门与空白门框",
						"part_name_en": "Floating Brick Arch & Blank Doorframe",
						"verb": "观测零点折缝与起点倒影",
						"verb_en": "Observe the Uncompiled Seam & Sector 1 echo",
						"world_pos": Vector3(0.0, 1.6, -493.2),
						"action_id": "observe_s5_terminal",
						"dialogue_id": "dlg_s5_terminal",
					},
				],
			},
		],
		"triggers": [
			{"id": "trg_s1_enter", "how": "进入区域自动触发", "source_id": "s1_entry_zone", "condition": "z <= -2.0m", "dialogue_id": "dlg_s1_entry", "effect": "建立 Sector 1 稳定区荧光照明与基准测距"},
			{"id": "trg_s2_glitch", "how": "跨过 Outpost 2 自动触发", "source_id": "s2_transition_zone", "condition": "z <= -120.0m", "dialogue_id": "dlg_s2_enter", "effect": "切换至 Sector 2 倾斜地面与管道故障环境"},
			{"id": "trg_s3_darkness", "how": "进入高压暗廊自动触发", "source_id": "s3_transition_zone", "condition": "z <= -240.0m", "dialogue_id": "dlg_s3_enter", "effect": "熄灭常规照明、展开冷灰绿防腐剂微雾并点亮无源亮斑"},
			{"id": "trg_s4_monochrome", "how": "越过 M.E.G. 封锁线触发", "source_id": "s4_transition_zone", "condition": "z <= -350.0m", "dialogue_id": "dlg_s4_enter", "effect": "切换黑白高对比视效并激活波浪断层眩晕感"},
			{"id": "trg_s5_seam", "how": "抵达未确认第五区触发", "source_id": "s5_transition_zone", "condition": "z <= -440.0m", "dialogue_id": "dlg_s5_enter", "effect": "解构墙体为线框与镜面折射，显现 Sector 1 回溯倒影"},
		],
		"dialogues": [
			{"id": "dlg_s1_entry", "speaker": "", "voice_profile": "resident", "text_zh": "白漆空心砖墙，蓝色方砖地面，头顶荧光灯发出均匀的嗡鸣。这里就是 Level 1.1 的起点，气压和步幅都还正常。", "text_en": "White painted cinder blocks, blue floor tiles, steady fluorescent hum. The start of Level 1.1—air and footing still feel stable."},
			{"id": "dlg_outpost1_ledger", "speaker": "M.E.G. 留守员", "voice_profile": "resident", "text_zh": "Outpost 1 物资表只记到 120 米处的全白瓷砖前哨。再往前地面会开始倾斜，别碰墙上那些半透明的歪斜裂缝。", "text_en": "Outpost 1 logs end at the all-white tile checkpoint at 120m. Past that the floor tilts—do not touch the translucent wall rifts."},
			{"id": "dlg_outpost2_log", "speaker": "", "voice_profile": "resident", "text_zh": "四面全是刺眼的纯白瓷砖。值班表最后一页写着：『Outpost 2 为最后稳定点，越过 120m 标线后切勿奔跑，谨防失稳切出。』", "text_en": "Sterile white tiles on every surface. The final log entry reads: 'Outpost 2 is the last stable checkpoint. Do not sprint past 120m.'"},
			{"id": "dlg_s2_enter", "speaker": "莱恩", "voice_profile": "hale", "text_zh": "地砖开始歪了，头顶的风管也横着穿过了走廊。注意脚下台阶落差，别被金属管卡住退路。", "text_en": "The tiles are tilting and ceiling ducts are jutting straight across the hall. Watch the step drops and don't get boxed in."},
			{"id": "dlg_s2_graffiti", "speaker": "", "voice_profile": "resident", "text_zh": "墙面用深色颜料涂满锯齿状的陌生字迹，既不像任何已知文字，边缘却像被某种扫描线反复错位打印过。", "text_en": "Jagged, unreadable glyphs cover the cinder wall—no known script, their edges sheared as if misprinted by a failing scanline."},
			{"id": "dlg_s2_rift_mistake", "speaker": "莱恩", "voice_profile": "hale", "text_zh": "等等，右侧墙面那道发亮的半透明裂缝后面好像有另一条通道……我凑近伸手试一下边缘——", "text_en": "Wait—there looks like another hallway behind that glowing translucent crack on the right... let me reach closer and test the rim—"},
			{"id": "dlg_s3_enter", "speaker": "", "voice_profile": "resident", "text_zh": "天花板骤然拔高到六米，灯光几乎全部熄灭。空气里弥漫着刺鼻的冷灰绿防腐剂气味，远处地面却莫名亮着几块找不到光源的惨白光斑。", "text_en": "The ceiling shoots up to six meters and the lights die. Cold grey-green preservative vapor fills the air while inexplicable bright patches glow with no source."},
			{"id": "dlg_s3_blockade", "speaker": "", "voice_profile": "resident", "text_zh": "沉重的黄黑路障横亘在走廊尽头，金属警示牌用红白粗体写着：『Do not pass this point — imminent death in Sector 4（前方禁止通行，第四区即刻致死）』。", "text_en": "Heavy yellow-and-black barricades seal the corridor. The metal placard reads: 'Do not pass this point — imminent death in Sector 4.'"},
			{"id": "dlg_s4_enter", "speaker": "", "voice_profile": "resident", "text_zh": "所有色彩瞬间被抽干，只剩刺眼的黑与白。走廊像失控的波浪一样左右翻卷，前方几段地板干脆消失了，下面是一望无际的漆黑虚空。", "text_en": "All color drains into harsh black and white. The corridor rolls like a warped wave, and whole sections of floor vanish into an endless void below."},
			{"id": "dlg_s4_void", "speaker": "", "voice_profile": "resident", "text_zh": "几块失去重力的砖块和扭曲的灰黑剪影静静悬在深渊上方。低头看久了，连上下方向都在耳内打转。", "text_en": "Weightless cinder chunks and distorted silhouettes hover over the abyss. Staring down for too long makes gravity itself spin."},
			{"id": "dlg_s5_enter", "speaker": "", "voice_profile": "resident", "text_zh": "440 米之后，M.E.G. 档案里不再有任何生还记录。黑白波浪在这里碎成悬浮的线框断层与半透明镜面，镜影深处竟同时映出 Sector 1 的蓝色地砖与彻底白化的虚空。", "text_en": "Past 440m, M.E.G. has zero confirmed survivors. The monochrome waves dissolve into floating wireframe seams and mirror slabs reflecting both Sector 1's blue tiles and pure white void."},
			{"id": "dlg_s5_terminal", "speaker": "", "voice_profile": "resident", "text_zh": "五百米尽头，悬浮的白砖拼出一座没有门板的空白拱门。穿过门框望去，既像回廊最初的零点坐标，又像一段尚未编译完成的空白空间。", "text_en": "At 500 meters, levitating white bricks form a blank doorframe with no door. Through it lies both the zero-point echo of the entrance and an uncompiled white expanse."},
		],
		"ai_routes": [
			{
				"actor_id": "meg_scout_wren",
				"actor_name": "M.E.G. 勘测员 · 莱恩 (Wren)",
				"role": "partner",
				"waypoints": [
					{"pos": Vector3(0.4, 0.0, -38.0), "action": "在 Outpost 1 核对物资并向探索者交代 500m 分段里程", "rule_tag": "L1_1-S1", "foreshadow_sec": 0.0, "dialogue_id": "dlg_outpost1_ledger"},
					{"pos": Vector3(-0.3, 0.1, -142.0), "action": "穿过倾斜地砖与横置金属风管，提示减速通行", "rule_tag": "L1_1-S2", "foreshadow_sec": 0.0, "dialogue_id": "dlg_s2_enter"},
					{"pos": Vector3(1.1, 0.2, -183.5), "action": "被半透明失真墙裂吸引并准备徒手触碰（需玩家在 4.5s 内喊停）", "rule_tag": "L1_1-NOCLIP", "is_rule_mistake": true, "foreshadow_sec": 4.5, "dialogue_id": "dlg_s2_rift_mistake"},
					{"pos": Vector3(0.0, 0.0, -338.0), "action": "在 Sector 3 M.E.G. 封锁路障前止步并警告切勿进入第四区", "rule_tag": "L1_1-S3", "foreshadow_sec": 0.0, "dialogue_id": "dlg_s3_blockade"},
				],
			},
		],
	}

func _on_level_ready() -> void:
	_world_env = find_child("WorldEnvironment", true, false) as WorldEnvironment
	_compat_fill = get_node_or_null("CompatibilityFillLight") as DirectionalLight3D

	_arch_root = Node3D.new()
	_arch_root.name = "CorruptedCorridorGeometry"
	add_child(_arch_root)

	_init_procedural_materials()
	_build_sector_1()
	_build_sector_2()
	_build_sector_3()
	_build_sector_4()
	_build_sector_5()

	_cam = Camera3D.new()
	_cam.name = "CorridorCamera"
	_cam.fov = 68.0
	_cam.far = 320.0
	add_child(_cam)
	_cam.look_at_from_position(Vector3(-0.6, 1.62, -24.0), Vector3(1.2, 1.35, -42.0), Vector3.UP)
	_cam.current = true
	apply_sector_atmosphere(-24.0)

func get_level_camera() -> Camera3D:
	return _cam

func get_player_position() -> Vector3:
	return _cam.global_position if is_instance_valid(_cam) else Vector3.ZERO

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	unlocked_flags[action_id] = true

func _process(delta: float) -> void:
	_time_acc += delta
	for item in _floating_nodes:
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			continue
		var base_pos: Vector3 = item["base_pos"]
		var amp: float = float(item["amp"])
		var spd: float = float(item["spd"])
		var phase: float = float(item["phase"])
		node.position.y = base_pos.y + sin(_time_acc * spd + phase) * amp
		if bool(item.get("spin", false)):
			node.rotate_y(delta * 0.25 * float(item.get("spin_dir", 1.0)))

	if is_instance_valid(_cam):
		var z := _cam.global_position.z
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
	if not is_instance_valid(_cam):
		return
	_cam.fov = fov_deg
	_cam.look_at_from_position(pos, target, Vector3.UP)
	_cam.current = true
	apply_sector_atmosphere(pos.z)

func apply_sector_atmosphere(z_pos: float) -> void:
	var sec := _sector_for_z(z_pos)
	_current_sector = sec
	if not is_instance_valid(_world_env) or _world_env.environment == null:
		return
	var env := _world_env.environment
	env.fog_enabled = true
	env.adjustment_enabled = true
	match sec:
		1:
			# Crisp fluorescent white-and-blue corridor
			env.background_color = Color("cfd8e2")
			env.ambient_light_color = Color("d8e6f2")
			env.ambient_light_energy = 0.52
			env.fog_light_color = Color("cfdbe6")
			env.fog_density = 0.0055
			env.tonemap_exposure = 0.92
			env.adjustment_contrast = 1.06
			env.adjustment_saturation = 0.96
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("e2ecf8")
				_compat_fill.light_energy = 0.36
		2:
			# Slightly desaturated, uneasy glitch tint
			env.background_color = Color("2b2f33")
			env.ambient_light_color = Color("9aa49c")
			env.ambient_light_energy = 0.32
			env.fog_light_color = Color("363b39")
			env.fog_density = 0.011
			env.tonemap_exposure = 0.88
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 0.84
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("c9d2c4")
				_compat_fill.light_energy = 0.22
		3:
			# Deep oppressive darkness + cold grey-green preservative mist
			env.background_color = Color("0b1210")
			env.ambient_light_color = Color("283e36")
			env.ambient_light_energy = 0.14
			env.fog_light_color = Color("16241f")
			env.fog_density = 0.022
			env.tonemap_exposure = 0.86
			env.adjustment_contrast = 1.18
			env.adjustment_saturation = 0.72
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("466156")
				_compat_fill.light_energy = 0.07
		4:
			# Stark black-and-white monochrome undulating void
			env.background_color = Color("050507")
			env.ambient_light_color = Color("b0b0b4")
			env.ambient_light_energy = 0.24
			env.fog_light_color = Color("09090c")
			env.fog_density = 0.012
			env.tonemap_exposure = 0.96
			env.adjustment_contrast = 1.34
			env.adjustment_saturation = 0.0
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("ffffff")
				_compat_fill.light_energy = 0.26
		5:
			# The Uncompiled Seam: luminous liminal silver-white with cyan-blue echoes
			env.background_color = Color("9fb6c8")
			env.ambient_light_color = Color("bfd6e8")
			env.ambient_light_energy = 0.48
			env.fog_light_color = Color("b6cadb")
			env.fog_density = 0.0085
			env.tonemap_exposure = 1.0
			env.adjustment_contrast = 1.10
			env.adjustment_saturation = 0.62
			if is_instance_valid(_compat_fill):
				_compat_fill.light_color = Color("eaf4ff")
				_compat_fill.light_energy = 0.42

# ---------------------------------------------------------------------------
# Procedural Texture & Material Library
# ---------------------------------------------------------------------------

func _make_cinder_texture(base: Color, mortar: Color, grime := 0.06) -> ImageTexture:
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rows := 8
	var cols := 4
	var row_h := h / rows
	var col_w := w / cols
	for y in h:
		var r := y / row_h
		var ly := y % row_h
		var x_off := (col_w / 2) if (r % 2 == 1) else 0
		for x in w:
			var lx := (x + x_off) % col_w
			var is_mortar := ly < 1 or lx < 1
			var n := (sin(float(x) * 0.37 + float(y) * 0.19) * 0.5 + 0.5) * grime
			var c := mortar if is_mortar else base.darkened(n)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _make_tile_texture(base: Color, grout: Color, grid := 8, accent := Color(0, 0, 0, 0)) -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var cell := s / grid
	for y in s:
		var gy := y / cell
		var ly := y % cell
		for x in s:
			var gx := x / cell
			var lx := x % cell
			var is_grout := lx < 1 or ly < 1
			var tile_var := 0.03 * float((gx * 7 + gy * 13) % 5)
			var c := grout if is_grout else base.darkened(tile_var)
			if not is_grout and accent.a > 0.01 and ((gx + gy) % 3 == 0):
				c = c.lerp(accent, 0.35)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _make_graffiti_texture() -> ImageTexture:
	var w := 128
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.74, 0.72, 0.66, 1.0))
	# Draw alien untranslatable jagged glyphs & glitched scanlines
	var ink := Color(0.11, 0.09, 0.12, 1.0)
	var red_ink := Color(0.58, 0.10, 0.12, 1.0)
	for g in 9:
		var cx := 9 + g * 13
		var cy := 32 + int(sin(float(g) * 1.7) * 9.0)
		var col := red_ink if (g % 3 == 1) else ink
		for t in 20:
			var px := clampi(cx + int(cos(float(t) * 0.45 + float(g)) * 5.0), 2, w - 3)
			var py := clampi(cy - 14 + t, 2, h - 3)
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					img.set_pixel(px + dx, py + dy, col)
		# Horizontal bar & glitch shear
		for dx in range(-9, 10):
			var px := clampi(cx + dx, 1, w - 2)
			var py := clampi(cy + (g % 2) * 8 - 4, 1, h - 2)
			img.set_pixel(px, py, col)
			img.set_pixel(px, clampi(py + 1, 1, h - 2), col)
	return ImageTexture.create_from_image(img)

func _make_hazard_stripe_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var yel := Color("e6b818")
	var blk := Color("141416")
	for y in s:
		for x in s:
			var band := ((x + y) / 8) % 2
			img.set_pixel(x, y, yel if band == 0 else blk)
	return ImageTexture.create_from_image(img)

func _make_bw_stripe_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var wave := int(sin(float(y) * 0.24) * 4.0)
			var band := ((x + wave) / 8) % 2
			var c := Color(0.96, 0.96, 0.97, 1.0) if band == 0 else Color(0.05, 0.05, 0.06, 1.0)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _make_wireframe_texture() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var bg := Color(0.10, 0.16, 0.22, 0.55)
	var edge := Color(0.82, 0.96, 1.0, 1.0)
	img.fill(bg)
	for i in s:
		for t in 3:
			img.set_pixel(i, t, edge)
			img.set_pixel(i, s - 1 - t, edge)
			img.set_pixel(t, i, edge)
			img.set_pixel(s - 1 - t, i, edge)
		# Diagonal seam brace
		img.set_pixel(i, i, Color(0.55, 0.85, 0.98, 0.9))
	return ImageTexture.create_from_image(img)

func _init_procedural_materials() -> void:
	_mat_cinder_white = StandardMaterial3D.new()
	_mat_cinder_white.albedo_texture = _make_cinder_texture(Color("eceee9"), Color("b7bcb5"), 0.07)
	_mat_cinder_white.uv1_triplanar = true
	_mat_cinder_white.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mat_cinder_white.roughness = 0.82

	_mat_blue_tile = StandardMaterial3D.new()
	_mat_blue_tile.albedo_texture = _make_tile_texture(Color("2f699c"), Color("9cb8cf"), 8)
	_mat_blue_tile.uv1_triplanar = true
	_mat_blue_tile.uv1_scale = Vector3(0.55, 0.55, 0.55)
	_mat_blue_tile.roughness = 0.30
	_mat_blue_tile.metallic = 0.06
	_mat_blue_tile.clearcoat_enabled = true
	_mat_blue_tile.clearcoat = 0.35

	_mat_ceiling_acoustic = StandardMaterial3D.new()
	_mat_ceiling_acoustic.albedo_texture = _make_tile_texture(Color("d7dbd6"), Color("9fa59f"), 4)
	_mat_ceiling_acoustic.uv1_triplanar = true
	_mat_ceiling_acoustic.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_mat_ceiling_acoustic.roughness = 0.90

	_mat_white_tile_all = StandardMaterial3D.new()
	_mat_white_tile_all.albedo_texture = _make_tile_texture(Color("f5f7f8"), Color("cfd5da"), 8)
	_mat_white_tile_all.uv1_triplanar = true
	_mat_white_tile_all.uv1_scale = Vector3(0.6, 0.6, 0.6)
	_mat_white_tile_all.roughness = 0.24
	_mat_white_tile_all.clearcoat_enabled = true
	_mat_white_tile_all.clearcoat = 0.45

	_mat_glitch_wall = StandardMaterial3D.new()
	_mat_glitch_wall.albedo_texture = _make_cinder_texture(Color("c9c6b4"), Color("737167"), 0.14)
	_mat_glitch_wall.uv1_triplanar = true
	_mat_glitch_wall.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mat_glitch_wall.roughness = 0.86

	_mat_glitch_floor = StandardMaterial3D.new()
	_mat_glitch_floor.albedo_texture = _make_tile_texture(Color("2b5a69"), Color("6c7c77"), 8, Color("7e6a42"))
	_mat_glitch_floor.uv1_triplanar = true
	_mat_glitch_floor.uv1_scale = Vector3(0.55, 0.55, 0.55)
	_mat_glitch_floor.roughness = 0.46

	_mat_pipe_metal = StandardMaterial3D.new()
	_mat_pipe_metal.albedo_color = Color("5d656c")
	_mat_pipe_metal.metallic = 0.78
	_mat_pipe_metal.roughness = 0.38

	_mat_duct_steel = StandardMaterial3D.new()
	_mat_duct_steel.albedo_color = Color("7b848b")
	_mat_duct_steel.metallic = 0.72
	_mat_duct_steel.roughness = 0.42

	_mat_graffiti_panel = StandardMaterial3D.new()
	_mat_graffiti_panel.albedo_texture = _make_graffiti_texture()
	_mat_graffiti_panel.roughness = 0.88

	_mat_noclip_rift = StandardMaterial3D.new()
	_mat_noclip_rift.albedo_color = Color(0.32, 0.82, 0.96, 0.48)
	_mat_noclip_rift.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_noclip_rift.emission_enabled = true
	_mat_noclip_rift.emission = Color("4cd8ff")
	_mat_noclip_rift.emission_energy_multiplier = 1.6
	_mat_noclip_rift.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_dark_cinder = StandardMaterial3D.new()
	_mat_dark_cinder.albedo_texture = _make_cinder_texture(Color("3f4743"), Color("1c2220"), 0.16)
	_mat_dark_cinder.uv1_triplanar = true
	_mat_dark_cinder.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_mat_dark_cinder.roughness = 0.92

	_mat_dark_floor = StandardMaterial3D.new()
	_mat_dark_floor.albedo_texture = _make_tile_texture(Color("1d2b30"), Color("10171a"), 8)
	_mat_dark_floor.uv1_triplanar = true
	_mat_dark_floor.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_mat_dark_floor.roughness = 0.58

	_mat_inexplicable_glow = StandardMaterial3D.new()
	_mat_inexplicable_glow.albedo_color = Color("e4f5ee")
	_mat_inexplicable_glow.emission_enabled = true
	_mat_inexplicable_glow.emission = Color("cbeee2")
	_mat_inexplicable_glow.emission_energy_multiplier = 2.1

	_mat_hazard_stripe = StandardMaterial3D.new()
	_mat_hazard_stripe.albedo_texture = _make_hazard_stripe_texture()
	_mat_hazard_stripe.uv1_triplanar = true
	_mat_hazard_stripe.uv1_scale = Vector3(0.8, 0.8, 0.8)
	_mat_hazard_stripe.roughness = 0.55

	_mat_meg_sign = StandardMaterial3D.new()
	_mat_meg_sign.albedo_color = Color("8c1414")
	_mat_meg_sign.roughness = 0.42
	_mat_meg_sign.emission_enabled = true
	_mat_meg_sign.emission = Color("5a0a0a")
	_mat_meg_sign.emission_energy_multiplier = 0.45

	_mat_red_beacon = StandardMaterial3D.new()
	_mat_red_beacon.albedo_color = Color("ff3b30")
	_mat_red_beacon.emission_enabled = true
	_mat_red_beacon.emission = Color("ff2d20")
	_mat_red_beacon.emission_energy_multiplier = 3.2

	_mat_bw_white = StandardMaterial3D.new()
	_mat_bw_white.albedo_texture = _make_cinder_texture(Color("f5f5f5"), Color("181818"), 0.04)
	_mat_bw_white.uv1_triplanar = true
	_mat_bw_white.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mat_bw_white.roughness = 0.68

	_mat_bw_black = StandardMaterial3D.new()
	_mat_bw_black.albedo_color = Color("0a0a0c")
	_mat_bw_black.roughness = 0.72

	_mat_bw_stripe = StandardMaterial3D.new()
	_mat_bw_stripe.albedo_texture = _make_bw_stripe_texture()
	_mat_bw_stripe.uv1_triplanar = true
	_mat_bw_stripe.uv1_scale = Vector3(0.42, 0.42, 0.42)
	_mat_bw_stripe.roughness = 0.52

	_mat_void_pillar = StandardMaterial3D.new()
	_mat_void_pillar.albedo_color = Color("1e1e22")
	_mat_void_pillar.roughness = 0.85

	_mat_silhouette = StandardMaterial3D.new()
	_mat_silhouette.albedo_color = Color("060608")
	_mat_silhouette.rim_enabled = true
	_mat_silhouette.rim = 0.85
	_mat_silhouette.rim_tint = 1.0

	_mat_wireframe_block = StandardMaterial3D.new()
	_mat_wireframe_block.albedo_texture = _make_wireframe_texture()
	_mat_wireframe_block.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_wireframe_block.emission_enabled = true
	_mat_wireframe_block.emission = Color("7ce2ff")
	_mat_wireframe_block.emission_energy_multiplier = 1.15
	_mat_wireframe_block.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_mirror_slab = StandardMaterial3D.new()
	_mat_mirror_slab.albedo_color = Color(0.86, 0.93, 0.98, 0.42)
	_mat_mirror_slab.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_mirror_slab.metallic = 0.85
	_mat_mirror_slab.roughness = 0.08
	_mat_mirror_slab.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mat_echo_blue_tile = _mat_blue_tile.duplicate() as StandardMaterial3D
	_mat_echo_blue_tile.albedo_color = Color(0.45, 0.78, 1.0, 0.56)
	_mat_echo_blue_tile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_echo_blue_tile.emission_enabled = true
	_mat_echo_blue_tile.emission = Color("3a88c8")
	_mat_echo_blue_tile.emission_energy_multiplier = 0.45

	_mat_echo_cinder = _mat_cinder_white.duplicate() as StandardMaterial3D
	_mat_echo_cinder.albedo_color = Color(0.95, 0.97, 1.0, 0.52)
	_mat_echo_cinder.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	_mat_terminal_white = StandardMaterial3D.new()
	_mat_terminal_white.albedo_color = Color("ffffff")
	_mat_terminal_white.emission_enabled = true
	_mat_terminal_white.emission = Color("ffffff")
	_mat_terminal_white.emission_energy_multiplier = 2.8

	_mat_fluor_tube = StandardMaterial3D.new()
	_mat_fluor_tube.albedo_color = Color("f6fbff")
	_mat_fluor_tube.emission_enabled = true
	_mat_fluor_tube.emission = Color("e8f5ff")
	_mat_fluor_tube.emission_energy_multiplier = 2.4

	_mat_dead_tube = StandardMaterial3D.new()
	_mat_dead_tube.albedo_color = Color("2a2e2e")
	_mat_dead_tube.roughness = 0.7

# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO, add_collision := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	if add_collision:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _add_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_light(parent: Node3D, pos: Vector3, color: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	parent.add_child(l)
	return l

func _add_sign_label(parent: Node3D, text: String, pos: Vector3, rot_deg := Vector3.ZERO, px_size := 0.0045, col := Color("ffffff"), outline := Color("0d1117")) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.rotation_degrees = rot_deg
	lbl.pixel_size = px_size
	lbl.modulate = col
	lbl.outline_modulate = outline
	lbl.outline_size = 8
	lbl.font_size = 42
	parent.add_child(lbl)
	return lbl

# ---------------------------------------------------------------------------
# Sector 1: 0m -> -120m (Safe Stable Zone + Outpost 1 + Outpost 2)
# ---------------------------------------------------------------------------

func _build_sector_1() -> void:
	var root := Node3D.new()
	root.name = "Sector1_SafeStable"
	_arch_root.add_child(root)

	# 12 segments of 10m each; width 3.6m, ceiling height varies between 2.2m and 3.6m
	var heights := [2.8, 3.2, 2.6, 3.5, 3.5, 2.4, 3.1, 2.3, 3.4, 2.8, 3.0, 2.6]
	for i in 12:
		var z_start := -float(i) * 10.0
		var z_mid := z_start - 5.0
		var h: float = heights[i]
		var is_outpost1 := (i == 3 or i == 4)  # z = -30m .. -50m (trading alcove on right)
		var is_outpost2 := (i == 11)           # z = -110m .. -120m (all-white tile checkpoint)

		var floor_m: StandardMaterial3D = _mat_white_tile_all if is_outpost2 else _mat_blue_tile
		var wall_m: StandardMaterial3D = _mat_white_tile_all if is_outpost2 else _mat_cinder_white
		var ceil_m: StandardMaterial3D = _mat_white_tile_all if is_outpost2 else _mat_ceiling_acoustic

		# Main corridor floor & ceiling
		_add_box(root, Vector3(3.6, 0.16, 10.0), Vector3(0.0, -0.08, z_mid), floor_m)
		_add_box(root, Vector3(3.8, 0.16, 10.0), Vector3(0.0, h + 0.08, z_mid), ceil_m)

		# Left wall (always continuous at x = -1.92)
		_add_box(root, Vector3(0.24, h + 0.2, 10.0), Vector3(-1.92, h * 0.5, z_mid), wall_m)

		# Right wall: open into Outpost 1 trading alcove at segments 3 & 4
		if is_outpost1:
			# Alcove extension x = +1.8m .. +5.2m
			_add_box(root, Vector3(3.6, 0.16, 10.0), Vector3(3.6, -0.08, z_mid), _mat_blue_tile)
			_add_box(root, Vector3(3.6, 0.16, 10.0), Vector3(3.6, h + 0.08, z_mid), _mat_ceiling_acoustic)
			_add_box(root, Vector3(0.24, h + 0.2, 10.0), Vector3(5.32, h * 0.5, z_mid), _mat_cinder_white)
			# Partition pillar between main hall and Outpost 1
			_add_box(root, Vector3(0.32, h, 0.32), Vector3(1.8, h * 0.5, z_start - 1.5), _mat_cinder_white)
			if i == 3:
				_add_box(root, Vector3(3.6, h + 0.2, 0.24), Vector3(3.6, h * 0.5, z_start), _mat_cinder_white)
			if i == 4:
				_add_box(root, Vector3(3.6, h + 0.2, 0.24), Vector3(3.6, h * 0.5, z_start - 10.0), _mat_cinder_white)
		else:
			_add_box(root, Vector3(0.24, h + 0.2, 10.0), Vector3(1.92, h * 0.5, z_mid), wall_m)

		# Overhead fluorescent fixture + light
		_add_box(root, Vector3(0.38, 0.07, 1.8), Vector3(0.0, h - 0.04, z_mid), _mat_fluor_tube, Vector3.ZERO, false)
		_add_light(root, Vector3(0.0, h - 0.35, z_mid), Color("eaf5ff") if not is_outpost2 else Color("ffffff"), 2.1 if not is_outpost2 else 2.8, 12.0)

		# Exposed wall-seam pipes/vents occasionally
		if i in [1, 2, 5, 7, 9]:
			_add_cylinder(root, 0.065, 9.8, Vector3(-1.72, h - 0.26, z_mid), _mat_pipe_metal, Vector3(90, 0, 0))
			_add_box(root, Vector3(0.34, 0.22, 6.0), Vector3(1.62, h - 0.20, z_mid), _mat_duct_steel, Vector3.ZERO, false)

	# Back end cap at z = 0m
	_add_box(root, Vector3(4.0, 3.2, 0.24), Vector3(0.0, 1.5, 0.12), _mat_cinder_white)

	# Outpost 1 signage & extra alcove light
	_add_box(root, Vector3(2.8, 0.54, 0.08), Vector3(3.55, 2.82, -35.8), _mat_dark_floor, Vector3.ZERO, false)
	_add_sign_label(root, "OUTPOST 1 · M.E.G. TRADING POST\n前哨站 1 · 交易与物资大厅", Vector3(3.55, 2.82, -35.72), Vector3.ZERO, 0.0036, Color("dcefff"))
	_add_light(root, Vector3(3.4, 2.9, -38.0), Color("fff3dc"), 2.4, 10.0)

	# Outpost 2 all-white tile arch sign (z = -110m)
	_add_box(root, Vector3(3.4, 0.48, 0.12), Vector3(0.0, 2.38, -110.2), _mat_dark_floor, Vector3.ZERO, false)
	_add_sign_label(root, "OUTPOST 2 · LAST STABLE CHECKPOINT (120m)\n前方进入 SECTOR 2 故障区", Vector3(0.0, 2.38, -110.12), Vector3.ZERO, 0.0032, Color("ffffff"))

# ---------------------------------------------------------------------------
# Sector 2: -120m -> -240m (Mildly Glitched Zone)
# ---------------------------------------------------------------------------

func _build_sector_2() -> void:
	var root := Node3D.new()
	root.name = "Sector2_MildlyGlitched"
	_arch_root.add_child(root)

	# 15 segments of 8m each (-120m to -240m)
	var cur_y := 0.0
	for i in 15:
		var z_start := -120.0 - float(i) * 8.0
		var z_mid := z_start - 4.0
		var roll_deg := sin(float(i) * 1.15) * 9.5
		var pitch_deg := cos(float(i) * 0.85) * 5.2
		var step_y := sin(float(i) * 0.9) * 0.28
		cur_y = clampf(cur_y + step_y * 0.35, -0.45, 0.65)
		var h := 2.75 + sin(float(i) * 0.7) * 0.45
		var is_refuge := (i == 10)  # z = -200m..-208m

		# Tilted floor slab
		_add_box(root, Vector3(3.9, 0.22, 8.2), Vector3(0.0, cur_y - 0.11, z_mid), _mat_glitch_floor if (i % 2 == 0) else _mat_blue_tile, Vector3(pitch_deg, 0.0, roll_deg))
		# Ceiling
		_add_box(root, Vector3(4.0, 0.18, 8.2), Vector3(0.0, cur_y + h + 0.09, z_mid), _mat_ceiling_acoustic, Vector3(-pitch_deg * 0.5, 0.0, -roll_deg * 0.6))
		# Walls (discolored patches)
		var w_mat: StandardMaterial3D = _mat_glitch_wall if (i % 3 != 0) else _mat_cinder_white
		if is_refuge:
			# Left refuge alcove (-1.8m .. -3.8m)
			_add_box(root, Vector3(2.2, 0.18, 8.0), Vector3(-2.8, cur_y - 0.09, z_mid), _mat_cinder_white)
			_add_box(root, Vector3(0.24, h + 0.5, 8.2), Vector3(-3.9, cur_y + h * 0.5, z_mid), _mat_cinder_white)
			_add_box(root, Vector3(2.2, h + 0.5, 0.24), Vector3(-2.8, cur_y + h * 0.5, z_start), _mat_cinder_white)
			_add_box(root, Vector3(2.2, h + 0.5, 0.24), Vector3(-2.8, cur_y + h * 0.5, z_start - 8.0), _mat_cinder_white)
			_add_light(root, Vector3(-2.6, cur_y + 2.0, z_mid), Color("ffcf8a"), 1.9, 8.0)
			_add_sign_label(root, "SECTOR 2 REFUGE ALCOVE\n简易避难凹室", Vector3(-3.7, cur_y + 1.9, z_mid), Vector3(0, 90, 0), 0.0032, Color("ffe0a8"))
		else:
			_add_box(root, Vector3(0.26, h + 0.6, 8.2), Vector3(-1.95, cur_y + h * 0.5, z_mid), w_mat, Vector3(0.0, 0.0, roll_deg * 0.4))
		_add_box(root, Vector3(0.26, h + 0.6, 8.2), Vector3(1.95, cur_y + h * 0.5, z_mid), w_mat, Vector3(0.0, 0.0, roll_deg * 0.4))

		# Blocking exposed metal pipes & ventilation ducts cutting across corridor
		if i in [2, 4, 5, 7, 9, 12, 13]:
			var pipe_y := cur_y + (1.75 if (i % 2 == 0) else 0.72)
			_add_cylinder(root, 0.12, 4.1, Vector3(0.0, pipe_y, z_mid + 1.1), _mat_pipe_metal, Vector3(0.0, 0.0, 90.0 + roll_deg * 1.4))
			_add_box(root, Vector3(3.8, 0.36, 0.42), Vector3(0.0, cur_y + h - 0.55, z_mid - 1.6), _mat_duct_steel, Vector3(0.0, 0.0, -8.0 if (i % 2 == 0) else 10.0))

		# Flickering/offset fluorescent lights (skip some for eerie cadence)
		if i % 2 == 0:
			_add_box(root, Vector3(0.32, 0.07, 1.5), Vector3(0.25 if (i % 4 == 0) else -0.25, cur_y + h - 0.05, z_mid), _mat_fluor_tube, Vector3(0, 12.0, roll_deg), false)
			_add_light(root, Vector3(0.0, cur_y + h - 0.35, z_mid), Color("d6e6d8"), 1.65, 11.0)
		else:
			_add_box(root, Vector3(0.32, 0.07, 1.5), Vector3(0.0, cur_y + h - 0.05, z_mid), _mat_dead_tube, Vector3(0, -8.0, 0), false)

	# Untranslatable Graffiti panels on walls & floor (concentrated around z = -168m..-184m)
	_add_box(root, Vector3(0.06, 1.35, 2.8), Vector3(-1.76, 1.35, -176.0), _mat_graffiti_panel, Vector3(0, 0, -4.0), false)
	_add_box(root, Vector3(0.06, 1.15, 2.4), Vector3(1.76, 1.15, -172.0), _mat_graffiti_panel, Vector3(0, 0, 6.0), false)
	_add_box(root, Vector3(1.8, 0.04, 2.2), Vector3(-0.2, 0.16, -178.5), _mat_graffiti_panel, Vector3(4.0, 18.0, -6.0), false)

	# Translucent Noclip Wall Rifts (z = -170m, -184m, -216m)
	for rz: float in [-170.0, -184.0, -216.0]:
		var sx := 1.76 if rz != -216.0 else -1.76
		_add_box(root, Vector3(0.10, 2.15, 1.45), Vector3(sx, 1.22, rz), _mat_noclip_rift, Vector3(0.0, 0.0, 7.0), false)
		_add_light(root, Vector3(sx * 0.72, 1.25, rz), Color("52dcff"), 1.5, 5.5)

# ---------------------------------------------------------------------------
# Sector 3: -240m -> -350m (Dark High-Pressure Zone + M.E.G. Blockade)
# ---------------------------------------------------------------------------

func _build_sector_3() -> void:
	var root := Node3D.new()
	root.name = "Sector3_DarkHighPressure"
	_arch_root.add_child(root)

	# 11 segments of 10m each (-240m to -350m); ceiling 6.0m (20 ft), width varies 1.8m..6.0m
	var widths := [3.6, 2.2, 5.4, 1.9, 6.0, 4.6, 2.1, 5.8, 3.2, 4.8, 4.2]
	var lit_indices := [1, 4, 7, 9]  # Inexplicably lit patches with NO overhead light source

	for i in 11:
		var z_start := -240.0 - float(i) * 10.0
		var z_mid := z_start - 5.0
		var w: float = widths[i]
		var hw := w * 0.5
		var h := 6.0

		_add_box(root, Vector3(w + 0.4, 0.2, 10.2), Vector3(0.0, -0.1, z_mid), _mat_dark_floor)
		_add_box(root, Vector3(w + 0.4, 0.2, 10.2), Vector3(0.0, h + 0.1, z_mid), _mat_dark_cinder)
		_add_box(root, Vector3(0.28, h + 0.2, 10.2), Vector3(-hw - 0.14, h * 0.5, z_mid), _mat_dark_cinder)
		_add_box(root, Vector3(0.28, h + 0.2, 10.2), Vector3(hw + 0.14, h * 0.5, z_mid), _mat_dark_cinder)

		# Transition bulkhead frames whenever width changes noticeably
		if i > 0 and absf(w - widths[i - 1]) > 0.3:
			var max_hw := maxf(hw, widths[i - 1] * 0.5)
			var min_hw := minf(hw, widths[i - 1] * 0.5)
			var wing := max_hw - min_hw + 0.3
			_add_box(root, Vector3(wing, h, 0.24), Vector3(-min_hw - wing * 0.5, h * 0.5, z_start), _mat_dark_cinder)
			_add_box(root, Vector3(wing, h, 0.24), Vector3(min_hw + wing * 0.5, h * 0.5, z_start), _mat_dark_cinder)

		# Dead shattered light fixtures high on the 6m ceiling
		_add_box(root, Vector3(0.36, 0.08, 2.0), Vector3(0.0, h - 0.06, z_mid), _mat_dead_tube, Vector3(0, 0, 5.0 if (i % 2 == 0) else -4.0), false)

		# Inexplicably lit patches (no overhead lamp — glowing directly on floor/wall)
		if i in lit_indices:
			var px := 0.35 if (i % 2 == 0) else -0.4
			_add_box(root, Vector3(1.5, 0.03, 2.2), Vector3(px, 0.02, z_mid), _mat_inexplicable_glow, Vector3(0, 14.0, 0), false)
			var spot := SpotLight3D.new()
			spot.position = Vector3(px, 4.2, z_mid)
			spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			spot.light_color = Color("d8f2e8")
			spot.light_energy = 4.6
			spot.spot_range = 7.5
			spot.spot_angle = 28.0
			root.add_child(spot)

	# Isolated outpost lamp light at z = -294m
	_add_light(root, Vector3(-1.8, 1.35, -293.8), Color("ffd89b"), 1.6, 8.5)
	_add_sign_label(root, "SECTOR 3 · ISOLATED OUTPOST\n孤立前哨（最后通讯点）", Vector3(-2.6, 2.2, -294.0), Vector3(0, 90, 0), 0.0036, Color("c4dfd4"))

	# M.E.G. Blockade & Warning Sign at z = -342m (just before Sector 4)
	_add_box(root, Vector3(3.8, 1.05, 0.55), Vector3(0.0, 0.525, -342.0), _mat_hazard_stripe)
	_add_box(root, Vector3(0.16, 2.8, 0.16), Vector3(-1.55, 1.4, -341.8), _mat_pipe_metal)
	_add_box(root, Vector3(0.16, 2.8, 0.16), Vector3(1.55, 1.4, -341.8), _mat_pipe_metal)
	# Crossbar warning sign board
	_add_box(root, Vector3(3.2, 1.15, 0.12), Vector3(0.0, 2.15, -341.7), _mat_meg_sign)
	_add_sign_label(
		root,
		"M.E.G. BLOCKADE · SECTOR 3 TERMINUS\nDO NOT PASS THIS POINT\nIMMINENT DEATH IN SECTOR 4\n前方禁止通行 · 第四区即刻致死",
		Vector3(0.0, 2.15, -341.60),
		Vector3.ZERO,
		0.0034,
		Color("ffffff"),
		Color("2a0000")
	)
	# Red warning beacons flanking barricade
	for bx: float in [-1.55, 1.55]:
		_add_cylinder(root, 0.12, 0.22, Vector3(bx, 2.92, -341.8), _mat_red_beacon)
		_add_light(root, Vector3(bx, 2.92, -341.3), Color("ff4030"), 2.8, 10.0)
	# Inexplicable pale patch lighting the barricade from ahead
	_add_light(root, Vector3(0.0, 3.6, -337.5), Color("d0ece2"), 2.4, 12.0)

# ---------------------------------------------------------------------------
# Sector 4: -350m -> -440m (Black-and-White Undulating Void)
# ---------------------------------------------------------------------------

func _build_sector_4() -> void:
	var root := Node3D.new()
	root.name = "Sector4_MonochromeVoid"
	_arch_root.add_child(root)

	# 22 undulating segments of ~4.1m each (-350m to -440m)
	var gap_segments := [7, 8, 11, 12, 16, 17]  # Missing floor exposing endless void below
	for i in 22:
		var z_mid := -352.0 - float(i) * 4.05
		var t := float(i) * 0.55
		var wave_y := sin(t) * 1.15
		var wave_x := cos(t * 0.7) * 0.65
		var roll_deg := sin(t * 0.9) * 20.0
		var w := 4.4 + sin(t * 1.3) * 1.0
		var h := 4.8 + cos(t * 0.8) * 1.1
		var is_gap: bool = i in gap_segments

		var seg_root := Node3D.new()
		seg_root.position = Vector3(wave_x, wave_y, z_mid)
		seg_root.rotation_degrees = Vector3(cos(t) * 5.0, 0.0, roll_deg)
		root.add_child(seg_root)

		var wall_mat: StandardMaterial3D = _mat_bw_stripe if (i % 2 == 0) else _mat_bw_white
		var alt_mat: StandardMaterial3D = _mat_bw_black if (i % 2 == 0) else _mat_bw_white

		# Walls & warped ceiling ribs
		_add_box(seg_root, Vector3(0.28, h, 4.15), Vector3(-w * 0.5, h * 0.5, 0.0), wall_mat)
		_add_box(seg_root, Vector3(0.28, h, 4.15), Vector3(w * 0.5, h * 0.5, 0.0), alt_mat)
		_add_box(seg_root, Vector3(w + 0.4, 0.24, 4.15), Vector3(0.0, h, 0.0), alt_mat)

		# Floor: present or missing over endless void
		if not is_gap:
			_add_box(seg_root, Vector3(w + 0.3, 0.24, 4.15), Vector3(0.0, -0.12, 0.0), _mat_bw_white if (i % 2 == 0) else _mat_bw_stripe)
		else:
			# Broken narrow rim fragments (no collision on outer edge)
			_add_box(seg_root, Vector3(0.75, 0.18, 2.2), Vector3(-w * 0.38, -0.10, 0.4), _mat_bw_white, Vector3(6, 12, -14), false)
			_add_box(seg_root, Vector3(0.65, 0.18, 1.8), Vector3(w * 0.36, -0.22, -0.6), _mat_bw_black, Vector3(-8, -10, 18), false)

		# Stark white overhead lighting every 3 segments
		if i % 3 == 0:
			_add_light(root, Vector3(wave_x, wave_y + h - 0.6, z_mid), Color("ffffff"), 2.9, 14.0)

	# Deep abyss receding monochrome monoliths far below the void gaps (emphasizing endless drop)
	for k in 14:
		var vz := -372.0 - float(k) * 4.5
		var vx := -2.6 if (k % 2 == 0) else 2.6
		_add_box(root, Vector3(0.55, 28.0, 0.55), Vector3(vx, -16.0, vz), _mat_void_pillar, Vector3(0, 0, sin(float(k)) * 8.0), false)

	# Floating anti-gravity debris chunks & distorted silhouettes above the void
	for d in 18:
		var dz := -358.0 - float(d) * 4.4
		var dx := sin(float(d) * 1.9) * 1.7
		var dy := 0.8 + cos(float(d) * 1.4) * 1.3
		var sz := Vector3(0.45 + fmod(float(d) * 0.17, 0.55), 0.38, 0.48)
		var mat: StandardMaterial3D = _mat_bw_white if (d % 2 == 0) else _mat_bw_black
		var chunk := _add_box(root, sz, Vector3(dx, dy, dz), mat, Vector3(d * 23.0, d * 37.0, d * 19.0), false)
		_floating_nodes.append({"node": chunk, "base_pos": chunk.position, "amp": 0.25, "spd": 1.1 + fmod(float(d), 3.0) * 0.3, "phase": float(d), "spin": true, "spin_dir": 1.0 if (d % 2 == 0) else -1.0})

	# Distorted elongated silhouettes hovering over the chasm
	for s_idx in 4:
		var sz_pos := -384.0 - float(s_idx) * 13.0
		var sx := -1.15 if (s_idx % 2 == 0) else 1.25
		var sil := _add_box(root, Vector3(0.42, 2.75, 0.18), Vector3(sx, 1.35 + float(s_idx % 2) * 0.5, sz_pos), _mat_silhouette, Vector3(0.0, 18.0 if sx < 0 else -18.0, 9.0 if sx < 0 else -9.0), false)
		_floating_nodes.append({"node": sil, "base_pos": sil.position, "amp": 0.32, "spd": 0.8, "phase": float(s_idx) * 1.5, "spin": false})

# ---------------------------------------------------------------------------
# Sector 5: -440m -> -500m ("The Uncompiled Seam / 零点折缝")
# ---------------------------------------------------------------------------

func _build_sector_5() -> void:
	var root := Node3D.new()
	root.name = "Sector5_UncompiledSeam"
	_arch_root.add_child(root)

	# Suspended fractured bridge path (440m -> 494m) made of alternating wireframe & white-tile slabs
	for i in 13:
		var z_mid := -442.0 - float(i) * 4.2
		var mat: StandardMaterial3D = _mat_wireframe_block if (i % 2 == 0) else _mat_white_tile_all
		var y_off := sin(float(i) * 0.45) * 0.22
		_add_box(root, Vector3(2.8, 0.18, 3.6), Vector3(0.0, y_off - 0.09, z_mid), mat)

		# Floating translucent mirror-refracting corridor walls on both sides
		var spread := 2.6 + float(i) * 0.14
		var mirror_l := _add_box(root, Vector3(0.14, 4.4, 3.4), Vector3(-spread, 2.2 + y_off, z_mid), _mat_mirror_slab, Vector3(0.0, 6.0, -4.0), false)
		var mirror_r := _add_box(root, Vector3(0.14, 4.4, 3.4), Vector3(spread, 2.2 - y_off, z_mid), _mat_mirror_slab, Vector3(0.0, -6.0, 4.0), false)
		_floating_nodes.append({"node": mirror_l, "base_pos": mirror_l.position, "amp": 0.18, "spd": 0.7, "phase": float(i), "spin": false})
		_floating_nodes.append({"node": mirror_r, "base_pos": mirror_r.position, "amp": 0.18, "spd": 0.7, "phase": float(i) + 1.4, "spin": false})

		# Wireframe structural fault blocks drifting overhead and in the flanks
		var wf := _add_box(root, Vector3(1.1, 1.1, 1.1), Vector3(-spread - 1.2 if (i % 2 == 0) else spread + 1.2, 3.6 + sin(float(i)) * 1.1, z_mid), _mat_wireframe_block, Vector3(i * 15.0, i * 24.0, 12.0), false)
		_floating_nodes.append({"node": wf, "base_pos": wf.position, "amp": 0.35, "spd": 0.9, "phase": float(i) * 0.8, "spin": true, "spin_dir": 1.0})

		# Backtrack Superposition: inverted ghostly echoes of Sector 1 blue tiles & white cinder blocks overhead!
		if i % 2 == 1:
			_add_box(root, Vector3(3.4, 0.14, 3.8), Vector3(0.0, 5.4, z_mid), _mat_echo_blue_tile, Vector3(0.0, 0.0, 180.0), false)
			_add_box(root, Vector3(0.22, 2.2, 3.4), Vector3(-1.9, 4.4, z_mid), _mat_echo_cinder, Vector3.ZERO, false)
			_add_box(root, Vector3(0.22, 2.2, 3.4), Vector3(1.9, 4.4, z_mid), _mat_echo_cinder, Vector3.ZERO, false)

		if i % 3 == 0:
			_add_light(root, Vector3(0.0, 3.4, z_mid), Color("e6f4ff"), 2.4, 15.0)

	# Monumental Terminal Climax at z = -494m..-498m:
	# Floating white-brick segmented arch framing the "Unrecorded Terminal / Blank Doorframe"
	var arch_z := -494.5
	# Platform pedestal
	_add_box(root, Vector3(5.6, 0.24, 5.2), Vector3(0.0, -0.12, arch_z), _mat_white_tile_all)
	# Blinding pure-white blank portal doorway
	_add_box(root, Vector3(2.2, 3.6, 0.14), Vector3(0.0, 1.85, arch_z - 0.6), _mat_terminal_white, Vector3.ZERO, false)
	# Crisp white-brick doorframe pillars + segmented floating arch voussoirs
	for side: float in [-1.0, 1.0]:
		for seg in 5:
			var brick := _add_box(root, Vector3(0.55, 0.58, 0.58), Vector3(side * 1.48, 0.35 + float(seg) * 0.72, arch_z - 0.2), _mat_cinder_white, Vector3(0, side * 4.0, side * float(seg) * 1.5), false)
			_floating_nodes.append({"node": brick, "base_pos": brick.position, "amp": 0.08, "spd": 1.0, "phase": float(seg) + side, "spin": false})
	# Arch crown floating bricks
	for a in 7:
		var ang: float = lerpf(-PI * 0.42, PI * 0.42, float(a) / 6.0)
		var ax := sin(ang) * 1.85
		var ay := 3.65 + cos(ang) * 1.25
		var crown := _add_box(root, Vector3(0.62, 0.48, 0.58), Vector3(ax, ay, arch_z - 0.2), _mat_cinder_white, Vector3(0.0, 0.0, -rad_to_deg(ang)), false)
		_floating_nodes.append({"node": crown, "base_pos": crown.position, "amp": 0.12, "spd": 0.85, "phase": float(a) * 0.6, "spin": false})

	# Concentric floating wireframe halo blocks framing the terminal
	for r in 8:
		var ang := float(r) * TAU / 8.0
		var rx := cos(ang) * 3.5
		var ry := 2.4 + sin(ang) * 2.3
		var halo := _add_box(root, Vector3(0.75, 0.75, 0.75), Vector3(rx, ry, arch_z - 1.2), _mat_wireframe_block, Vector3(r * 20.0, r * 30.0, 0.0), false)
		_floating_nodes.append({"node": halo, "base_pos": halo.position, "amp": 0.25, "spd": 0.95, "phase": ang, "spin": true, "spin_dir": 1.0})

	_add_light(root, Vector3(0.0, 2.4, arch_z + 2.5), Color("ffffff"), 3.8, 18.0)
	_add_box(root, Vector3(2.55, 3.9, 0.08), Vector3(0.0, 1.85, arch_z - 0.68), _mat_wireframe_block, Vector3.ZERO, false)
	_add_sign_label(
		root,
		"SECTOR 5 // THE UNCOMPILED SEAM\n零点折缝 · 未记录终止门扉 [Z = -500.0m]",
		Vector3(0.0, 5.35, arch_z + 1.2),
		Vector3.ZERO,
		0.0065,
		Color("0e2233"),
		Color("ffffff")
	)
