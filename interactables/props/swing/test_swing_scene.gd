extends "res://interactables/InteractableTest.gd"
## Playable Godot F6 whitebox test scene controller for SwingProp (test_swing.tscn).
## Pairs with Swing.tscn in the same folder; headless unit tests live in res://tests/interactables/test_swing.gd.

const SwingPropScript := preload("res://interactables/props/swing/Swing.gd")
const BallPropScript := preload("res://interactables/props/ball/Ball.gd")

@onready var _swing: SwingPropScript = $Swing
@onready var _ball40: BallPropScript = $Ball40
@onready var _crate40: RigidBody3D = $Crate40

var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "Walk up to the swing and press [E] to sit, or pick up the 40x40 ball ([E] + hold [RMB]) to throw at it."
var _ball_start_xf: Transform3D = Transform3D.IDENTITY
var _crate_start_xf: Transform3D = Transform3D.IDENTITY


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_swing",
		"title": "Swing Prop Playable Whitebox Test",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func get_swing() -> SwingPropScript:
	return _swing


func _process(delta: float) -> void:
	_hud_refresh_accum += delta
	if _status_panel.visible and _hud_refresh_accum >= 0.06:
		_hud_refresh_accum = 0.0
		_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if _has_active_modal():
		return
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_R:
			_reset_arena()


func _on_level_ready() -> void:

	if is_instance_valid(_ball40):
		_ball_start_xf = _ball40.global_transform
		if _ball40.has_signal("thrown_impacted") and not _ball40.is_connected("thrown_impacted", Callable(self, "_on_ball_thrown_impacted")):
			_ball40.connect("thrown_impacted", Callable(self, "_on_ball_thrown_impacted"))
	if is_instance_valid(_crate40) and _cargo != _crate40:
		_crate_start_xf = _crate40.global_transform
	if is_instance_valid(_swing):
		_swing.auto_read_input = false
		_swing.player_mounted.connect(_on_swing_player_mounted)
		_swing.player_dismounted.connect(_on_swing_player_dismounted)
		_swing.swing_impacted.connect(_on_swing_impacted)
	if is_instance_valid(_player):
		_player.pitch = deg_to_rad(-12.0)
	_update_hud()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("mount_swing::"):
		if _swing.is_mounted():
			_player.dismount_interactive_prop()
		elif not _player.mount_interactive_prop(_swing):
			runtime.toast("请稍候再坐下")
	else:
		_carry_cargo(action_id)


func _on_ball_thrown_impacted(speed: float, collider: Node) -> void:
	var hit_name: String = str(collider.name) if is_instance_valid(collider) else "surface"
	_last_feedback = "Thrown ball hit %s at %.1f m/s." % [hit_name, speed]
	_update_hud()


func _on_swing_player_mounted(_player_node: Node3D) -> void:
	_last_feedback = "Mounted swing! Pump [W]/[S] in rhythm, [Space] at forward apex to launch onto the platform, or [E] to step off."
	_update_hud()


func _on_swing_player_dismounted(_player_node: Node3D, launch_vel: Vector3) -> void:
	_last_feedback = "Dismounted swing (exit speed %.1f m/s)." % launch_vel.length()
	_update_hud()


func _on_swing_impacted(collider: Node, delta_omega: float) -> void:
	var hit_name: String = str(collider.name) if is_instance_valid(collider) else "object"
	_last_feedback = "Swing struck by %s (d_omega=%.2f rad/s)!" % [hit_name, delta_omega]
	_update_hud()


func _reset_arena() -> void:
	if is_instance_valid(_swing):
		if _swing.is_mounted():
			_swing.dismount_gentle()
		_swing.reset_swing()
	if is_instance_valid(_ball40) and _cargo != _ball40:
		_ball40.linear_velocity = Vector3.ZERO
		_ball40.angular_velocity = Vector3.ZERO
		_ball40.global_transform = _ball_start_xf
	if is_instance_valid(_crate40) and _cargo != _crate40:
		_crate40.linear_velocity = Vector3.ZERO
		_crate40.angular_velocity = Vector3.ZERO
		_crate40.global_transform = _crate_start_xf
	_last_feedback = "Reset swing and test props."
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or not is_instance_valid(_swing):
		return
	var telem: Dictionary = _swing.get_interaction_telemetry()
	var angle_deg: float = _swing.get_swing_angle_deg()
	var speed: float = float(telem.get("speed", 0.0))
	var sweet: bool = bool(telem.get("at_launch_sweet_spot", false))
	var state_str: String = "RIDING" if _swing.is_mounted() else ("SLEEP" if _swing.is_swing_sleeping() else "SWINGING")
	var sweet_str: String = " | [APEX SWEET SPOT!]" if sweet else ""
	_status_label.text = (
		"Swing Prop Playable Test (F6)\n"
		+ "State: %s | Angle: %.1f deg | Speed: %.2f m/s%s\n" % [state_str, angle_deg, speed, sweet_str]
		+ "Controls: [E] Mount / Gentle Dismount  [W/S] Pump  [Space] Apex Launch  [Hold RMB] Throw  [LMB] Cancel  [R] Reset\n"
		+ "Status: %s" % _last_feedback
	)
