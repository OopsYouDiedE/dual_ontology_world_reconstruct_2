extends "res://tests/gameplay/gallery_fixture.gd"
## Verifies Wave 2 Test Hall Flow upgrades:
## 1) Zoned Directory shortcuts (10/11/Giant Swing/Hub)
## 2) Smart OOB cargo recovery per originating bay
## 3) F5 per-bay soft reset
## 4) F3 QA telemetry HUD toggle
## 5) OpticsVolume central aisle lighting isolation
## 6) Cross-bay Mini-Gauntlet tracker


func _exercise() -> void:
	# 1. Directory shortcuts for 10, 11, Giant Swing, and Hub.
	check(hall._directory.ZONES.size() == 5, "directory defines 5 functional zones")
	_key(KEY_M)
	check(hall._directory.visible, "M opens directory")
	_key(KEY_Q)
	await wait_frames(4)
	check(hall._station == 10 and not hall._directory.visible, "Q jumps to Bay 10")

	_key(KEY_M)
	_key(KEY_W)
	await wait_frames(4)
	check(hall._station == 11, "W jumps to Bay 11")


	_key(KEY_M)
	_key(KEY_G)
	await wait_frames(4)
	check(hall._station == 7 and player.global_position.x < -40.0, "G jumps to Giant Swing")

	_key(KEY_M)
	_key(KEY_0)
	await wait_frames(4)
	check(hall._station == 0 and player.global_position.x > -40.0, "0 returns to Hub")

	# 2. Live QA Telemetry HUD toggle (F3).
	check(not hall._telemetry.visible, "telemetry starts hidden")
	_key(KEY_F3)
	await wait_frames(4)
	check(hall._telemetry.visible, "F3 opens telemetry HUD")
	check("HUB" in hall._telemetry._body_label.text and "速度" in hall._telemetry._body_label.text, "telemetry displays zone and speed metrics")
	_key(KEY_F3)
	await wait_frames(2)
	check(not hall._telemetry.visible, "F3 closes telemetry HUD")

	# 3. Optics Lighting Isolation: central aisle stays bright, Bay 04 attenuates dark.
	player.fast_travel_to(Vector3(2.4, 0.02, -11.0), 0.0, 0.0)
	await wait_frames(15)
	check(hall.get_node("Sun").light_energy > 1.04 and is_zero_approx(hall._optics_dim), "central aisle outside Bay 04 stays fully lit")
	player.fast_travel_to(Vector3(6.0, 0.02, -11.0), -PI / 2.0, 0.0)
	await wait_frames(20)
	check(hall.get_node("Sun").light_energy < 0.06 and hall._optics_dim > 0.95, "inside Bay 04 attenuates to optics dark room")

	# 4. Smart OOB cargo recovery returns props to originating bay instead of Bay 11 pool.
	var swing_ball: RigidBody3D = hall.get_node("SwingBall")
	swing_ball.global_position = Vector3(-6.0, -6.5, -31.0)
	await wait_frames(20)
	check(swing_ball.global_position.y > -1.0 and swing_ball.global_position.z < -25.0 and swing_ball.global_position.x < -2.0, "SwingBall OOB returns to Bay 07 instead of Bay 11 pool")

	var giant_ball: RigidBody3D = hall.get_node("GiantBall")
	giant_ball.global_position = Vector3(-111.0, -6.5, -30.0)
	await wait_frames(20)
	check(giant_ball.global_position.y > -1.0 and giant_ball.global_position.x < -90.0, "GiantBall OOB returns to Giant Swing field")

	# 5. Per-bay soft reset (F5) without full-scene reload.
	hall._travel(2)
	await wait_frames(4)
	var small_crate: RigidBody3D = hall.get_node("CrateSmall")
	var orig_crate_pos: Vector3 = small_crate.global_position
	small_crate.global_position = Vector3(8.5, 0.25, 3.0)
	await wait_frames(4)
	_key(KEY_F5)
	await wait_frames(6)
	check(small_crate.global_position.distance_to(orig_crate_pos) < 0.2, "F5 soft-resets Bay 02 crate back to origin")

	hall._travel(4)
	await wait_frames(4)
	var lamp: Node = hall.get_node("DeskLamp")
	var orig_lamp: bool = lamp.is_on
	lamp.toggle()
	await wait_frames(4)
	_key(KEY_F5)
	await wait_frames(6)
	check(lamp.is_on == orig_lamp, "F5 soft-resets Bay 04 lamp")

	# 6. Cross-bay Mini-Gauntlet tracker (cargo_delivery).
	check(hall.get_gauntlet_completed_count() == 0, "gauntlet starts at 0/2")
	var cart: Node = hall.get_node("Handcart")
	cart.secure_cargo(small_crate, 0)
	await wait_frames(18)
	cart.unregister_cargo_body(small_crate)
	small_crate.reparent(hall, true)
	small_crate.freeze = false
	small_crate.global_position = Vector3(6.2, 0.25, -32.0)
	await wait_frames(18)
	check(hall._gauntlet["cargo_delivery"] and hall.get_gauntlet_completed_count() == 1, "cargo delivery cross-bay challenge completes")
	check("[✓]" in hall._status_label.text and "(1/2)" in hall._status_label.text, "HUD displays gauntlet completion badge")

	finished = true
