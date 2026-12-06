extends "res://framework/level/AcademyLevelBase.gd"
class_name CitadelLevel
## Stormveil/Leyndell-grade 1900 Grand Hotel & Metropolitan Transit Citadel opening level.
## Built on the 5-stage Macro-First + Hierarchical PCG pipeline (CitadelMacroGraph -> CitadelDetailKit -> CitadelBuilder).

const MacroGraph := preload("res://levels/opening_15m_citadel/CitadelMacroGraph.gd")
const Builder := preload("res://levels/opening_15m_citadel/CitadelBuilder.gd")
const PlayerScene := preload("res://gameplay/player/RoguePlayer.tscn")

var run_seed := 1900
var player: CharacterBody3D
var build_result: Dictionary = {}
var _pendulum_pivot: Node3D
var _t := 0.0

var _cutaway_saved_env: Environment = null
var _cutaway_saved_lights: Array[Dictionary] = []
var _cutaway_temp_lights: Array[OmniLight3D] = []


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "opening_15m_citadel_1900",
		"title": "1900 百年大饭店与大都会中转站 · 三层立体箱庭",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			{"id": "cit_desk_302", "kind": "recipe", "catalog_id": "pedestal_desk", "pos": Vector3(10.8, 4.5, 4.3), "yaw": -PI * 0.5, "params": {}, "zone": "F2 302客房"},
			{"id": "cit_lamp_302", "kind": "recipe", "catalog_id": "banker_lamp", "pos": Vector3(10.8, 5.36, 4.3), "yaw": 0.0, "params": {"light_energy": 1.1}, "zone": "F2 302客房"},
		],
		"interactables": [
			{
				"id": "cit_guest_notice",
				"title": "门背《夜间住客与同行旅客安全须知》",
				"anchor_world": Vector3(9.0, 6.0, 5.6),
				"hotspots": [{
					"id": "cit_read_notice", "part_name": "官僚告示", "verb": "阅读五条须知",
					"world_pos": Vector3(9.0, 6.0, 5.6), "action_id": "read_notice", "dialogue_id": "dlg_cit_notice",
				}],
			},
		],
		"triggers": [
			{"id": "trg_cit_f2_overlook", "how": "二层回廊俯瞰中庭", "source_id": "f2_mezzanine", "condition": "踏出 302 房门", "dialogue_id": "dlg_cit_overlook", "effect": "开局即见一楼 9m 傅科摆、奥赛金色大钟与站台铁闸"},
			{"id": "trg_cit_304_hale", "how": "304 室青焰前摇", "source_id": "room_304", "condition": "霍铎伸手拧大青焰阀", "dialogue_id": "dlg_cit_hale_warn", "effect": "4.0s 可视前摇供玩家制止并湿布蒙灯握铜管"},
		],
		"dialogues": [
			{"id": "dlg_cit_notice", "speaker": "", "voice_profile": "resident", "text_zh": "暖砖勿越铜边；青火开大阀；离房压铜元留微火；离馆必摇退房铃；遇角落怪客低头看报。", "text_en": "Stay inside brass hearth tiles; open valve on cyan flame; leave coin and pilot flame; ring checkout bell; read paper past odd strangers."},
			{"id": "dlg_cit_overlook", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "往楼下看——一楼大厅的巨型傅科摆和金色大钟就在脚下，站台铁闸也在正对面。我们先去隔壁 304 看看。", "text_en": "Look down from the gallery—the giant Foucault pendulum and gilded station clock are right below us, with the platform gate straight ahead."},
			{"id": "dlg_cit_hale_warn", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "灯焰转青绿了，按铁路局规矩得把煤气阀拧到最大——我这就去拧！", "text_en": "Flame turned cyan—railroad rules say open the gas valve all the way. Reaching for it now!"},
		],
		"ai_routes": [
			{
				"actor_id": "hale",
				"actor_name": "霍铎 (Hale)",
				"role": "partner",
				"waypoints": [
					{"pos": Vector3(9.0, 4.5, 3.0), "action": "在 F2 302 暖砖客房醒来", "rule_tag": "P-02", "foreshadow_sec": 0.0, "dialogue_id": "dlg_cit_overlook"},
					{"pos": Vector3(15.75, 4.5, 1.35), "action": "在 304 室准备拧大青焰煤气阀（需玩家制止）", "rule_tag": "P-04", "is_rule_mistake": true, "foreshadow_sec": 4.0, "dialogue_id": "dlg_cit_hale_warn"},
				],
			},
		],
	}


func _on_level_ready() -> void:
	build_result = Builder.build_citadel(self, run_seed)
	var pend: Dictionary = build_result.get("pendulum", {})
	if pend.has("pivot") and pend["pivot"] is Node3D:
		_pendulum_pivot = pend["pivot"]
	elif pend.has("bob_pivot") and pend["bob_pivot"] is Node3D:
		_pendulum_pivot = pend["bob_pivot"]

	player = PlayerScene.instantiate()
	player.first_person = true
	add_child(player)
	player.spawn_at(Vector3(9.0, 4.55, 3.0), 0.0, 0.0)


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_pendulum_pivot):
		_pendulum_pivot.rotation.z = sin(_t * TAU / 7.0) * 0.24


func get_level_camera() -> Camera3D:
	return player.camera() if is_instance_valid(player) else null


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


## Returns 10 precision-calibrated camera viewpoints for visual screenshot auditing.
func get_audit_viewpoints() -> Array[Dictionary]:
	var graph: Dictionary = build_result.get("graph", {})
	var cells: Dictionary = graph.get("cells", {})
	var _room_pos := func(substr: String, fallback: Vector3) -> Vector3:
		for coord: Vector3i in cells:
			var c: Dictionary = cells[coord]
			if str(c["room_id"]).contains(substr) and not bool(c["is_atrium_void"]):
				return MacroGraph.cell_center_world(coord, float(c["floor_y"]))
		return fallback

	var p302: Vector3 = _room_pos.call("302", Vector3(3.0, 4.5, 3.0))
	var p304: Vector3 = _room_pos.call("304", Vector3(15.0, 4.5, 3.0))
	var pstair: Vector3 = _room_pos.call("stairwell_tower_f1", Vector3(9.0, 0.0, 9.0))
	var plift: Vector3 = _room_pos.call("liftside", Vector3(27.0, 0.0, 21.0))
	var plgap: Vector3 = MacroGraph.cell_center_world(Vector3i(1, 2, 2), MacroGraph.Y_F25)
	var pb1: Vector3 = MacroGraph.cell_center_world(Vector3i(3, -1, 2), MacroGraph.Y_B1)

	return [
		{"name": "v01_f2_room302_hearth", "pos": p302 + Vector3(-1.95, 1.65, 2.25), "target": p302 + Vector3(0.35, 1.05, -2.0)},
		{"name": "v02_f2_room304_cyan", "pos": p304 + Vector3(-1.55, 1.55, 2.35), "target": p304 + Vector3(0.55, 1.20, -1.60)},
		{"name": "v03_f2_atrium_overlook", "pos": Vector3(15.2, 6.25, 10.6), "target": Vector3(18.6, 3.2, 19.2)},
		{"name": "v04_dark_stairwell_portal", "pos": pstair + Vector3(-1.75, 3.25, -1.95), "target": pstair + Vector3(-0.45, 5.65, 2.95)},
		{"name": "v05_f1_gatehouse_overhang", "pos": Vector3(15.0, 1.45, 1.2), "target": Vector3(16.6, 2.65, 9.5)},
		{"name": "v06_f1_liftside_hub", "pos": plift + Vector3(-1.8, 1.6, 1.8), "target": plift + Vector3(0.6, 1.45, -2.4)},
		{"name": "v07_f15_dining_terrace", "pos": Vector3(2.0, 3.2, 6.2), "target": Vector3(3.8, 2.25, 13.5)},
		{"name": "v08_f25_lgap_drop", "pos": plgap + Vector3(1.60, 2.35, -1.45), "target": plgap + Vector3(-1.15, -3.00, 1.20), "fov": 68.0},
		{"name": "v09_b1_pipe_maze", "pos": pb1 + Vector3(3.45, 3.35, 2.15), "target": pb1 + Vector3(6.80, 2.20, 0.45), "fov": 74.0},
		{"name": "v10_birdseye_cutaway", "pos": Vector3(-4.9, 22.1, 40.9), "target": Vector3(18.0, 1.0, 18.0), "fov": 48.0, "cutaway": true},
	]


## Toggles architectural cutaway mode for the Bird's-Eye Cutaway capture (restored immediately after).
func set_birdseye_cutaway_mode(enabled: bool) -> void:
	for n in build_result.get("cutaway_nodes", []):
		if n is Node3D and is_instance_valid(n):
			(n as Node3D).visible = not enabled

	var we := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if enabled:
		if we != null and _cutaway_saved_env == null:
			var env := Environment.new()
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("111927")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("2b3c58")
			env.ambient_light_energy = 0.35
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
			env.glow_enabled = true
			env.glow_intensity = 0.45
			env.glow_bloom = 0.15
			_cutaway_saved_env = we.environment
			we.environment = env

		_cutaway_saved_lights.clear()
		var lights_root: Node = build_result.get("lights_root", null)
		if lights_root != null:
			for l in lights_root.find_children("*", "OmniLight3D", true, false):
				var omni := l as OmniLight3D
				_cutaway_saved_lights.append({"node": omni, "e": omni.light_energy, "r": omni.omni_range})
				omni.light_energy *= 1.75
				omni.omni_range *= 1.35
		var pend_light: Variant = build_result.get("pendulum", {}).get("light", null)
		if pend_light is OmniLight3D:
			var po := pend_light as OmniLight3D
			_cutaway_saved_lights.append({"node": po, "e": po.light_energy, "r": po.omni_range})
			po.light_energy = 4.2
			po.omni_range = 20.0

		var boost_specs := [
			{"pos": Vector3(9.0, 4.2, 9.0), "color": Color("ffb35c"), "energy": 3.4, "range": 14.0},
			{"pos": Vector3(3.0, -1.0, 21.0), "color": Color("ffb35c"), "energy": 3.0, "range": 12.0},
			{"pos": Vector3(12.0, -2.2, 21.0), "color": Color("28ffd0"), "energy": 3.8, "range": 16.0},
			{"pos": Vector3(21.0, -2.2, 21.0), "color": Color("28ffd0"), "energy": 3.6, "range": 15.0},
		]
		for sp in boost_specs:
			var tl := OmniLight3D.new()
			tl.position = sp["pos"]
			tl.light_color = sp["color"]
			tl.light_energy = sp["energy"]
			tl.omni_range = sp["range"]
			tl.omni_attenuation = 1.15
			add_child(tl)
			_cutaway_temp_lights.append(tl)
	else:
		if we != null and _cutaway_saved_env != null:
			we.environment = _cutaway_saved_env
			_cutaway_saved_env = null
		for rec in _cutaway_saved_lights:
			if is_instance_valid(rec["node"]):
				(rec["node"] as OmniLight3D).light_energy = rec["e"]
				(rec["node"] as OmniLight3D).omni_range = rec["r"]
		_cutaway_saved_lights.clear()
		for tl in _cutaway_temp_lights:
			if is_instance_valid(tl):
				tl.queue_free()
		_cutaway_temp_lights.clear()
