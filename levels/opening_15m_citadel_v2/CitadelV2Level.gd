extends "res://framework/level/AcademyLevelBase.gd"
class_name CitadelV2Level
## Citadel V2 formal level class (120m non-orthogonal 1900 Grand Hotel & Metropolitan Transit Citadel).
## Features 6 rotated/staggered buildings, a 12m central rotunda with an 11m Foucault pendulum,
## sunken rail ravine, curved cast-iron arc viaduct, 2.0m broken jump bridge, counterweight drawbridge
## & one-way iron gate shortcuts, Mansard rooftop weaving lines with kick-down ladders, spiral stone
## stair tower + east liftside safe hub, and an underground Ø2.2m dual-mode hollow pipe labyrinth.

const Builder := preload("res://levels/opening_15m_citadel_v2/CitadelV2Builder.gd")
const PlayerScene := preload("res://gameplay/player/RoguePlayer.tscn")

const PENDULUM_PERIOD_SEC := 6.65  # T = 2*pi*sqrt(11.0 / 9.81) ~= 6.65s for an 11m Foucault pendulum
const PENDULUM_MAX_ANGLE_RAD := 0.22
const NIGHT_INDIGO_HEX := "111927"

var run_seed := 1900
var player: CharacterBody3D
var build_result: Dictionary = {}

var _pendulum_pivot: Node3D
var _t := 0.0
var _unlocked_shortcuts: Dictionary = {}

var _cutaway_saved_env: Environment = null
var _cutaway_saved_lights: Array[Dictionary] = []
var _cutaway_temp_lights: Array[Light3D] = []


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "opening_15m_citadel_v2_1900",
		"title": "1900 百年大饭店与大都会中转站 V2 · 旋转错位立体箱庭",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [
			{
				"id": "cit2_desk_302",
				"kind": "recipe",
				"catalog_id": "pedestal_desk",
				"pos": Vector3(-22.2, 4.5, -14.8),
				"yaw": deg_to_rad(-18.0),
				"params": {},
				"zone": "旋转 B 栋 302 暖砖套房",
			},
			{
				"id": "cit2_lamp_302",
				"kind": "recipe",
				"catalog_id": "banker_lamp",
				"pos": Vector3(-22.2, 5.36, -14.8),
				"yaw": deg_to_rad(-18.0),
				"params": {"light_energy": 1.15},
				"zone": "旋转 B 栋 302 暖砖套房",
			},
			{
				"id": "cit2_booklet_302",
				"kind": "recipe",
				"catalog_id": "rules_booklet",
				"pos": Vector3(-21.75, 5.34, -14.55),
				"yaw": deg_to_rad(-12.0),
				"params": {},
				"zone": "旋转 B 栋 302 暖砖套房",
			},
			{
				"id": "cit2_watch_302",
				"kind": "recipe",
				"catalog_id": "pocket_watch",
				"pos": Vector3(-22.55, 5.34, -14.95),
				"yaw": deg_to_rad(15.0),
				"params": {},
				"zone": "旋转 B 栋 302 暖砖套房",
			},
		],
		"interactables": [
			{
				"id": "cit2_guest_notice",
				"title": "门背《夜间住客与同行旅客安全须知》",
				"anchor_world": Vector3(-20.4, 6.0, -13.2),
				"hotspots": [
					{
						"id": "cit2_read_notice",
						"part_name": "官僚告示",
						"verb": "阅读五条须知",
						"world_pos": Vector3(-20.4, 6.0, -13.2),
						"action_id": "read_notice",
						"dialogue_id": "dlg_cit2_notice",
					},
				],
			},
			{
				"id": "cit2_drawbridge_winch",
				"title": "配重吊桥铁链绞盘",
				"anchor_world": Vector3(14.5, 5.4, 18.0),
				"hotspots": [
					{
						"id": "cit2_lower_drawbridge",
						"part_name": "配重铁栓",
						"verb": "释放配重放下吊桥",
						"world_pos": Vector3(14.5, 5.4, 18.0),
						"action_id": "unlock_shortcut:counterweight_drawbridge",
						"dialogue_id": "dlg_cit2_drawbridge",
					},
				],
			},
			{
				"id": "cit2_iron_gate_latch",
				"title": "东侧单向铸铁门门栓",
				"anchor_world": Vector3(19.0, 1.3, 12.0),
				"hotspots": [
					{
						"id": "cit2_open_iron_gate",
						"part_name": "内侧插销",
						"verb": "从内侧拉开单向铁门",
						"world_pos": Vector3(19.0, 1.3, 12.0),
						"action_id": "unlock_shortcut:one_way_iron_gate",
						"dialogue_id": "dlg_cit2_iron_gate",
					},
				],
			},
			{
				"id": "cit2_rooftop_ladder",
				"title": "曼萨德屋顶折叠铁梯",
				"anchor_world": Vector3(-8.5, 11.2, 16.0),
				"hotspots": [
					{
						"id": "cit2_kick_ladder",
						"part_name": "折叠铁梯卡扣",
						"verb": "踹下折梯贯通回廊",
						"world_pos": Vector3(-8.5, 11.2, 16.0),
						"action_id": "unlock_shortcut:rooftop_kick_ladder",
						"dialogue_id": "dlg_cit2_rooftop_ladder",
					},
				],
			},
		],
		"triggers": [
			{
				"id": "trg_cit2_rotunda_overlook",
				"how": "旋转 B 栋二层挑廊俯瞰中央穹顶中庭",
				"source_id": "bldg_b_mezzanine",
				"condition": "走出 302 暖砖套房",
				"dialogue_id": "dlg_cit2_overlook",
				"effect": "开局即见 12m 穹顶中庭、11m 傅科摆、奥赛金钟与下沉铁轨高架桥",
			},
			{
				"id": "trg_cit2_304_hale",
				"how": "旋转 B 栋 304 青焰室前摇",
				"source_id": "bldg_b_304",
				"condition": "霍铎走近青焰煤气阀并抬手准备拧大",
				"dialogue_id": "dlg_cit2_hale_warn",
				"effect": "提供 4.0s 可视前摇供玩家及时制止并湿布蒙灯握铜管",
			},
			{
				"id": "trg_cit2_drawbridge_shortcut",
				"how": "释放配重吊桥与单向铁门捷径",
				"source_id": "cit2_drawbridge_winch",
				"condition": "绕行屋顶或地下管网抵达吊桥内侧绞盘",
				"dialogue_id": "dlg_cit2_drawbridge",
				"effect": "贯通全城大回环，直连东侧升降机安全枢纽",
			},
		],
		"dialogues": [
			{
				"id": "dlg_cit2_notice",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "暖砖勿越铜边；青火开大阀；离房压铜元留微火；离馆必摇退房铃；遇角落怪客低头看报。",
				"text_en": "Stay inside brass hearth tiles; open valve on cyan flame; leave coin and pilot flame; ring checkout bell; read paper past odd strangers.",
			},
			{
				"id": "dlg_cit2_overlook",
				"speaker": "霍铎",
				"voice_profile": "hale",
				"text_zh": "从这栋偏转楼的廊桥往外看——中央穹顶下的 11 米傅科摆和金色大钟正对着铁轨沟壑与弧形高架桥。我们先去隔壁 304 看看。",
				"text_en": "Look out from this angled gallery—the 11-meter Foucault pendulum and gilded clock under the rotunda face the rail ravine and curved viaduct. Let's check Room 304 next door.",
			},
			{
				"id": "dlg_cit2_hale_warn",
				"speaker": "霍铎",
				"voice_profile": "hale",
				"text_zh": "灯焰转青绿了，按铁路局旧规得把煤气阀拧到最大——我这就伸手去拧！",
				"text_en": "The flame turned cyan—old railway rules say open the gas valve all the way. Reaching for it now!",
			},
			{
				"id": "dlg_cit2_drawbridge",
				"speaker": "霍铎",
				"voice_profile": "hale",
				"text_zh": "配重铁链松开了！吊桥落稳，这下可以直接横穿中庭回到东侧升降机安全点。",
				"text_en": "Counterweight chain released! The drawbridge is down—now we have a straight loop back to the east liftside hub.",
			},
			{
				"id": "dlg_cit2_iron_gate",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "沉重的铸铁门栓已从内侧拔开，通往悬崖斜坡与穹顶中庭的近道现已贯通。",
				"text_en": "The heavy cast-iron bolt is drawn from the inside, opening the shortcut between the cliff ramp and rotunda.",
			},
			{
				"id": "dlg_cit2_rooftop_ladder",
				"speaker": "",
				"voice_profile": "resident",
				"text_zh": "折叠铁梯重重落向石阶，屋顶双线与下方廊道之间已建立起稳定的捷径。",
				"text_en": "The folding iron ladder clangs down onto the stone landing, linking the Mansard rooftops to the lower walkway.",
			},
		],
		"ai_routes": [
			{
				"actor_id": "hale",
				"actor_name": "霍铎 (Hale)",
				"role": "partner",
				"waypoints": [
					{
						"pos": Vector3(-20.8, 4.5, -14.2),
						"action": "在旋转 B 栋 302 暖砖套房壁炉旁醒来",
						"rule_tag": "P-02",
						"foreshadow_sec": 0.0,
						"dialogue_id": "dlg_cit2_overlook",
					},
					{
						"pos": Vector3(-14.6, 4.5, -16.8),
						"action": "在旋转 B 栋 304 青焰室伸手准备拧大煤气阀（4.0s 可视前摇，需玩家制止）",
						"rule_tag": "P-04",
						"is_rule_mistake": true,
						"foreshadow_sec": 4.0,
						"dialogue_id": "dlg_cit2_hale_warn",
					},
				],
			},
		],
	}


func _apply_twilight_sky() -> void:
	var we := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null and we.environment != null:
		var env := we.environment.duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("18263d")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("465e82")
		env.ambient_light_energy = 0.55
		env.fog_enabled = true
		env.fog_light_color = Color("1e2e4a")
		env.fog_density = 0.0022
		we.environment = env

func _on_level_ready() -> void:
	_apply_twilight_sky()
	build_result = Builder.build_citadel_v2(self, run_seed)
	_bind_pendulum_pivot()

	var spawn_info := _resolve_player_spawn()
	player = PlayerScene.instantiate()
	player.first_person = true
	add_child(player)
	player.spawn_at(spawn_info["pos"], float(spawn_info["yaw"]), 0.0)


func _bind_pendulum_pivot() -> void:
	var pend: Variant = build_result.get("pendulum", {})
	if pend is Node3D:
		_pendulum_pivot = pend as Node3D
		return
	if pend is Dictionary:
		var pd: Dictionary = pend
		for k in ["pivot", "bob_pivot", "arm_pivot", "node"]:
			if pd.has(k) and pd[k] is Node3D:
				_pendulum_pivot = pd[k] as Node3D
				return
	var found := find_child("FoucaultPendulumPivot", true, false)
	if found is Node3D:
		_pendulum_pivot = found as Node3D


func _resolve_player_spawn() -> Dictionary:
	var default_pos := Vector3(-21.0, 4.6, -13.8)
	var default_yaw := deg_to_rad(-18.0)

	if build_result.has("player_spawn"):
		var ps: Variant = build_result["player_spawn"]
		if ps is Vector3:
			return {"pos": ps, "yaw": float(build_result.get("player_spawn_yaw", default_yaw))}
		if ps is Dictionary and ps.get("pos") is Vector3:
			return {"pos": ps["pos"], "yaw": float(ps.get("yaw", default_yaw))}

	if build_result.get("spawn_pos") is Vector3:
		return {"pos": build_result["spawn_pos"], "yaw": float(build_result.get("spawn_yaw", default_yaw))}

	var b302 := _resolve_anchor(["bldg_b_302_spawn", "room_302_spawn", "bldg_b_302", "room_302"], Vector3.INF)
	if b302 != Vector3.INF:
		var yaw := _resolve_building_yaw("B", default_yaw)
		return {"pos": b302 + Vector3(0.0, 0.1, 0.0), "yaw": yaw}

	return {"pos": default_pos, "yaw": default_yaw}


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_pendulum_pivot):
		_pendulum_pivot.rotation.z = sin(_t * TAU / PENDULUM_PERIOD_SEC) * PENDULUM_MAX_ANGLE_RAD


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("unlock_shortcut:"):
		var sid := action_id.trim_prefix("unlock_shortcut:")
		unlock_shortcut_by_id(sid)


func get_level_camera() -> Camera3D:
	return player.camera() if is_instance_valid(player) else null


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


## Unlocks a Citadel V2 shortcut (drawbridge, one-way iron gate, rooftop kick-down ladder, etc.) by ID.
func unlock_shortcut_by_id(shortcut_id: String) -> bool:
	if shortcut_id.is_empty():
		return false
	if bool(_unlocked_shortcuts.get(shortcut_id, false)):
		return true

	var matched := false

	# 1. Delegate to Builder static helper if provided via Script reference.
	var builder_script: Variant = Builder
	if builder_script != null and builder_script.has_method("unlock_shortcut_by_id"):
		matched = bool(builder_script.call("unlock_shortcut_by_id", build_result, shortcut_id))

	# 2. Inspect build_result["shortcuts"] registry (Dictionary or Array).
	if not matched:
		var shortcuts_var: Variant = build_result.get("shortcuts", {})
		var entry: Variant = null
		if shortcuts_var is Dictionary and (shortcuts_var as Dictionary).has(shortcut_id):
			entry = (shortcuts_var as Dictionary)[shortcut_id]
		elif shortcuts_var is Array:
			for item in shortcuts_var:
				if item is Dictionary and str((item as Dictionary).get("id", "")) == shortcut_id:
					entry = item
					break
		if entry != null:
			matched = _apply_shortcut_unlock(entry)

	# 3. Fallback: search scene tree for a node carrying the shortcut_id name/metadata.
	if not matched:
		var node := find_child(shortcut_id, true, false)
		if node != null:
			matched = _apply_shortcut_unlock(node)

	if matched:
		_unlocked_shortcuts[shortcut_id] = true
		unlocked_flags[shortcut_id] = true
		unlocked_flags["shortcut_" + shortcut_id] = true
	return matched


func _apply_shortcut_unlock(entry: Variant) -> bool:
	if entry is Callable:
		(entry as Callable).call()
		return true

	if entry is Node:
		var n := entry as Node
		if n.has_method("unlock"):
			n.call("unlock")
			return true
		if n.has_method("set_unlocked"):
			n.call("set_unlocked", true)
			return true
		if n is Node3D:
			_set_node_active_state(n as Node3D, false)
			return true
		return false

	if entry is Dictionary:
		var d: Dictionary = entry
		var acted := false
		for cb_key in ["unlock_callable", "on_unlock", "callback"]:
			if d.get(cb_key) is Callable:
				(d[cb_key] as Callable).call()
				acted = true
		if d.get("node") is Node:
			var nd: Node = d["node"]
			if nd.has_method("unlock"):
				nd.call("unlock")
				acted = true
			elif nd.has_method("set_unlocked"):
				nd.call("set_unlocked", true)
				acted = true
		for hide_key in ["blocker", "gate", "barrier", "locked_node"]:
			if d.get(hide_key) is Node3D:
				_set_node_active_state(d[hide_key] as Node3D, false)
				acted = true
		for ln in d.get("locked_nodes", []):
			if ln is Node3D:
				_set_node_active_state(ln as Node3D, false)
				acted = true
		for show_key in ["bridge", "drawbridge", "ladder", "unlocked_node"]:
			if d.get(show_key) is Node3D:
				var sn := d[show_key] as Node3D
				_set_node_active_state(sn, true)
				if d.get("unlocked_pos") is Vector3:
					sn.position = d["unlocked_pos"]
				if d.get("unlocked_rot") is Vector3:
					sn.rotation = d["unlocked_rot"]
				elif d.has("unlocked_rot_x"):
					sn.rotation.x = float(d["unlocked_rot_x"])
				acted = true
		for un in d.get("unlocked_nodes", []):
			if un is Node3D:
				_set_node_active_state(un as Node3D, true)
				acted = true
		if acted:
			d["unlocked"] = true
		return acted

	return false


func _set_node_active_state(node: Node3D, active: bool) -> void:
	if not is_instance_valid(node):
		return
	node.visible = active
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = 1 if active else 0
	for cs in node.find_children("*", "CollisionShape3D", true, false):
		(cs as CollisionShape3D).disabled = not active


## Returns 12 precision-calibrated camera viewpoints covering the entire 120m Citadel V2 estate.
## Every entry uses the `"target"` key.
func get_audit_viewpoints() -> Array[Dictionary]:
	var b302 := _resolve_anchor(["bldg_b_302", "room_302", "bldg_b_302_hearth"], Vector3(-21.0, 4.5, -14.0))
	var b304 := _resolve_anchor(["bldg_b_304", "room_304", "bldg_b_304_cyan"], Vector3(-14.5, 4.5, -16.5))
	var rotunda := _resolve_anchor(["rotunda_center", "rotunda_atrium", "atrium_center"], Vector3(0.0, 0.0, 0.0))
	var cliff_ramp := _resolve_anchor(["diagonal_cliff_ramp", "cliff_ramp"], Vector3(-26.0, 2.0, 14.0))
	var viaduct := _resolve_anchor(["curved_arc_viaduct", "arc_viaduct", "viaduct"], Vector3(0.0, 4.2, -26.0))
	var broken_bridge := _resolve_anchor(["broken_jump_bridge", "broken_bridge", "jump_bridge"], Vector3(22.0, 6.0, -16.0))
	var drawbridge := _resolve_anchor(["counterweight_drawbridge", "drawbridge", "iron_gate_shortcut"], Vector3(16.0, 4.5, 16.0))
	var rooftop := _resolve_anchor(["rooftop_weaving_drop", "rooftop_line", "mansard_rooftop"], Vector3(-10.0, 11.0, 14.0))
	var spiral_liftside := _resolve_anchor(["spiral_tower_liftside", "spiral_tower", "liftside_hub"], Vector3(28.0, 2.0, 4.0))
	var pipe_maze := _resolve_anchor(["hollow_pipe_labyrinth", "pipe_labyrinth", "b1_pipes"], Vector3(4.0, -5.0, 8.0))
	var city_center := _resolve_city_center(rotunda)

	var b_yaw := _resolve_building_yaw("B", deg_to_rad(-18.0))

	var base_views: Array[Dictionary] = [
		{
			"name": "v01_bldg_b_302_hearth",
			"pos": b302 + _rot_y(Vector3(-2.1, 1.65, 2.3), b_yaw),
			"target": b302 + _rot_y(Vector3(0.45, 1.05, -2.0), b_yaw),
			"fov": 74.0,
			"cutaway": false,
			"desc": "旋转 B 栋 302 暖砖壁炉套房",
		},
		{
			"name": "v02_bldg_b_304_cyan_hale",
			"pos": b304 + _rot_y(Vector3(-1.75, 1.6, 2.4), b_yaw),
			"target": b304 + _rot_y(Vector3(0.55, 1.25, -1.65), b_yaw),
			"fov": 74.0,
			"cutaway": false,
			"desc": "旋转 B 栋 304 青焰室与霍铎",
		},
		{
			"name": "v03_rotunda_atrium_clock",
			"pos": rotunda + Vector3(-9.5, 7.8, 9.8),
			"target": rotunda + Vector3(0.0, 4.6, -1.5),
			"fov": 76.0,
			"cutaway": false,
			"desc": "中央 12m 穹顶中庭、11m 傅科摆、奥赛金钟与高空横梁",
		},
		{
			"name": "v04_diagonal_cliff_ramp",
			"pos": cliff_ramp + Vector3(-11.5, 6.2, 13.5),
			"target": cliff_ramp + Vector3(4.5, 2.4, -5.0),
			"fov": 72.0,
			"cutaway": false,
			"desc": "非正交 25° 悬崖斜坡与旋转建筑群外立面",
		},
		{
			"name": "v05_curved_arc_viaduct",
			"pos": viaduct + Vector3(-15.0, 5.8, -11.5),
			"target": viaduct + Vector3(3.5, 0.2, 2.5),
			"fov": 72.0,
			"cutaway": false,
			"desc": "弯曲铸铁弧形高架桥跨越下沉铁轨沟壑",
		},
		{
			"name": "v06_broken_jump_bridge",
			"pos": broken_bridge + Vector3(-6.2, 2.6, 5.4),
			"target": broken_bridge + Vector3(2.8, 0.4, -2.2),
			"fov": 72.0,
			"cutaway": false,
			"desc": "规定断裂 2.0m 断桥跳台与警示灯",
		},
		{
			"name": "v07_counterweight_drawbridge",
			"pos": drawbridge + Vector3(-7.8, 4.4, 8.2),
			"target": drawbridge + Vector3(1.5, 1.2, -2.5),
			"fov": 72.0,
			"cutaway": false,
			"desc": "可开启配重吊桥与单向铁门捷径",
		},
		{
			"name": "v08_rooftop_weaving_drop",
			"pos": rooftop + Vector3(-9.2, 5.6, 10.4),
			"target": rooftop + Vector3(3.2, -1.6, -4.8),
			"fov": 74.0,
			"cutaway": false,
			"desc": "多栋曼萨德屋顶双线与单向下跳/踹下折梯",
		},
		{
			"name": "v09_spiral_tower_liftside",
			"pos": spiral_liftside + Vector3(-7.2, 4.8, 7.6),
			"target": spiral_liftside + Vector3(1.2, 2.6, -2.8),
			"fov": 74.0,
			"cutaway": false,
			"desc": "螺旋石梯塔楼与东侧升降机安全枢纽",
		},
		{
			"name": "v10_hollow_pipe_labyrinth",
			"pos": pipe_maze + Vector3(-5.8, 1.85, 4.6),
			"target": pipe_maze + Vector3(4.5, 0.9, -2.2),
			"fov": 76.0,
			"cutaway": false,
			"desc": "地下 Ø2.2m 内外双模态空心管网与青蓝冷光",
		},
		{
			"name": "v11_birdseye_exterior_120m",
			"pos": city_center + Vector3(-68.0, 56.0, 74.0),
			"target": city_center + Vector3(0.0, 2.5, 0.0),
			"fov": 50.0,
			"cutaway": false,
			"exterior_night": true,
			"desc": "120m 全城室外全景（深靛蓝夜空）",
		},
		{
			"name": "v12_birdseye_cutaway_120m",
			"pos": city_center + Vector3(-64.0, 58.0, 70.0),
			"target": city_center + Vector3(0.0, 1.0, 0.0),
			"fov": 50.0,
			"cutaway": true,
			"exterior_night": false,
			"desc": "120m 全城剖面图（掀开屋顶露室内与地下空心管网）",
		},
	]

	# Allow CitadelV2Builder to provide exact geometry-calibrated overrides by viewpoint name.
	var builder_vps: Variant = build_result.get("viewpoints", {})
	if builder_vps is Dictionary and not (builder_vps as Dictionary).is_empty():
		var bv_dict: Dictionary = builder_vps
		for vp in base_views:
			var vname: String = str(vp["name"])
			if bv_dict.has(vname) and bv_dict[vname] is Dictionary:
				_merge_viewpoint_override(vp, bv_dict[vname] as Dictionary)
	elif builder_vps is Array and not (builder_vps as Array).is_empty():
		var by_name: Dictionary = {}
		for item in builder_vps:
			if item is Dictionary and item.has("name"):
				by_name[str(item["name"])] = item
		for vp in base_views:
			var vname: String = str(vp["name"])
			if by_name.has(vname):
				_merge_viewpoint_override(vp, by_name[vname] as Dictionary)

	return base_views


func _merge_viewpoint_override(dst: Dictionary, src: Dictionary) -> void:
	if src.get("pos") is Vector3:
		dst["pos"] = src["pos"]
	elif src.get("position") is Vector3:
		dst["pos"] = src["position"]
	if src.get("target") is Vector3:
		dst["target"] = src["target"]
	elif src.get("look_at") is Vector3:
		dst["target"] = src["look_at"]
	if src.has("fov"):
		dst["fov"] = float(src["fov"])


func _resolve_anchor(keys: Array[String], fallback: Vector3) -> Vector3:
	var sources: Array = []
	if build_result.get("anchors") is Dictionary:
		sources.append(build_result["anchors"])
	var graph: Variant = build_result.get("graph", {})
	if graph is Dictionary:
		var g: Dictionary = graph
		for sub in ["anchors", "landmarks", "rooms", "buildings"]:
			if g.get(sub) is Dictionary:
				sources.append(g[sub])
	sources.append(build_result)

	for src in sources:
		var d: Dictionary = src
		for k in keys:
			if d.has(k):
				var v: Variant = d[k]
				if v is Vector3:
					return v
				if v is Dictionary:
					var vd: Dictionary = v
					for pk in ["pos", "center", "origin", "world_pos"]:
						if vd.get(pk) is Vector3:
							return vd[pk]
	return fallback


func _resolve_building_yaw(bldg_key: String, fallback: float) -> float:
	var graph: Variant = build_result.get("graph", {})
	if graph is Dictionary:
		var bldgs: Variant = (graph as Dictionary).get("buildings", {})
		if bldgs is Dictionary and (bldgs as Dictionary).has(bldg_key):
			var bd: Variant = (bldgs as Dictionary)[bldg_key]
			if bd is Dictionary:
				if (bd as Dictionary).has("yaw"):
					return float((bd as Dictionary)["yaw"])
				if (bd as Dictionary).has("yaw_deg"):
					return deg_to_rad(float((bd as Dictionary)["yaw_deg"]))
				if (bd as Dictionary).has("rotation_y"):
					return float((bd as Dictionary)["rotation_y"])
	return fallback


func _resolve_city_center(fallback: Vector3) -> Vector3:
	if build_result.get("city_center") is Vector3:
		return build_result["city_center"]
	if build_result.get("center") is Vector3:
		return build_result["center"]
	var graph: Variant = build_result.get("graph", {})
	if graph is Dictionary and (graph as Dictionary).get("city_center") is Vector3:
		return (graph as Dictionary)["city_center"]
	return fallback


static func _rot_y(v: Vector3, yaw: float) -> Vector3:
	var c := cos(yaw)
	var s := sin(yaw)
	return Vector3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c)


## Toggles Bird's-Eye Cutaway / Exterior Night mode.
## Directly replaces the existing WorldEnvironment's `environment` with deep indigo night (#111927)
## so AcademyLevelBase's default gray background never overrides panoramic or cutaway renders.
func set_birdseye_cutaway_mode(enabled: bool, is_exterior_night: bool = false) -> void:
	# Clean up previous temporary light state before switching or restoring.
	_restore_cutaway_lights()

	var we := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if not enabled:
		for n in build_result.get("cutaway_nodes", []):
			if n is Node3D and is_instance_valid(n):
				(n as Node3D).visible = true
		if we != null and _cutaway_saved_env != null:
			we.environment = _cutaway_saved_env
			_cutaway_saved_env = null
		return

	# Hide roof/cutaway nodes ONLY in architectural cutaway mode; keep exteriors visible in night panorama.
	var hide_cutaways := not is_exterior_night
	for n in build_result.get("cutaway_nodes", []):
		if n is Node3D and is_instance_valid(n):
			(n as Node3D).visible = not hide_cutaways

	# Directly replace the existing WorldEnvironment's `environment` resource with deep indigo (#111927).
	if we == null:
		we = WorldEnvironment.new()
		we.name = "WorldEnvironment"
		add_child(we)
	if _cutaway_saved_env == null:
		_cutaway_saved_env = we.environment
	we.environment = _make_deep_indigo_environment(is_exterior_night)

	var city_center := _resolve_city_center(Vector3.ZERO)
	if is_exterior_night:
		# Subtle cool moonlit directional key + exterior warmth boost for the 120m night panorama.
		var moon := DirectionalLight3D.new()
		moon.name = "ExteriorNightMoonLight"
		moon.light_color = Color("7ea3d8")
		moon.light_energy = 0.72
		moon.shadow_enabled = false
		moon.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
		add_child(moon)
		_cutaway_temp_lights.append(moon)

		var lights_root: Variant = build_result.get("lights_root", null)
		if lights_root is Node:
			for l in (lights_root as Node).find_children("*", "OmniLight3D", true, false):
				var omni := l as OmniLight3D
				_cutaway_saved_lights.append({"node": omni, "e": omni.light_energy, "r": omni.omni_range})
				omni.light_energy *= 1.35
				omni.omni_range *= 1.2
	else:
		# Architectural cutaway: boost interior fixtures & add warm + cyan-pipe reveal lights.
		var lights_root: Variant = build_result.get("lights_root", null)
		if lights_root is Node:
			for l in (lights_root as Node).find_children("*", "OmniLight3D", true, false):
				var omni := l as OmniLight3D
				_cutaway_saved_lights.append({"node": omni, "e": omni.light_energy, "r": omni.omni_range})
				omni.light_energy *= 1.75
				omni.omni_range *= 1.35

		var pend_dict: Variant = build_result.get("pendulum", {})
		if pend_dict is Dictionary:
			var pend_light: Variant = (pend_dict as Dictionary).get("light", null)
			if pend_light is OmniLight3D:
				var po := pend_light as OmniLight3D
				_cutaway_saved_lights.append({"node": po, "e": po.light_energy, "r": po.omni_range})
				po.light_energy = 4.6
				po.omni_range = 26.0

		var boost_specs := [
			{"pos": city_center + Vector3(0.0, 10.0, 0.0), "color": Color("ffbe6b"), "energy": 3.8, "range": 32.0},
			{"pos": city_center + Vector3(-22.0, 7.5, -14.0), "color": Color("ffb35c"), "energy": 3.4, "range": 24.0},
			{"pos": city_center + Vector3(24.0, 7.0, 10.0), "color": Color("ffb35c"), "energy": 3.2, "range": 24.0},
			{"pos": city_center + Vector3(0.0, -4.0, 8.0), "color": Color("28ffd0"), "energy": 4.2, "range": 28.0},
			{"pos": city_center + Vector3(-16.0, -4.0, 14.0), "color": Color("28ffd0"), "energy": 3.8, "range": 24.0},
		]
		for sp in boost_specs:
			var tl := OmniLight3D.new()
			tl.position = sp["pos"]
			tl.light_color = sp["color"]
			tl.light_energy = sp["energy"]
			tl.omni_range = sp["range"]
			tl.omni_attenuation = 1.1
			add_child(tl)
			_cutaway_temp_lights.append(tl)


func _make_deep_indigo_environment(is_exterior_night: bool) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(NIGHT_INDIGO_HEX)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("2a3d5c") if is_exterior_night else Color("2f4363")
	env.ambient_light_energy = 0.42 if is_exterior_night else 0.48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.50 if is_exterior_night else 0.45
	env.glow_bloom = 0.18 if is_exterior_night else 0.15
	return env


func _restore_cutaway_lights() -> void:
	for rec in _cutaway_saved_lights:
		if is_instance_valid(rec["node"]):
			(rec["node"] as OmniLight3D).light_energy = rec["e"]
			(rec["node"] as OmniLight3D).omni_range = rec["r"]
	_cutaway_saved_lights.clear()
	for tl in _cutaway_temp_lights:
		if is_instance_valid(tl):
			tl.queue_free()
	_cutaway_temp_lights.clear()
