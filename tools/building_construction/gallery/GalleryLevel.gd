extends "res://scenes/components/shared/AcademyLevelBase.gd"
## Runtime level of the demo gallery: the gallery is played through the same pipeline as
## every level (AcademyLevelBase → audited manifest, bootstrap_viewport render stage, unified
## HUD / captions / Q wheel, F2 blueprint), so the UI is identical in all four halls.
## It sits under the StructureGallery root (a LevelStructure3D, editable in the editor); its
## manifest adds what levels declare as data: catalog furniture, UI-hall interactables,
## dialogue lines and Hale's AI route. Hall 4's teammate takes his orders from the Q wheel.

const Layout := preload("res://tools/building_construction/gallery/GalleryLayout.gd")
const Teammate := preload("res://tools/building_construction/gallery/GalleryTeammate.gd")
const VEIL := preload("res://scenes/components/rendering/feedback/NightVeil.gdshader")
const UI_HALL := 2
const TEAM_HALL := 3

var visitor: Node3D
var hale: Teammate
var _spoken := 0

static func c(hall: int, row: int, i: int, offset := Vector3.ZERO) -> Vector3:
	return Layout.centre(hall, row, i) + offset

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "structure_gallery",
		"title": "演示长廊 · 关卡搭建 / 渲染器 / 统一界面 / 指挥队友",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("hall"),
		"objects": _objects(),
		"interactables": _interactables(),
		"dialogues": _dialogues(),
		"ai_routes": [{
			"actor_id": "hale",
			"actor_name": "霍铎 (Hale)",
			"role": "partner",
			"waypoints": [
				{"pos": c(TEAM_HALL, 0, 0), "action": "在 4.1 等候命令", "rule_tag": "", "foreshadow_sec": 0.0, "dialogue_id": "gal_hale_ready"},
				{"pos": c(TEAM_HALL, 0, 2, Vector3(-3.0, 0, -0.1)), "action": "听令拉闸：数三下再动手", "rule_tag": "Gate", "foreshadow_sec": 3.2, "dialogue_id": "gal_hale_lever"},
				{"pos": c(TEAM_HALL, 1, 0, Vector3(0, 0, -1.2)), "action": "走近发白的灯芯，准备拧大（需玩家喊停）", "rule_tag": "Rule-04", "is_rule_mistake": true, "foreshadow_sec": 4.0, "dialogue_id": "gal_hale_mistake"},
			],
		}],
	}

func _objects() -> Array:
	var out := [
		# 2.8 furniture refinement: catalog items, presets applied by AcademyFurnitureCatalog.
		{"id": "gal_table", "kind": "glb", "catalog_id": "manor_table_long", "pos": c(1, 1, 2, Vector3(-2.2, 0, -0.5)), "yaw": PI, "scale": 0.8},
		{"id": "gal_chair", "kind": "glb", "catalog_id": "manor_chair", "pos": c(1, 1, 2, Vector3(-2.2, 0, -1.6)), "yaw": 0.0, "scale": 0.8},
		{"id": "gal_candle", "kind": "glb", "catalog_id": "brass_candle_triple", "pos": c(1, 1, 2, Vector3(-2.2, 0.74, -0.5)), "yaw": 0.3, "scale": 0.65},
		{"id": "gal_shelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": c(1, 1, 2, Vector3(1.2, 0, 2.2)), "yaw": PI, "params": {"width": 2.0, "bays": 2, "shelves": 4}},
		{"id": "gal_banker", "kind": "recipe", "catalog_id": "banker_lamp", "pos": c(1, 1, 2, Vector3(-1.6, 0.74, -0.3)), "yaw": PI, "params": {"light_energy": 1.0}},
		# Hall 3 (UI): the objects the interaction exhibits are attached to.
		{"id": "ui_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": c(UI_HALL, 0, 0), "yaw": 0.0, "params": {"width": 1.6}},
		{"id": "ui_cabinet", "kind": "recipe", "catalog_id": "linen_cabinet", "pos": c(UI_HALL, 0, 1), "yaw": 0.0},
		{"id": "ui_bookshelf", "kind": "recipe", "catalog_id": "bookshelf", "pos": c(UI_HALL, 0, 2), "yaw": 0.0, "params": {"width": 2.0, "bays": 2, "shelves": 4}},
		{"id": "ui_voice_desk", "kind": "recipe", "catalog_id": "reception_desk", "pos": c(UI_HALL, 1, 0), "yaw": PI, "params": {"width": 1.6}},
		{"id": "ui_chest", "kind": "glb", "catalog_id": "manor_chest", "pos": c(UI_HALL, 1, 1, Vector3(1.8, 0, 0)), "yaw": PI, "scale": 0.9},
		{"id": "ui_schematic", "kind": "recipe", "catalog_id": "chalkboard", "pos": c(UI_HALL, 1, 2), "yaw": PI},
		# Hall 4: the lamp Hale gets wrong in the wind-up demo.
		{"id": "team_lamp", "kind": "recipe", "catalog_id": "caged_lamp", "pos": c(TEAM_HALL, 1, 0), "yaw": 0.0},
	]
	return out

func _interactables() -> Array:
	return [
		{"id": "ui_states", "title": "三态演示台", "title_en": "Three-state desk", "anchor_world": c(UI_HALL, 0, 0, Vector3(0, 1.15, 0)),
			"hotspots": [{"id": "ui_states_touch", "part_name": "演示台", "part_name_en": "Desk", "verb": "触发", "verb_en": "Activate", "world_pos": c(UI_HALL, 0, 0, Vector3(0, 1.15, 0)), "action_id": "ui_states"}]},
		{"id": "ui_modes", "title": "界面风格柜", "title_en": "Style cabinet", "anchor_world": c(UI_HALL, 0, 1, Vector3(0, 1.5, 0.3)),
			"hotspots": [{"id": "ui_modes_toggle", "part_name": "柜门", "part_name_en": "Door", "verb": "切换界面风格（同 V）", "verb_en": "Switch UI style (V)", "world_pos": c(UI_HALL, 0, 1, Vector3(0, 1.5, 0.3)), "action_id": "ui_toggle_mode"}]},
		{"id": "ui_multi", "title": "多动作书架", "title_en": "Shelf with four actions", "anchor_world": c(UI_HALL, 0, 2, Vector3(0, 1.4, 0.3)),
			"hotspots": [
				{"id": "ui_multi_take", "part_name": "上层", "part_name_en": "Top shelf", "verb": "取书", "verb_en": "Take a book", "world_pos": c(UI_HALL, 0, 2, Vector3(-0.5, 1.8, 0.3)), "action_id": "ui_multi_take"},
				{"id": "ui_multi_read", "part_name": "中层", "part_name_en": "Middle shelf", "verb": "翻阅", "verb_en": "Leaf through", "world_pos": c(UI_HALL, 0, 2, Vector3(0.5, 1.3, 0.3)), "action_id": "ui_multi_read"},
				{"id": "ui_multi_back", "part_name": "下层", "part_name_en": "Bottom shelf", "verb": "放回", "verb_en": "Put back", "world_pos": c(UI_HALL, 0, 2, Vector3(-0.5, 0.7, 0.3)), "action_id": "ui_multi_back"},
				{"id": "ui_multi_note", "part_name": "书脊", "part_name_en": "Spines", "verb": "记下书名", "verb_en": "Note the titles", "world_pos": c(UI_HALL, 0, 2, Vector3(0.5, 0.4, 0.3)), "action_id": "ui_multi_note"},
			]},
		{"id": "ui_voice", "title": "台词与语音台", "title_en": "Voice desk", "anchor_world": c(UI_HALL, 1, 0, Vector3(0, 1.2, 0)),
			"hotspots": [
				{"id": "ui_voice_hale", "part_name": "霍铎", "part_name_en": "Hale", "verb": "听他说", "verb_en": "Hear Hale", "world_pos": c(UI_HALL, 1, 0, Vector3(-0.5, 1.2, 0)), "action_id": "ui_voice", "dialogue_id": "gal_hale_line"},
				{"id": "ui_voice_resident", "part_name": "居民", "part_name_en": "Resident", "verb": "听居民说", "verb_en": "Hear a resident", "world_pos": c(UI_HALL, 1, 0, Vector3(0, 1.2, 0)), "action_id": "ui_voice", "dialogue_id": "gal_resident_line"},
				{"id": "ui_voice_thought", "part_name": "内心", "part_name_en": "Thought", "verb": "内心独白", "verb_en": "Inner thought", "world_pos": c(UI_HALL, 1, 0, Vector3(0.5, 1.2, 0)), "action_id": "ui_voice", "dialogue_id": "gal_thought"},
			]},
		{"id": "ui_lever", "title": "闸杆", "title_en": "Lever", "anchor_world": c(UI_HALL, 1, 1, Vector3(-1.8, 1.0, 0)),
			"hotspots": [{"id": "ui_lever_pull", "part_name": "闸杆", "part_name_en": "Lever", "verb": "拉下", "verb_en": "Pull", "world_pos": c(UI_HALL, 1, 1, Vector3(-1.8, 1.0, 0)), "action_id": "ui_pull_lever"}]},
		{"id": "ui_chest_open", "title": "上锁的木箱", "title_en": "Locked chest", "unlock_when": "gallery_chest_unlocked", "anchor_world": c(UI_HALL, 1, 1, Vector3(1.8, 0.8, 0)),
			"hotspots": [{"id": "ui_chest_lid", "part_name": "箱盖", "part_name_en": "Lid", "verb": "打开", "verb_en": "Open", "world_pos": c(UI_HALL, 1, 1, Vector3(1.8, 0.8, 0)), "action_id": "ui_open_chest", "dialogue_id": "gal_chest_open"}]},
		{"id": "ui_blueprint", "title": "蓝图黑板", "title_en": "Blueprint board", "anchor_world": c(UI_HALL, 1, 2, Vector3(0, 1.5, 0)),
			"hotspots": [{"id": "ui_blueprint_toggle", "part_name": "黑板", "part_name_en": "Board", "verb": "开关蓝图检视（F2）", "verb_en": "Toggle blueprint (F2)", "world_pos": c(UI_HALL, 1, 2, Vector3(0, 1.5, 0)), "action_id": "ui_blueprint"}]},
	]

func _dialogues() -> Array:
	return [
		{"id": "gal_hale_line", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "这是我的声音：台词走屏幕底部字幕，嗓音按角色的配置合成。", "text_en": "This is my voice: lines run as bottom captions, voiced from my profile."},
		{"id": "gal_resident_line", "speaker": "居民", "voice_profile": "resident", "text_zh": "我用的是另一副嗓音。同一套字幕，换一个 voice_profile 就行。", "text_en": "I use another voice. Same captions, a different voice_profile."},
		{"id": "gal_thought", "speaker": "", "voice_profile": "resident", "text_zh": "内心独白没有说话人，只有字幕，不出声。", "text_en": "An inner thought has no speaker: caption only, no voice."},
		{"id": "gal_chest_open", "speaker": "", "voice_profile": "resident", "text_zh": "箱子开了。拉下闸杆之前，这个选项根本不会出现。", "text_en": "The chest opens. Before the lever was pulled this option did not exist."},
		{"id": "gal_hale_ready", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "我在这儿。按 Q 给我下命令。", "text_en": "I'm here. Press Q to give me an order."},
		{"id": "gal_hale_lever", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "我数三下就拉闸。", "text_en": "On three, I pull the lever."},
		{"id": "gal_hale_mistake", "speaker": "霍铎", "voice_profile": "hale", "text_zh": "这灯芯烧得发白……我把它拧大一点看看。", "text_en": "The wick burns white... let me turn it up a little."},
	]

## Triggers live in the gallery structure (the parent), not below this node.
func _merge_structure_triggers() -> void:
	var declared := {}
	var list: Array = level_manifest.get("triggers", [])
	for trg in list:
		declared[str(trg.get("id", ""))] = true
	var root := get_parent()
	if root != null and root.has_method("trigger_manifest"):
		for entry: Dictionary in root.trigger_manifest():
			if not declared.has(entry.id):
				list.append(entry)
				declared[entry.id] = true
	if not list.is_empty():
		level_manifest["triggers"] = list

func _on_level_ready() -> void:
	var root := get_parent()
	visitor = root.get_node_or_null("Visitor")
	runtime.interactions.add_scan_root(root)  # demos and structure-side interactables
	# Screen feedback overlay (2.5): a full-screen NightVeil rect, hidden until a demo shows it.
	var feedback := CanvasLayer.new()
	feedback.name = "FeedbackLayer"
	feedback.layer = 5
	add_child(feedback)
	var veil := ColorRect.new()
	veil.name = "NightVeil"
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var veil_mat := ShaderMaterial.new()
	veil_mat.shader = VEIL
	veil.material = veil_mat
	veil.visible = false
	feedback.add_child(veil)
	hale = Teammate.new()
	hale.name = "Hale"
	hale.level = self
	hale.lever = root.get_node_or_null("Samples/Team_Lever")
	hale.gate = root.get_node_or_null("Movers/Team_Gate")
	hale.hazard_lamp = root.get_node_or_null("Structure/Team_HazardLamp")
	add_child(hale)
	hale.global_position = c(TEAM_HALL, 0, 0, Vector3(-1.5, 0, 1.0))
	hale.rotation.y = 0.0
	if visitor:
		toast("WASD 走动 · E 交互 · V 界面风格 · Q 队友轮盘 · F2 蓝图 · [ ] 换展台 · PgUp/PgDn 换部分", 6.0)

func get_level_camera() -> Camera3D:
	if visitor and visitor.get("camera"):
		return visitor.camera
	return get_viewport().get_camera_3d()

func get_player_position() -> Vector3:
	return visitor.global_position if visitor else Vector3.ZERO

func get_teammate_wheel_options() -> Array:
	var busy := hale != null and hale.telegraph > 0.0
	var opts: Array = []
	if busy:
		opts.append({"id": "hold", "title": "停下！", "hint": "前摇期间喊停，拦住他"})
	elif hale != null and hale.state in [Teammate.State.FOLLOW, Teammate.State.GOTO]:
		opts.append({"id": "hold", "title": "原地等待", "hint": "让霍铎停在这里"})
	else:
		opts.append({"id": "follow", "title": "跟随我", "hint": "霍铎跟在你身后"})
	opts.append_array([
		{"id": "go_here", "title": "去那里", "hint": "走到你看着的地面"},
		{"id": "operate", "title": "拉闸", "hint": "去 4.3 的闸杆，数三下打开闸门"},
		{"id": "mistake", "title": "检查那盏灯", "hint": "4.4：他会犯错，前摇 4 秒内可喊停"},
		{"id": "advise", "title": "听取建议", "hint": "让霍铎讲讲你面前的展台"},
		{"id": "toggle_blueprint", "title": "开关蓝图 [F2]", "hint": "查看本关物体、交互、台词与 AI 路线"},
	])
	return opts

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	match action_id:
		"gallery_demo_step":
			var it: Node = ctx.get("node")
			if it and it.get_parent() and it.get_parent().has_method("step"):
				it.get_parent().step()
		"ui_states":
			toast("触发了：只有进入 2.85 m 的「选中」圈并对准它，E 才会生效。")
		"ui_toggle_mode":
			runtime.toggle_ui_mode()
			toast("界面风格已切换（V 键同效）：%s" % ("C+ 聚合" if runtime.interaction_snapshot().get("mode", "") == "cplus" else "Detroit 分布"))
		"ui_multi_take", "ui_multi_read", "ui_multi_back", "ui_multi_note":
			toast("选中了「%s」：C+ 风格用 1–4 或滚轮挑动作，Detroit 风格每个热点各自标在物体上。" % {"ui_multi_take": "取书", "ui_multi_read": "翻阅", "ui_multi_back": "放回", "ui_multi_note": "记下书名"}[action_id])
		"ui_pull_lever":
			var lever := get_parent().get_node_or_null("Samples/UI_Lever")
			if lever:
				lever.variant = 1
			unlocked_flags["gallery_chest_unlocked"] = true
			toast("闸杆拉下：flag「gallery_chest_unlocked」置位，木箱的「打开」出现了。")
		"ui_open_chest":
			toast("解锁条件（unlock_when）满足后才显示的热点。")
		"ui_blueprint":
			set_blueprint_inspector_visible(not _inspector_visible)
		"wheel_follow", "wheel_hold", "wheel_operate", "wheel_mistake":
			if hale:
				hale.order(action_id.trim_prefix("wheel_"))
		"wheel_go_here":
			if hale:
				hale.order("go_here", aim_point())
		"wheel_advise":
			advise()

## Floor point at the centre of the view (or 6 m ahead when looking up).
func aim_point() -> Vector3:
	var cam := get_level_camera()
	if cam == null:
		return get_player_position()
	var origin := cam.global_position
	var dir := -cam.global_transform.basis.z
	if dir.y < -0.05:
		var t := -origin.y / dir.y
		if t < 25.0:
			return origin + dir * t
	return get_player_position() + Vector3(dir.x, 0, dir.z).normalized() * 6.0

## Hale explains the exhibit in front of the visitor (first sentence of its plaque).
func advise() -> void:
	var plaque: Node = visitor.call("nearest_plaque") if visitor and visitor.has_method("nearest_plaque") else null
	if plaque == null:
		hale_say("这里没有展台。往前走走，再问我。")
		return
	var first := str(plaque.body).split("\n")[0]
	hale_say("%s「%s」：%s" % [plaque.number, plaque.title, first])

func hale_say(text: String) -> void:
	_spoken += 1
	runtime.say("gal_hale_live_%d" % _spoken, "霍铎", text, "hale")

func toast(text: String, duration := 3.2) -> void:
	if runtime:
		runtime.toast(text, duration)
