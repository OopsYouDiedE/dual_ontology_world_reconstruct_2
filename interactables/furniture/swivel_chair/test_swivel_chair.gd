extends AcademyLevelBase
## Interactive whitebox arena + automated verification suite for SwivelChairProp.
## Covers all Round 1 mechanics:
##   1. Sit & Scoot (`sit_and_scoot`): [E] to sit, WASD foot-scoot, mouse/LMB/RMB/Q/E seat spin,
##      [Space] dismount, automatic downhill slope acceleration.
##   2. Push & Corridor Glide: `&"pushable"` profile, long-distance corridor roll into far-end
##      pressure plate, proportional caster wheel rotation & procedural rolling audio.
##   3. Carry & 0.48m Step-Stool: two-handed carry (`is_carryable()`, `make_inventory_item()`,
##      `set_carried_state()`), drop onto floor to stand on the 0.48m flat seat top.

const SwivelChairScript := preload("res://interactables/furniture/swivel_chair/SwivelChair.gd")
const SLOT_INVENTORY_SCRIPT := preload("res://framework/inventory/SlotInventory.gd")
const INVENTORY_HUD_SCRIPT := preload("res://framework/inventory/InventoryHud.gd")
const ITEM_DATA_SCRIPT := preload("res://framework/inventory/InventoryItemData.gd")

var _chair: SwivelChairScript = null
var _player: Node3D = null
var _inventory: Node = null
var _inventory_hud: CanvasLayer = null
var _status_label: Label = null
var _pressure_plate: Area3D = null
var _pressure_plate_mesh: MeshInstance3D = null

var _carried_chair: SwivelChairScript = null
var _seated_chair: SwivelChairScript = null
var _pressure_plate_triggered: bool = false
var _last_audio_speed: float = 0.0
var _last_audio_db: float = -80.0
var _impact_count: int = 0
var _mouse_spin_accum: float = 0.0
var _hud_refresh_accum: float = 0.0
var _last_feedback: String = "[E] Sit/Dismount | [WASD] Scoot | [Q/C] Spin | [R/F] Height | [P] Shove | [F8] Auto-Verify"


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_swivel_chair",
		"title": "Swivel Chair Sit-Scoot, Push-Glide & Step-Stool Test",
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


func _configure_level_options() -> void:
	set_meta("disable_whitebox_studio_lights", true)


func get_chair() -> SwivelChairScript:
	return _chair


func get_level_player() -> Node3D:
	return _player


func get_player_position() -> Vector3:
	return _player.global_position if is_instance_valid(_player) else Vector3.ZERO


func get_level_camera() -> Camera3D:
	if is_instance_valid(_player) and _player.get("camera") is Camera3D:
		return _player.get("camera") as Camera3D
	return super.get_level_camera()


func is_pressure_plate_triggered() -> bool:
	return _pressure_plate_triggered


func _on_level_ready() -> void:
	_player = get_node_or_null("Player") as Node3D
	_chair = get_node_or_null("SwivelChair") as SwivelChairScript
	_build_test_arena()
	if _chair == null:
		_chair = SwivelChairScript.new()
		_chair.name = "SwivelChair"
		_chair.position = Vector3(0.0, 0.02, -1.6)
		add_child(_chair)

	if not _chair.rolling_audio_updated.is_connected(_on_chair_rolling_audio):
		_chair.rolling_audio_updated.connect(_on_chair_rolling_audio)
	if not _chair.impact_detected.is_connected(_on_chair_impact):
		_chair.impact_detected.connect(_on_chair_impact)

	_mount_inventory_hud()
	_build_status_overlay()
	_update_hud()


func _physics_process(delta: float) -> void:
	if is_instance_valid(_seated_chair) and _seated_chair.is_occupied():
		_drive_seated_chair(delta)


func _process(delta: float) -> void:
	_hud_refresh_accum += delta
	if _hud_refresh_accum >= 0.08:
		_hud_refresh_accum = 0.0
		_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_seated_chair) and _seated_chair.is_occupied():
		if event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			_mouse_spin_accum += -mm.relative.x * 0.035
		elif event is InputEventKey:
			var ke := event as InputEventKey
			if ke.pressed and not ke.echo:
				var code := ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
				if code == KEY_R or code == KEY_EQUAL or code == KEY_KP_ADD:
					var nh := _seated_chair.adjust_seat_height(0.02)
					_last_feedback = "Raised seat while seated -> %.2fm (no dismount)" % nh
					_update_hud()
					get_viewport().set_input_as_handled()
					return
				elif code == KEY_F or code == KEY_MINUS or code == KEY_KP_SUBTRACT:
					var nh := _seated_chair.adjust_seat_height(-0.02)
					_last_feedback = "Lowered seat while seated -> %.2fm (no dismount)" % nh
					_update_hud()
					get_viewport().set_input_as_handled()
					return
				elif code == KEY_SPACE or code == KEY_ESCAPE or code == KEY_E:
					var height_held := Input.is_key_pressed(KEY_R) or Input.is_key_pressed(KEY_F)
					var spin_held := Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_C) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
					if _seated_chair.can_dismount_now(height_held, spin_held):
						exit_seated_chair()
					get_viewport().set_input_as_handled()
					return
		return

	if event is InputEventKey:
		var ke0 := event as InputEventKey
		if ke0.pressed and not ke0.echo:
			var code0 := ke0.physical_keycode if ke0.physical_keycode != KEY_NONE else ke0.keycode
			if code0 == KEY_P and is_instance_valid(_chair):
				_chair.apply_push_impulse(Vector3(0.0, 0.0, -1.0), 4.2)
				_last_feedback = "Shoved chair down corridor toward far pressure plate!"
				_update_hud()
				get_viewport().set_input_as_handled()
			elif code0 == KEY_R or code0 == KEY_EQUAL or code0 == KEY_KP_ADD:
				if is_instance_valid(_chair):
					var nh := _chair.adjust_seat_height(0.02)
					_last_feedback = "Raised threaded screw -> seat height %.2fm" % nh
					_update_hud()
					get_viewport().set_input_as_handled()
			elif code0 == KEY_F or code0 == KEY_MINUS or code0 == KEY_KP_SUBTRACT:
				if is_instance_valid(_chair):
					var nh := _chair.adjust_seat_height(-0.02)
					_last_feedback = "Lowered threaded screw -> seat height %.2fm" % nh
					_update_hud()
					get_viewport().set_input_as_handled()
			elif code0 == KEY_F8:
				var report := run_automated_verification()
				_last_feedback = "Auto-Verify: %d/%d passed (%s)" % [
					int(report["passed"]),
					int(report["total"]),
					"PASS" if bool(report["all_passed"]) else "FAIL",
				]
				_update_hud()
				get_viewport().set_input_as_handled()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	if action_id.begins_with("sit_swivel_chair::"):
		var id_str := action_id.trim_prefix("sit_swivel_chair::")
		if id_str.is_valid_int():
			var chair := instance_from_id(int(id_str)) as SwivelChairScript
			if is_instance_valid(chair):
				try_sit_chair(chair)
		return
	if action_id.begins_with("carry_swivel_chair::"):
		var id_str := action_id.trim_prefix("carry_swivel_chair::")
		if id_str.is_valid_int():
			var chair := instance_from_id(int(id_str)) as SwivelChairScript
			if is_instance_valid(chair):
				try_carry_chair(chair)


# ── Sit & Scoot Control Loop ─────────────────────────────────────────────────

func try_sit_chair(chair: SwivelChairScript) -> Dictionary:
	if not is_instance_valid(chair):
		return {"ok": false, "reason": "invalid_chair"}
	if not chair.can_sit():
		return {"ok": false, "reason": "cannot_sit"}
	var rider: Node3D = _player if is_instance_valid(_player) else self
	if not chair.enter_sit_and_scoot(rider):
		return {"ok": false, "reason": "enter_failed"}
	_seated_chair = chair
	_mouse_spin_accum = 0.0
	if is_instance_valid(_player):
		if _player.has_method("set_physics_process"):
			_player.set_physics_process(false)
		var seat_xf := chair.get_seat_world_transform()
		_player.global_position = seat_xf.origin
	_last_feedback = "Seated! [WASD] Scoot | [Q/C / Mouse / LMB / RMB] Spin | [R/F] Height | [Space/E] Dismount"
	_update_hud()
	return {"ok": true, "chair": chair}


func exit_seated_chair() -> Dictionary:
	if not is_instance_valid(_seated_chair):
		return {"ok": false, "reason": "not_seated"}
	var dismount_pos := _seated_chair.exit_sit_and_scoot()
	_seated_chair = null
	_mouse_spin_accum = 0.0
	if is_instance_valid(_player):
		_player.global_position = dismount_pos
		if _player.has_method("set_physics_process"):
			_player.set_physics_process(true)
	_last_feedback = "Dismounted swivel chair cleanly."
	_update_hud()
	return {"ok": true, "dismount_pos": dismount_pos}


func _drive_seated_chair(delta: float) -> void:
	var wish_local := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		wish_local.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		wish_local.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		wish_local.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		wish_local.x += 1.0

	var seat_xf := _seated_chair.get_seat_world_transform()
	var fwd := -seat_xf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var right := seat_xf.basis.x
	right.y = 0.0
	right = right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
	var wish_world := right * wish_local.x - fwd * wish_local.z

	var spin_input := 0.0
	if Input.is_key_pressed(KEY_Q) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		spin_input += 1.0
	if Input.is_key_pressed(KEY_C) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		spin_input -= 1.0
	if absf(_mouse_spin_accum) > 0.001:
		_seated_chair.apply_seat_spin_impulse(_mouse_spin_accum)
		_mouse_spin_accum = 0.0

	var sprinting := Input.is_key_pressed(KEY_SHIFT)
	_seated_chair.apply_sit_scoot_input(wish_world, spin_input, sprinting, delta)

	if is_instance_valid(_player):
		var updated_xf := _seated_chair.get_seat_world_transform()
		_player.global_position = updated_xf.origin


# ── Carry & Step-Stool Flow ──────────────────────────────────────────────────

func try_carry_chair(chair: SwivelChairScript) -> Dictionary:
	if not is_instance_valid(chair):
		return {"ok": false, "reason": "invalid_chair"}
	if not chair.is_carryable():
		return {"ok": false, "reason": "not_carryable"}
	if is_instance_valid(_carried_chair) or chair.is_carried():
		return {"ok": false, "reason": "already_carrying"}
	if _inventory == null:
		return {"ok": false, "reason": "no_inventory"}

	var item: Dictionary = chair.make_inventory_item()
	var uid := str(_inventory.call("add_item_to_container", SLOT_INVENTORY_SCRIPT.SLOT_RIGHT_HAND, item))
	if uid.is_empty():
		_last_feedback = "Hands busy! Empty both hands before carrying swivel chair."
		_update_hud()
		return {"ok": false, "reason": "hands_busy"}

	chair.set_carried_state(true)
	if is_instance_valid(_player) and _player.has_method("hold_two_handed"):
		_player.call("hold_two_handed", chair)
	_carried_chair = chair
	_last_feedback = "Carrying swivel chair two-handed. Press [Q] to place as 0.48m step-stool."
	_update_hud()
	return {"ok": true, "uid": uid}


func _on_items_dropped_to_world(items: Array[Dictionary]) -> void:
	for item in items:
		if not is_instance_valid(_carried_chair):
			continue
		if int(item.get("prop_instance_id", -1)) == _carried_chair.get_instance_id() or str(item.get("grip_mode", "")) == "two_handed":
			_drop_carried_chair_to_world()
			return


func _drop_carried_chair_to_world() -> void:
	if not is_instance_valid(_carried_chair):
		return
	var chair := _carried_chair
	_carried_chair = null
	if is_instance_valid(_player) and _player.has_method("release_two_handed"):
		_player.call("release_two_handed")
	if chair.get_parent() != self:
		chair.reparent(self, true)
	if is_instance_valid(_player) and _player.has_method("compute_drop_transform"):
		var half_h := chair.get_half_height()
		var drop_xf: Transform3D = _player.call("compute_drop_transform", 0.90, half_h)
		drop_xf.origin.y = maxf(0.01, drop_xf.origin.y - half_h)
		chair.global_transform = drop_xf
	chair.set_carried_state(false)
	_last_feedback = "Placed swivel chair on floor (0.48m step-stool ready!)."
	_update_hud()


# ── Automated Verification Suite (All Round 1 Criteria) ──────────────────────

func run_automated_verification() -> Dictionary:
	var results: Dictionary = {}
	var probe := SwivelChairScript.new()
	probe.name = "VerifyProbeChair"
	probe.enable_procedural_audio = false
	add_child(probe)

	# 1. Group membership & upright anti-tipping physics
	results["group_pushable"] = probe.is_in_group(&"pushable")
	results["upright_locks"] = (
		probe.axis_lock_angular_x
		and probe.axis_lock_angular_z
		and not probe.axis_lock_angular_y
		and probe.physics_material_override != null
		and probe.physics_material_override.friction <= 0.08
	)

	# 2. Procedural geometry, 5 casters, _seat_pivot, whitebox_preserve meta
	var seat_pivot := probe.get_seat_pivot()
	var casters := probe.get_caster_wheel_nodes()
	var all_preserved := true
	var visual_root := probe.get_node_or_null("ChairVisuals")
	if visual_root != null:
		all_preserved = _check_whitebox_preserve_recursive(visual_root)
	else:
		all_preserved = false
	results["geometry_and_meta"] = (
		is_instance_valid(seat_pivot)
		and casters.size() == 5
		and all_preserved
	)

	# 3. Collider alignment: bottom at y=0.000, flat seat top at y=0.480
	var base_cs := probe.get_node_or_null("BaseCollision") as CollisionShape3D
	var seat_cs := probe.get_node_or_null("SeatCollision") as CollisionShape3D
	var back_cs := probe.get_node_or_null("BackrestCollision") as CollisionShape3D
	var base_bottom := -1.0
	var seat_top := -1.0
	if base_cs != null and base_cs.shape is CylinderShape3D:
		base_bottom = base_cs.position.y - (base_cs.shape as CylinderShape3D).height * 0.5
	if seat_cs != null and seat_cs.shape is CylinderShape3D:
		seat_top = seat_cs.position.y + (seat_cs.shape as CylinderShape3D).height * 0.5
	results["collider_alignment"] = (
		absf(base_bottom - 0.0) <= 0.002
		and absf(seat_top - 0.48) <= 0.002
		and is_instance_valid(back_cs)
		and absf(probe.get_step_stool_height() - 0.48) <= 0.001
	)

	# 4. Push profile & long-glide parameters
	var push_prof := probe.get_push_profile()
	results["push_profile"] = (
		float(push_prof.get("max_push_speed", 0.0)) >= 2.5
		and bool(push_prof.get("rollable", false))
		and absf(float(push_prof.get("push_mass", 0.0)) - SwivelChairScript.CHAIR_MASS) <= 0.01
	)

	# 5. Push impulse + caster rotation proportional to travel speed
	probe.linear_velocity = Vector3(0.0, 0.0, -2.2)
	var angle_before := probe.get_caster_wheel_angle()
	probe._update_caster_visuals(0.1)
	var expected_delta := (2.2 * 0.1) / SwivelChairScript.CASTER_RADIUS
	var actual_delta := absf(wrapf(probe.get_caster_wheel_angle() - angle_before, -PI, PI))
	results["caster_wheel_rotation"] = actual_delta > 0.1 and absf(actual_delta - absf(wrapf(expected_delta, -PI, PI))) <= 0.05

	# 6. Sit & Scoot + inertial seat spin + backrest collision suppression + Space dismount
	var dummy_rider := Node3D.new()
	add_child(dummy_rider)
	var sat_ok := probe.enter_sit_and_scoot(dummy_rider)
	var back_disabled_while_sitting := back_cs.disabled if back_cs != null else false
	probe.linear_velocity = Vector3.ZERO
	probe._is_grounded = true
	for _sc in range(4):
		probe.apply_sit_scoot_input(Vector3(0.0, 0.0, -1.0), 1.0, false, 0.05)
	var scooted_speed := Vector2(probe.linear_velocity.x, probe.linear_velocity.z).length()
	var spin_vel := absf(probe.get_seat_angular_velocity())
	var yaw_before := probe.get_seat_yaw()
	probe._step_seat_spin(0.25)
	var yaw_changed := absf(wrapf(probe.get_seat_yaw() - yaw_before, -PI, PI)) > 0.05
	var dismount_pos := probe.exit_sit_and_scoot()
	var back_restored := (not back_cs.disabled) if back_cs != null else false
	results["sit_and_scoot"] = (
		sat_ok
		and back_disabled_while_sitting
		and scooted_speed > 0.8
		and spin_vel > 1.0
		and yaw_changed
		and not probe.is_occupied()
		and back_restored
		and dismount_pos.distance_to(probe.global_position) >= 0.4
	)

	# 7. Downhill slope auto-acceleration
	probe.linear_velocity = Vector3.ZERO
	probe._is_grounded = true
	probe._last_floor_normal = Vector3(0.0, cos(deg_to_rad(14.0)), -sin(deg_to_rad(14.0))).normalized()
	probe._slope_accel_active = true
	probe._apply_slope_glide(0.5)
	results["slope_auto_accel"] = probe.linear_velocity.z < -0.5

	# 8. Two-handed carry + inventory item + step-stool drop state restoration
	var inv_item := probe.make_inventory_item()
	probe.set_carried_state(true)
	var carried_ok := probe.is_carried() and probe.freeze and probe.collision_layer == 0 and probe.collision_mask == 0
	probe.set_carried_state(false)
	var dropped_ok := (not probe.is_carried()) and (not probe.freeze) and probe.collision_layer == 4 and probe.collision_mask == 5
	results["carry_and_step_stool"] = (
		probe.is_carryable()
		and str(inv_item.get("grip_mode", "")) == "two_handed"
		and bool(inv_item.get("requires_both_hands_empty", false))
		and absf(float(inv_item.get("step_stool_height", 0.0)) - 0.48) <= 0.001
		and carried_ok
		and dropped_ok
	)

	# 9. Threaded screw height adjustment (0.44m-0.54m) & visual/collider sync (zero Z-fighting)
	var h_high := probe.adjust_seat_height(0.05) # 0.48 -> 0.53
	for _s in range(25):
		probe._step_tactile_feedback(0.03)
	var high_seat_top := seat_cs.position.y + (seat_cs.shape as CylinderShape3D).height * 0.5
	var high_pivot_y := seat_pivot.position.y
	var spindle_mesh := probe.get_spindle_mesh()
	var high_spindle_top := (
		spindle_mesh.position.y + (spindle_mesh.mesh as CylinderMesh).height * 0.5
		if spindle_mesh != null and spindle_mesh.mesh is CylinderMesh else -1.0
	)
	var h_max := probe.adjust_seat_height(0.10) # clamp -> 0.54
	var max_seat_top := seat_cs.position.y + (seat_cs.shape as CylinderShape3D).height * 0.5
	var h_min := probe.set_seat_height(0.30) # clamp -> 0.44
	for _s2 in range(25):
		probe._step_tactile_feedback(0.03)
	var min_seat_top := seat_cs.position.y + (seat_cs.shape as CylinderShape3D).height * 0.5
	var min_pivot_y := seat_pivot.position.y
	var min_back_y := back_cs.position.y
	var h_reset := probe.set_seat_height(0.48)
	results["height_adjust_and_collider_sync"] = (
		absf(h_high - 0.53) <= 0.001
		and absf(high_seat_top - 0.53) <= 0.002
		and absf(high_pivot_y - (0.53 - SwivelChairScript.SEAT_TOP_OFFSET_FROM_PIVOT)) <= 0.002
		and absf(high_spindle_top - high_pivot_y) <= 0.002
		and absf(h_max - 0.54) <= 0.001
		and absf(max_seat_top - 0.54) <= 0.002
		and absf(h_min - 0.44) <= 0.001
		and absf(min_seat_top - 0.44) <= 0.002
		and absf(min_back_y - (min_pivot_y + 0.238)) <= 0.002
		and absf(h_reset - 0.48) <= 0.001
	)

	# 10. Non-throwable contract + high-speed wood/brass wall impact audio telemetry
	var telemetry_received: Array[Dictionary] = []
	probe.impact_audio_telemetry.connect(func(t: Dictionary) -> void: telemetry_received.append(t))
	var impact_data := probe.record_impact_telemetry(3.1, dummy_rider)
	var audio_tel := probe.get_audio_telemetry()
	results["throwable_and_impact_telemetry"] = (
		not probe.is_throwable()
		and not bool(inv_item.get("throwable", true))
		and telemetry_received.size() == 1
		and str(impact_data.get("severity", "")) == "high"
		and float(impact_data.get("wood_creak_db", -80.0)) > -15.0
		and float(impact_data.get("brass_ring_db", -80.0)) > -20.0
		and float(impact_data.get("brass_ring_hz", 0.0)) >= 620.0
		and audio_tel.has("last_impact")
	)

	# 11. Round 3: orphaned rider recovery + carry/height cross-sync + safe dismount
	var temp_rider := Node3D.new()
	add_child(temp_rider)
	var sat_temp := probe.enter_sit_and_scoot(temp_rider)
	remove_child(temp_rider) # simulate rider removed from tree mid-ride
	probe._physics_process(0.016)
	var orphan_recovered := sat_temp and (not probe.is_occupied()) and (not back_cs.disabled)
	temp_rider.queue_free()
	probe.set_carried_state(true)
	probe.set_seat_height(0.52)
	probe.set_carried_state(false)
	var cross_sync_top := seat_cs.position.y + (seat_cs.shape as CylinderShape3D).height * 0.5
	var safe_dm := probe.compute_safe_dismount_position(Vector3(0.62, 0.0, 0.0))
	probe.set_seat_height(0.48)
	results["lifecycle_and_safe_dismount"] = (
		orphan_recovered
		and absf(cross_sync_top - 0.52) <= 0.002
		and is_finite(safe_dm.x)
		and is_finite(safe_dm.z)
	)

	# 12. Round 4: low-speed caster anti-jitter + fishtail turn spin + step-stool brake
	probe.linear_velocity = Vector3(0.0, 0.0, -1.5)
	probe._update_caster_visuals(0.1)
	var heading_fast := probe.get_caster_swivel_yaw()
	probe.linear_velocity = Vector3(0.0, 0.0, 0.08) # sub-threshold reverse micro-bounce
	probe._update_caster_visuals(0.1)
	var heading_low := probe.get_caster_swivel_yaw()
	var anti_jitter_ok := absf(wrapf(heading_low - heading_fast, -PI, PI)) < 0.001

	probe.enter_sit_and_scoot(dummy_rider)
	probe._seat_angular_vel = 0.0
	probe._is_grounded = true
	probe.linear_velocity = Vector3(0.0, 0.0, -3.0)
	for _ft in range(3):
		probe.apply_sit_scoot_input(Vector3(1.0, 0.0, 0.0), 0.0, false, 0.05) # sharp right turn
	var fishtail_spin_ok := absf(probe.get_seat_angular_velocity()) > 0.15
	probe.exit_sit_and_scoot()

	probe.set_step_stool_braked_override(true)
	var braked_ok := probe.is_step_stool_braked() and probe.physics_material_override.friction >= 0.85 and probe.linear_damp >= 8.0
	probe.set_step_stool_braked_override(false)
	var unbraked_ok := (not probe.is_step_stool_braked()) and probe.physics_material_override.friction <= 0.08 and probe.linear_damp <= 1.0
	results["caster_fishtail_and_step_brake"] = anti_jitter_ok and fishtail_spin_ok and braked_ok and unbraked_ok

	# 13. Round 6: Cross-prop protocol (prop kind, weight, handcart, thrown impact, rider hooks)
	var kind_ok := probe.get_prop_kind() == &"swivel_chair"
	var weight_empty := probe.get_effective_weight_kg()
	var loadable_empty := probe.is_handcart_loadable()
	var deck_ext := probe.get_deck_footprint_extents()
	probe.linear_velocity = Vector3.ZERO
	probe._seat_angular_vel = 0.0
	var impact_pt := probe.global_position + Vector3(0.20, 0.45, 0.0)
	probe.on_thrown_prop_impact(dummy_rider, dummy_rider, Vector3(0.0, 0.0, -5.0), impact_pt, 3.0)
	var thrown_spin_ok := absf(probe.get_seat_angular_velocity()) >= 1.4
	probe.enter_sit_and_scoot(dummy_rider)
	var weight_occupied := probe.get_effective_weight_kg()
	var loadable_occupied := probe.is_handcart_loadable()
	probe._mount_grace_timer = 0.0
	probe._is_grounded = true
	probe.linear_velocity = Vector3.ZERO
	probe.apply_rider_input(Vector2(0.0, -1.0), false, true, 0.2)
	var rider_scoot_ok := Vector2(probe.linear_velocity.x, probe.linear_velocity.z).length() > 0.5
	var dm_via_hook := probe.request_rider_dismount(dummy_rider)
	results["cross_prop_protocol_and_thrown_impact"] = (
		kind_ok
		and absf(weight_empty - SwivelChairScript.CHAIR_MASS) <= 0.01
		and weight_occupied > weight_empty + 50.0
		and loadable_empty
		and (not loadable_occupied)
		and deck_ext.x > 0.4 and deck_ext.y > 0.7
		and thrown_spin_ok
		and rider_scoot_ok
		and (not probe.is_occupied())
		and is_finite(dm_via_hook.x)
	)

	# 14. Round 7: Trailing caster yaw opposite travel + height settle/glint + zero-alloc telemetry
	probe._caster_has_heading = false
	probe.linear_velocity = Vector3(0.0, 0.0, -2.5)
	probe._update_caster_visuals(0.1)
	var trail_opposite_ok := cos(probe.get_caster_swivel_yaw()) > 0.9
	probe.adjust_seat_height(0.03)
	probe._step_tactile_feedback(0.02)
	var tel_a := probe.get_interaction_telemetry()
	var tel_b := probe.get_interaction_telemetry()
	var same_ref: bool = (tel_a.hash() == tel_b.hash() and StringName(tel_a.get("kind", &"")) == &"swivel_chair")
	var audio_block: Dictionary = tel_a.get("audio", {})
	probe.set_seat_height(0.48)
	results["tactile_juice_and_zero_alloc_telemetry"] = (
		trail_opposite_ok
		and same_ref
		and bool(tel_a.get("active", false))
		and float(tel_a.get("intensity", 0.0)) > 0.1
		and audio_block.has("roll_rumble_db")
		and audio_block.has("spindle_whirr_db")
		and audio_block.has("spindle_whirr_hz")
		and tel_a.has("haptic_impulse")
	)

	# 15. Round 8: Conflict-free input ergonomics & dismount guard
	var bindings := probe.get_input_bindings()
	probe.enter_sit_and_scoot(dummy_rider)
	var blocked_during_grace := not probe.can_dismount_now(false, false)
	probe._mount_grace_timer = 0.0
	var blocked_while_height := not probe.can_dismount_now(true, false)
	var blocked_while_spin := not probe.can_dismount_now(false, true)
	var allowed_clean := probe.can_dismount_now(false, false)
	probe.exit_sit_and_scoot()
	results["input_ergonomics_and_dismount_guard"] = (
		str(bindings.get("height_raise", "")) == "R"
		and str(bindings.get("height_lower", "")) == "F"
		and not str(bindings.get("spin_cw", "")).contains("E")
		and blocked_during_grace
		and blocked_while_height
		and blocked_while_spin
		and allowed_clean
	)

	# 16. Round 9: Adversarial stress & corner-case hardening
	probe.linear_velocity = Vector3.ZERO
	probe._seat_angular_vel = 0.0
	probe.on_thrown_prop_impact(dummy_rider, dummy_rider, Vector3(NAN, 0.0, INF), Vector3(NAN, 0.0, 0.0), 2.0)
	probe.on_thrown_prop_impact(dummy_rider, dummy_rider, Vector3(0.0, 0.0, -5.0), Vector3.ZERO, -3.0)
	probe.on_thrown_prop_impact(dummy_rider, dummy_rider, Vector3(0.0, 0.0, -5.0), Vector3.ZERO, 0.0)
	probe.on_thrown_prop_impact(dummy_rider, dummy_rider, Vector3(0.0, 0.0, -5.0), Vector3.ZERO, NAN)
	probe.on_thrown_prop_impact(dummy_rider, dummy_rider, Vector3(0.0, 0.0, -1000000.0), Vector3(0.2, 0.4, 0.0), 4.0)
	var impact_safe := probe.linear_velocity.is_finite() and is_finite(probe.get_seat_angular_velocity()) and absf(probe.get_seat_angular_velocity()) <= SwivelChairScript.SEAT_MAX_SPIN_SPEED + 0.001

	probe.set_seat_height(NAN)
	probe.adjust_seat_height(INF)
	probe.apply_seat_spin_impulse(NAN)
	probe.apply_push_impulse(Vector3(NAN, 0.0, 1.0), INF)
	var nan_guard_ok := is_finite(probe.get_seat_height()) and probe.get_seat_height() >= 0.44 and probe.get_seat_height() <= 0.54 and is_finite(probe.get_seat_angular_velocity())

	# Lag-spike & non-positive delta clamping
	probe.adjust_seat_height(0.04)
	probe._physics_process(0.0)
	probe._physics_process(-1.0)
	probe._physics_process(NAN)
	probe._physics_process(5.0)
	probe._step_tactile_feedback(5.0)
	var lag_safe := probe.linear_velocity.is_finite() and is_finite(seat_pivot.position.y) and absf(seat_pivot.position.y - (probe.get_seat_height() - SwivelChairScript.SEAT_TOP_OFFSET_FROM_PIVOT)) <= 0.02

	# Rider queue_free() while seated -> immediate recovery on next physics tick
	var doomed_rider := Node3D.new()
	add_child(doomed_rider)
	var sat_doomed := probe.enter_sit_and_scoot(doomed_rider)
	doomed_rider.queue_free()
	probe._physics_process(0.016)
	var freed_rider_recovered := sat_doomed and (not probe.is_occupied()) and (not back_cs.disabled)

	# Same-frame rapid spam: height-adjust + spin + scoot + dismount/remount
	for i in range(30):
		probe.enter_sit_and_scoot(dummy_rider)
		probe.adjust_seat_height(0.03 if (i % 2 == 0) else -0.02)
		probe.apply_seat_spin_impulse(6.0 if (i % 2 == 0) else -6.0)
		probe.apply_sit_scoot_input(Vector3(1.0, 0.0, -1.0), 1.0, true, 0.016)
		probe.exit_sit_and_scoot()
	var spam_top := seat_cs.position.y + (seat_cs.shape as CylinderShape3D).height * 0.5
	var spam_ok := (
		not probe.is_occupied()
		and not back_cs.disabled
		and is_finite(probe.get_seat_height())
		and absf(spam_top - probe.get_seat_height()) <= 0.002
		and probe.linear_velocity.is_finite()
		and is_finite(probe.get_seat_angular_velocity())
	)
	probe.set_seat_height(0.48)
	results["adversarial_stress_and_corner_cases"] = impact_safe and nan_guard_ok and lag_safe and freed_rider_recovered and spam_ok

	dummy_rider.queue_free()
	probe.queue_free()

	var passed := 0
	var total := results.size()
	for key in results:
		if bool(results[key]):
			passed += 1
	return {
		"all_passed": passed == total,
		"passed": passed,
		"total": total,
		"checks": results,
	}


func _check_whitebox_preserve_recursive(node: Node) -> bool:
	if node is MeshInstance3D and not bool(node.get_meta(&"whitebox_preserve", false)):
		return false
	for child in node.get_children():
		if not _check_whitebox_preserve_recursive(child):
			return false
	return true


# ── Arena Construction (Corridor + Slope Ramp + Far Pressure Plate + High Ledge) ──

func _build_test_arena() -> void:
	var arena := get_node_or_null("ArenaGeometry") as Node3D
	if arena == null:
		arena = Node3D.new()
		arena.name = "ArenaGeometry"
		add_child(arena)
		# Main study hall floor (14m x 22m)
		_add_static_box(arena, "HallFloor", Vector3(14.0, 0.2, 22.0), Vector3(0.0, -0.1, -6.0), Color(0.24, 0.20, 0.16))
		# 12-degree downhill test ramp on the right lane (x = +3.2)
		var ramp := _add_static_box(arena, "DownhillRamp", Vector3(2.8, 0.16, 6.5), Vector3(3.2, 0.58, -5.5), Color(0.32, 0.26, 0.20))
		ramp.rotation = Vector3(deg_to_rad(-12.0), 0.0, 0.0)
		# High study ledge on the left lane (y = 1.35m, reachable by stepping onto the 0.48m chair)
		_add_static_box(arena, "HighShelfLedge", Vector3(2.2, 1.35, 1.4), Vector3(-3.6, 0.675, -2.5), Color(0.28, 0.22, 0.18))

	if arena.get_node_or_null("CorridorPressurePlate") != null:
		return

	# Far-end corridor floor pressure plate (z = -9.5)
	_pressure_plate = Area3D.new()
	_pressure_plate.name = "CorridorPressurePlate"
	_pressure_plate.position = Vector3(0.0, 0.05, -9.5)
	_pressure_plate.collision_mask = 5
	var plate_cs := CollisionShape3D.new()
	var plate_box := BoxShape3D.new()
	plate_box.size = Vector3(1.6, 0.14, 1.6)
	plate_cs.shape = plate_box
	_pressure_plate.add_child(plate_cs)

	_pressure_plate_mesh = MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.5, 0.03, 1.5)
	_pressure_plate_mesh.mesh = pm
	_pressure_plate_mesh.position = Vector3(0.0, -0.035, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.68, 0.22, 0.18)
	_pressure_plate_mesh.material_override = pmat
	_pressure_plate.add_child(_pressure_plate_mesh)
	_pressure_plate.body_entered.connect(_on_pressure_plate_body_entered)
	arena.add_child(_pressure_plate)


func _on_pressure_plate_body_entered(body: Node) -> void:
	if body is SwivelChairScript:
		_pressure_plate_triggered = true
		if is_instance_valid(_pressure_plate_mesh) and _pressure_plate_mesh.material_override is StandardMaterial3D:
			(_pressure_plate_mesh.material_override as StandardMaterial3D).albedo_color = Color(0.22, 0.72, 0.34)
		_last_feedback = "Pressure Plate TRIGGERED by rolling swivel chair!"
		_update_hud()


func _on_chair_rolling_audio(speed: float, volume_db: float, _pitch_scale: float) -> void:
	_last_audio_speed = speed
	_last_audio_db = volume_db


func _on_chair_impact(_impact_speed: float, _collider: Node) -> void:
	_impact_count += 1


func _mount_inventory_hud() -> void:
	_inventory = SLOT_INVENTORY_SCRIPT.new()
	_inventory.name = "SlotInventory"
	add_child(_inventory)
	_inventory_hud = INVENTORY_HUD_SCRIPT.new() as CanvasLayer
	_inventory_hud.name = "InventoryHud"
	_inventory_hud.visible = true
	add_child(_inventory_hud)
	if _inventory_hud.has_method("bind_inventory"):
		_inventory_hud.call("bind_inventory", _inventory)
	if _inventory.has_signal("items_dropped_to_world"):
		_inventory.connect("items_dropped_to_world", Callable(self, "_on_items_dropped_to_world"))


func _build_status_overlay() -> void:
	if ui_layer == null:
		return
	var panel := PanelContainer.new()
	panel.name = "WhiteboxStatusPanel"
	panel.position = Vector2(16.0, 16.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.068, 0.095, 0.84)
	style.border_color = Color(0.79, 0.64, 0.36, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	_status_label = Label.new()
	_status_label.add_theme_font_override("font", UiStyle.make_font())
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color("f2efe9"))
	panel.add_child(_status_label)
	ui_layer.add_child(panel)


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or not is_instance_valid(_chair):
		return
	var speed := Vector2(_chair.linear_velocity.x, _chair.linear_velocity.z).length()
	var mode_str := "CARRIED" if _chair.is_carried() else ("SIT_AND_SCOOT" if _chair.is_occupied() else "FREE")
	_status_label.text = (
		"1900s Brass Swivel Chair Whitebox (Sit-Scoot / Push-Glide / 0.48m Step-Stool)\n"
		+ "Mode: %s | Speed: %.2f m/s | Spin: %.1f rad/s | Slope: %s | Plate: %s\n" % [
			mode_str,
			speed,
			_chair.get_seat_angular_velocity(),
			"YES" if _chair.is_on_slope() else "NO",
			"TRIGGERED" if _pressure_plate_triggered else "IDLE",
		]
		+ "Audio: %.1f dB (%.2f m/s) | Impacts: %d | Seat: %.2fm\n" % [
			_last_audio_db,
			_last_audio_speed,
			_impact_count,
			_chair.get_seat_height(),
		]
		+ "Keys: [E] Sit/Dismount | [WASD] Scoot | [Q/C] Spin | [R/F] Height | [P] Shove | [F8] Verify\n"
		+ "Status: %s" % _last_feedback
	)


static func _add_static_box(parent: Node, node_name: String, size: Vector3, pos: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 5
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	mi.material_override = mat
	body.add_child(mi)
	parent.add_child(body)
	return body
