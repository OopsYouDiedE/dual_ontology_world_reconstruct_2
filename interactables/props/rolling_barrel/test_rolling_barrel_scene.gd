extends "res://interactables/InteractableTest.gd"
## Playable F6 whitebox arena for RollingBarrelProp:
##   - All 3 variants: empty (14kg), water (45kg), powder (28kg)
##   - High ledge (1.65m) to test 0.90m upright step-stool climbing
##   - Dock ramp (10 deg) & narrow plank lane to test horizontal single-axis barrel riding
##   - Low corridor overhang (0.74m) to verify can_stand_up() clearance protection

const RollingBarrelScript := preload("res://interactables/props/rolling_barrel/RollingBarrel.gd")

@onready var _barrel_empty: RollingBarrelScript = $BarrelEmpty
@onready var _barrel_water: RollingBarrelScript = $BarrelWater
@onready var _barrel_powder: RollingBarrelScript = $BarrelPowder

var _barrels: Array[RollingBarrelScript] = []
var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "Press [E]/[F] to Tip Over or Stand Up a barrel; press [Space] near a HORIZONTAL barrel to mount & roll-ride."


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_rolling_barrel",
		"title": "Rolling Barrel Whitebox Arena",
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


func _on_level_ready() -> void:
	_inventory_hud.reserved_world_keys.assign([KEY_F])
	_barrels = [_barrel_empty, _barrel_water, _barrel_powder]
	for b in _barrels:
		if is_instance_valid(b):
			if not b.state_changed.is_connected(_on_barrel_state_changed):
				b.state_changed.connect(_on_barrel_state_changed.bind(b))
			if not b.volatile_shock.is_connected(_on_barrel_volatile_shock):
				b.volatile_shock.connect(_on_barrel_volatile_shock.bind(b))


	_update_hud()


func _process(delta: float) -> void:
	_hud_refresh_accum += delta
	if _status_panel.visible and _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if _has_active_modal():
		return
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_F:
			_toggle_nearest_barrel()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("tip_barrel::"):
		var id_str := action_id.trim_prefix("tip_barrel::")
		if id_str.is_valid_int():
			var barrel := instance_from_id(int(id_str)) as RollingBarrelScript
			if is_instance_valid(barrel):
				_try_tip_barrel(barrel)
	elif action_id.begins_with("stand_barrel::"):
		var id_str := action_id.trim_prefix("stand_barrel::")
		if id_str.is_valid_int():
			var barrel := instance_from_id(int(id_str)) as RollingBarrelScript
			if is_instance_valid(barrel):
				_try_stand_barrel(barrel)


func _toggle_nearest_barrel() -> void:
	if not is_instance_valid(_player):
		return
	var best: RollingBarrelScript = null
	var best_dist := 2.8
	for b in _barrels:
		if not is_instance_valid(b):
			continue
		var d := _player.global_position.distance_to(b.global_position)
		if d < best_dist:
			best_dist = d
			best = b
	if best == null:
		return
	if best.is_upright():
		_try_tip_barrel(best)
	else:
		_try_stand_barrel(best)


func _try_tip_barrel(barrel: RollingBarrelScript) -> void:
	var push_dir := _get_player_forward()
	if barrel.tip_over(push_dir):
		_last_feedback = "Tipped %s barrel (%.0fkg) HORIZONTAL. Press [Space] to mount & roll-ride!" % [barrel.barrel_variant, barrel.get_effective_weight_kg()]
	else:
		_last_feedback = "Cannot tip %s barrel right now (step off top first)." % barrel.barrel_variant
	_update_hud()


func _try_stand_barrel(barrel: RollingBarrelScript) -> void:
	if barrel.stand_up():
		_last_feedback = "Stood %s barrel UPRIGHT (0.90m step-stool ready)." % barrel.barrel_variant
	else:
		_last_feedback = "Cannot stand %s barrel up here (blocked by ceiling, wall, or player)." % barrel.barrel_variant
	_update_hud()


func _get_player_forward() -> Vector3:
	if is_instance_valid(_player):
		if is_instance_valid(_player.facing):
			var f := -_player.facing.global_transform.basis.z
			f.y = 0.0
			if f.length_squared() > 0.0001:
				return f.normalized()
		return Vector3(-sin(_player.body_yaw), 0.0, -cos(_player.body_yaw)).normalized()
	return Vector3.FORWARD


func _on_barrel_state_changed(new_state: int, _prev_state: int, barrel: RollingBarrelScript) -> void:
	var st_name := "HORIZONTAL" if new_state == int(RollingBarrelScript.BarrelState.HORIZONTAL) else "UPRIGHT"
	_last_feedback = "%s barrel -> %s" % [barrel.barrel_variant.capitalize(), st_name]
	_update_hud()


func _on_barrel_volatile_shock(impact_speed: float, _source: Object, _impact_point: Vector3, barrel: RollingBarrelScript) -> void:
	_last_feedback = "VOLATILE SHOCK on %s barrel! Impact speed: %.2f m/s" % [barrel.barrel_variant, impact_speed]
	_update_hud()


func _format_barrel_tag(b: RollingBarrelScript) -> String:
	if not is_instance_valid(b):
		return "N/A"
	var st := "UP" if b.is_upright() else "ROLL"
	return "%s(%.0fkg:%s)" % [b.barrel_variant, b.get_effective_weight_kg(), st]


func _update_hud() -> void:
	if not is_instance_valid(_status_label):
		return
	var riding_str := "None"
	var riding_speed := 0.0
	var audio_info := ""
	if is_instance_valid(_player) and _player.has_method("get_riding_ball"):
		var rb: RigidBody3D = _player.call("get_riding_ball")
		if is_instance_valid(rb) and rb is RollingBarrelScript:
			var b := rb as RollingBarrelScript
			riding_str = "%s (%.0fkg)" % [b.barrel_variant, b.get_effective_weight_kg()]
			riding_speed = Vector2(b.linear_velocity.x, b.linear_velocity.z).length()
			var tel := b.get_interaction_telemetry()
			var aud: Dictionary = tel.get("audio", {}) as Dictionary
			audio_info = " | Audio: %s %.1fdB" % [str(aud.get("audio_material", "")), float(aud.get("volume_db", -40.0))]

	_status_label.text = (
		"Rolling Barrel Arena — 1900s HK-Chongqing Dock (0.64m x 0.90m)\n"
		+ "Barrels: %s  |  %s  |  %s\n" % [_format_barrel_tag(_barrel_empty), _format_barrel_tag(_barrel_water), _format_barrel_tag(_barrel_powder)]
		+ "Riding: %s (%.2f m/s)%s\n" % [riding_str, riding_speed, audio_info]
		+ "Controls: [WASD] Move/Push/Pedal  [Shift] Sprint  [E / F] Tip Over / Stand Up  [Space] Mount Horizontal Barrel / Jump\n"
		+ "Arena: [East] 1.65m High Ledge (0.90m step-stool)  |  [North-West] Dock Ramp  |  [North] Narrow Plank  |  [South-West] 0.74m Low Ceiling\n"
		+ "Status: %s" % _last_feedback
	)
