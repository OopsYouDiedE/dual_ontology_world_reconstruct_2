extends "res://framework/level/AcademyLevelBase.gd"
class_name WhiteboxAcademyLevel
## Shared AcademyLevelBase subclass for modular 10-zone GLB whitebox levels
## (Leyndell Royal Capital & Stormveil Castle).
## Mounts WhiteboxZoneLoader3D + RoguePlayer, registers all Grace warps, shortcut
## interactables (elevators, ladders, wells, waygates) through DualModeInteractionHud,
## and supports F-key fly-inspection + F2 Visual Blueprint Inspector.

const LoaderScript := preload("res://world/structure/WhiteboxZoneLoader3D.gd")
const PlayerScene := preload("res://gameplay/player/RoguePlayer.tscn")

const FLY_SPEED := 32.0

var loader: Node3D
var player: CharacterBody3D
var fly_mode := false
var _shortcut_targets: Dictionary = {}  # action_id -> {"dest": Vector3, "label": String}


## Subclasses override to return:
## { "level_id", "title", "zones_dir", "spec_path", "default_grace_index", "shortcuts": [...] }
func _whitebox_config() -> Dictionary:
	return {}


func define_level_manifest() -> Dictionary:
	var cfg := _whitebox_config()
	var interactables := []
	var triggers := []
	var dialogues := [
		{
			"id": "dlg_wb_arrival",
			"speaker": "",
			"voice_profile": "resident",
			"text_zh": "白盒建筑测绘已就绪：1-9/0（及 F5-F8）传送赐福点，E 使用升降机与长梯捷径，F 切换飞行巡检，F2 打开设计蓝图。",
			"text_en": "Whitebox survey ready: keys 1-9/0 (and F5-F8) warp to Graces, E activates lifts/ladders, F toggles fly inspect, F2 opens blueprint.",
		},
		{
			"id": "dlg_wb_shortcut",
			"speaker": "",
			"voice_profile": "resident",
			"text_zh": "已通过垂直通道抵达另一侧平台。",
			"text_en": "Traversed vertical shortcut to the opposite landing.",
		},
	]

	_shortcut_targets.clear()
	for sc in cfg.get("shortcuts", []):
		var sid := str(sc.get("id", ""))
		var title_zh := str(sc.get("title_zh", sid))
		var title_en := str(sc.get("title_en", title_zh))
		var pos_a: Vector3 = sc.get("a", Vector3.ZERO)
		var pos_b: Vector3 = sc.get("b", Vector3.ZERO)
		var act_ab := "wb_warp:%s:ab" % sid
		var act_ba := "wb_warp:%s:ba" % sid
		_shortcut_targets[act_ab] = {"dest": pos_b, "label": title_en}
		_shortcut_targets[act_ba] = {"dest": pos_a, "label": title_en}

		interactables.append({
			"id": "wb_sc_%s_a" % sid,
			"title": title_zh,
			"title_en": title_en,
			"anchor_world": pos_a + Vector3(0, 1.0, 0),
			"dist_selected": 4.2,
			"dist_activatable": 4.8,
			"dist_potential": 9.0,
			"hotspots": [{
				"id": "wb_hs_%s_a" % sid,
				"part_name": "通道入口",
				"part_name_en": "Shortcut Entry",
				"verb": "使用捷径",
				"verb_en": "Use Shortcut",
				"world_pos": pos_a + Vector3(0, 1.0, 0),
				"action_id": act_ab,
				"dialogue_id": "dlg_wb_shortcut",
			}],
		})
		interactables.append({
			"id": "wb_sc_%s_b" % sid,
			"title": title_zh,
			"title_en": title_en,
			"anchor_world": pos_b + Vector3(0, 1.0, 0),
			"dist_selected": 4.2,
			"dist_activatable": 4.8,
			"dist_potential": 9.0,
			"hotspots": [{
				"id": "wb_hs_%s_b" % sid,
				"part_name": "通道出口",
				"part_name_en": "Shortcut Return",
				"verb": "折返捷径",
				"verb_en": "Return Shortcut",
				"world_pos": pos_b + Vector3(0, 1.0, 0),
				"action_id": act_ba,
				"dialogue_id": "dlg_wb_shortcut",
			}],
		})
		triggers.append({
			"id": "trg_wb_%s" % sid,
			"how": "接近升降机/长梯按 E 交互",
			"source_id": "wb_sc_%s_a" % sid,
			"condition": "玩家位于捷径两端 4.5m 内",
			"dialogue_id": "dlg_wb_shortcut",
			"effect": "在 %s 两端平台间往返" % title_zh,
		})

	return {
		"level_id": str(cfg.get("level_id", "whitebox_level")),
		"title": str(cfg.get("title", "Whitebox Level")),
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_expedition(),
		"objects": [],
		"interactables": interactables,
		"triggers": triggers,
		"dialogues": dialogues,
		"ai_routes": [],
	}


func _on_level_ready() -> void:
	var cfg := _whitebox_config()
	loader = get_node_or_null("WhiteboxZoneLoader3D") as Node3D
	if loader == null:
		loader = LoaderScript.new()
		loader.name = "WhiteboxZoneLoader3D"
		add_child(loader)
	loader.structures_dir = str(cfg.get("structures_dir", ""))
	loader.spec_path = str(cfg.get("spec_path", ""))
	if loader.zones_root == null:
		loader.load_world()

	if find_child("SunLight", true, false) == null and find_child("DirectionalLight3D", true, false) == null:
		var sun := DirectionalLight3D.new()
		sun.name = "SunLight"
		sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
		sun.light_energy = 1.25
		sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 500.0
		add_child(sun)

	player = PlayerScene.instantiate()
	player.name = "Player"
	player.first_person = true
	add_child(player)
	var cam: Camera3D = player.camera()
	if is_instance_valid(cam):
		cam.far = 2000.0
	warp_to_grace(int(cfg.get("default_grace_index", 0)))


func warp_to_grace(idx: int) -> bool:
	if loader == null or idx < 0 or idx >= loader.graces.size():
		return false
	var g: Dictionary = loader.graces[idx]
	var pos: Vector3 = g["pos"] + Vector3(0.0, 0.6, 0.0)
	if is_instance_valid(player):
		player.spawn_at(pos, 0.0, 0.0)
	if is_instance_valid(runtime):
		runtime.toast(str(g.get("label", "")), 2.4)
	return true


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if _shortcut_targets.has(action_id) and is_instance_valid(player):
		var rec: Dictionary = _shortcut_targets[action_id]
		var dest: Vector3 = rec["dest"] + Vector3(0.0, 0.4, 0.0)
		player.spawn_at(dest, NAN, NAN)
		if is_instance_valid(runtime):
			runtime.toast(str(rec.get("label", "")), 2.2)


func get_level_camera() -> Camera3D:
	return player.camera() if is_instance_valid(player) else super.get_level_camera()


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(player):
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		player.orbit_by(event.relative)
	elif event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	elif event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).physical_keycode
		match kc:
			KEY_ESCAPE:
				var m := Input.get_mouse_mode()
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if m == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED)
			KEY_F:
				_set_fly_mode(not fly_mode)
			KEY_1: warp_to_grace(0)
			KEY_2: warp_to_grace(1)
			KEY_3: warp_to_grace(2)
			KEY_4: warp_to_grace(3)
			KEY_5: warp_to_grace(4)
			KEY_6: warp_to_grace(5)
			KEY_7: warp_to_grace(6)
			KEY_8: warp_to_grace(7)
			KEY_9: warp_to_grace(8)
			KEY_0: warp_to_grace(9)
			KEY_F5: warp_to_grace(10)
			KEY_F6: warp_to_grace(11)
			KEY_F7: warp_to_grace(12)
			KEY_F8: warp_to_grace(13)


func _set_fly_mode(enabled: bool) -> void:
	fly_mode = enabled
	if is_instance_valid(player):
		player.set_controls_enabled(not fly_mode)
	if is_instance_valid(runtime):
		runtime.toast("FLY INSPECT" if fly_mode else "WALK (1.8m)", 1.5)


func _process(delta: float) -> void:
	if not fly_mode or not is_instance_valid(player):
		return
	var cam: Camera3D = player.camera()
	if not is_instance_valid(cam):
		return
	var in_dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A): in_dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): in_dir.x += 1.0
	if Input.is_physical_key_pressed(KEY_W): in_dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_S): in_dir.y -= 1.0
	in_dir = in_dir.limit_length(1.0)
	var cam_b: Basis = cam.global_transform.basis
	var move: Vector3 = (cam_b.x * in_dir.x - cam_b.z * in_dir.y)
	var v_up := (1.0 if Input.is_physical_key_pressed(KEY_SPACE) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_CTRL) else 0.0)
	var spd := FLY_SPEED * (2.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	player.global_position += (move + Vector3.UP * v_up) * spd * delta
