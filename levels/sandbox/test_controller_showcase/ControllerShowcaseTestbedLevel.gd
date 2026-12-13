extends AcademyLevelBase
class_name ControllerShowcaseTestbedLevel
## Interactive 3D Controller & IK Showcase Gym (`levels/sandbox/test_controller_showcase/test_controller_showcase.tscn`).
## Binds to editor-editable LevelStructure3D + SmartFloorZone3D + SmartWall3D + AcademyInteractable
## nodes authored in `controller_showcase_testbed.tscn` (built by `build_controller_showcase_testbed.gd`).

var root: Node3D
var player: ShoulderPlayer3D
var lantern_prop: Node3D
var _lantern_home: Vector3 = Vector3(-5.2, 1.05, -4.0)
var _lantern_home_parent: Node3D
const PlayerInterface := preload("res://framework/ui/player/PlayerInterface.gd")
var _interface: PlayerInterface
var _hud_panel: PanelContainer
var _hud_label: Label
var _stage_banner: Label
var _lantern_carried := false


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "controller_showcase_testbed",
		"title": "3D Controller & IK Showcase Gym",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": true,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()


func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO


func get_level_player() -> Node3D:
	return player


func _on_level_ready() -> void:
	_setup.call_deferred()


func _setup() -> void:
	root = content_root() as Node3D
	if not is_instance_valid(root):
		return
	player = root.get_node_or_null("Player") as ShoulderPlayer3D
	lantern_prop = root.get_node_or_null("InteractiveStations/DemoLantern") as Node3D
	if is_instance_valid(lantern_prop):
		_lantern_home = lantern_prop.position
		_lantern_home_parent = lantern_prop.get_parent() as Node3D

	_build_telemetry_hud()
	WhiteboxRender.apply_to_scene(root)
	if is_instance_valid(runtime) and is_instance_valid(runtime.interactions):
		runtime.interactions.add_scan_root(root)
		runtime.refresh_interactions()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if not is_instance_valid(player):
		return
	match action_id:
		"station_lantern":
			_toggle_demo_lantern()
		"station_interact":
			player.trigger_controller_action(&"interact")
		"station_pickup":
			player.trigger_controller_action(&"pickup")
		"station_chest":
			player.trigger_controller_action(&"chest_open")
		"station_push":
			player.trigger_controller_action(&"push")
		"station_repair":
			player.trigger_controller_action(&"repair")
		"station_sit":
			player.trigger_controller_action(&"sit")
		"station_talk":
			player.trigger_controller_action(&"talk")


func _toggle_demo_lantern() -> void:
	if not is_instance_valid(player) or not is_instance_valid(lantern_prop):
		return
	if not _lantern_carried:
		_lantern_carried = true
		player.hold_lantern(lantern_prop, Transform3D.IDENTITY)
	else:
		_lantern_carried = false
		player.held_lantern = null
		var target_parent: Node3D = _lantern_home_parent if is_instance_valid(_lantern_home_parent) else root
		lantern_prop.reparent(target_parent, false)
		lantern_prop.position = _lantern_home
		lantern_prop.rotation = Vector3.ZERO


func _build_telemetry_hud() -> void:
	if not is_instance_valid(player):
		return
	_interface = PlayerInterface.new()
	_interface.bind(self, player, ["人物控制", "WASD  移动     Shift  冲刺     C  下蹲     空格  跳跃"])
	_interface.attach(ui_layer)
	_hud_panel = _interface.hud.panel
	_hud_label = _interface.hud.details
	_interface.bag.reserved_world_keys.assign([KEY_1, KEY_2, KEY_3])

	_stage_banner = Label.new()
	_stage_banner.name = "ShowcaseStageBanner"
	_stage_banner.position = Vector2(220, 668)
	_stage_banner.add_theme_font_size_override("font_size", 20)
	_stage_banner.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	_stage_banner.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.10, 0.9))
	_stage_banner.add_theme_constant_override("outline_size", 4)
	_stage_banner.text = ""
	ui_layer.add_child(_stage_banner)


func set_showcase_banner(text: String) -> void:
	if is_instance_valid(_stage_banner):
		_stage_banner.text = text


func _process(_delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(_hud_label):
		return
	var anim := player.visual.get_meta("character_animator", null) as CharacterAnimator if is_instance_valid(player.visual) else null
	var clip := str(anim.current_clip()) if anim != null else "none"
	var foot_ik := anim.is_feature_enabled(&"foot_ik") if anim != null else false
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_hud_label.text = (
		"人物动作与足部 IK\n"
		+ "动作  %s    速度  %.2f m/s    着地  %s    足部 IK  %s\n"
		+ "WASD 移动 · Shift 冲刺 · Alt 慢步 · C/Ctrl 蹲/滑铲 · Space 跳/攀爬 · Z 翻滚 · G 攀爬 · E 交互 · 1-9 全动作"
	) % [clip, speed, "ON" if player.is_on_floor() else "AIR", "ON" if foot_ik else "OFF"]
