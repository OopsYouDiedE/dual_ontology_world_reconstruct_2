extends "res://tests/gameplay/gallery_fixture.gd"
## Exercise the same movement and action inputs as the player. Reposition only for setup.

func _exercise() -> void:
	await _crate_stack_and_climb()
	await _interrupt_movement()
	await _roll_and_jump_off()
	await _handle_and_ramp()
	await _deck_and_cargo()
	await _swing_and_ladders()
	await _floor_tiers()
	await _swing_throw()
	check(not guard.has_modal() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "no input left captured")
	finished = true


func _walk(action: StringName, count: int) -> void:
	Input.action_press(action)
	await wait_frames(count)
	Input.action_release(action)
	await wait_frames(4)


func _visit_ladders() -> void:
	_key(KEY_M)
	check(hall._directory.visible, "directory available during movement")
	_key(KEY_9)
	var destination := player.global_position
	await wait_frames(49)
	check(hall._station == 9 and destination.z < -35.0, "travel selected")
	check(player.global_position.distance_to(destination) < 0.1 and player.is_on_floor(), "old activity cannot pull player back")
	check(not player.is_mounted_on_prop() and not player.is_riding_ball(), "no activity after travel")
	check(player.get_collision_exceptions().is_empty(), "collision exceptions cleared")


func _approach_ball(ball: RigidBody3D) -> void:
	hall._travel(6)
	player.global_position = Vector3(ball.global_position.x - 1.28, 0.02, ball.global_position.z)
	await wait_frames(15)


func _crate_stack_and_climb() -> void:
	hall._travel(2)
	var large: Crate = hall.get_node("CrateLarge")
	var small: Crate = hall.get_node("CrateSmall")
	player.global_position = large.global_position + Vector3(-1.1, 0.02, 0)
	player.yaw = -PI / 2
	player.body_yaw = player.yaw
	await wait_frames(15)
	Input.action_press("move_up")
	await wait_frames(22)
	check(large.linear_velocity.x > 0.3, "walking into the large crate starts pushing")
	_key(KEY_SPACE)
	await wait_frames(4)
	Input.action_release("move_up")
	check(player._action_state == &"climbing", "space transitions from pushing to climbing")
	await wait_frames(60)
	var feet := large.to_local(player.global_position)
	check(player.is_on_floor() and absf(feet.y - 0.8) < 0.03 and Vector2(feet.x, feet.z).length() < 0.25, "land on the moving crate after braking")

	player.global_position = large.global_position + Vector3(-1.1, 0.02, 0.14)
	await wait_frames(10)
	_act("CrateSmall")
	var start := large.global_position
	Input.action_press("move_up")
	await wait_frames(28)
	var preview: Node = hall._interface.placement
	check(large.global_position.distance_to(start) < 0.04 and preview.valid, "walk up with small crate without pushing the base")
	Input.action_release("move_up")
	var target: Vector3 = preview.global_position
	var obstacle := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3.ONE * 0.12
	obstacle.add_child(shape)
	hall.add_child(obstacle)
	obstacle.global_position = target + Vector3(0, 0.17, 0.13)
	await wait_frames(4)
	_place_item()
	check(not preview.valid and player.held_two_handed == small, "occupied lid blocks placement without losing cargo")
	obstacle.queue_free()
	await wait_frames(4)
	_place_item()
	await wait_frames(50)
	var at := large.to_local(small.global_position)
	check(not player.is_carrying_two_handed() and small.global_position.distance_to(target) < 0.04, "left click settles on the preview")
	check(absf(at.y - 0.8) < 0.025 and absf(at.x) < 0.205 and absf(at.z) < 0.205, "entire small crate rests on lid")
	_act("CrateSmall")
	player.yaw += PI
	await wait_frames(8)
	_place_item()
	await wait_frames(12)
	check(not player.is_carrying_two_handed() and small.global_position.y < 0.04, "can unstack and place back on floor")
	player.global_position = large.global_position + Vector3(-1.0, 0.02, 0.2)
	player.yaw = -PI / 2
	large.rotation.y = PI / 6
	await wait_frames(8)
	_act("CrateSmall")
	await wait_frames(12)
	_place_item()
	await wait_frames(35)
	at = large.to_local(small.global_position)
	check(absf(at.y - 0.8) < 0.025 and absf(at.x) < 0.205 and absf(at.z) < 0.205 and large.global_basis.x.dot(small.global_basis.x) > 0.99, "rotated lid aligns and supports the whole footprint")
	_act("CrateSmall")
	player.yaw += PI
	await wait_frames(8)
	_place_item()
	large.rotation.y = 0
	await wait_frames(8)


func _interrupt_movement() -> void:
	hall._travel(2)
	var crate: Node3D = hall.get_node("CrateLarge")
	player.global_position = crate.global_position + Vector3.LEFT * 1.05 + Vector3.UP * 0.02
	await wait_frames(12)
	_key(KEY_SPACE)
	await wait_frames(4)
	check(player._action_state == &"climbing", "start ledge climb")
	await _visit_ladders()
	var ball: RigidBody3D = hall.get_node("Ball120")
	await _approach_ball(ball)
	_key(KEY_SPACE)
	await wait_frames(4)
	check(player._action_state == &"mounting_ball", "interrupt the mounting arc")
	await _visit_ladders()


func _roll_and_jump_off() -> void:
	var ball: RigidBody3D = hall.get_node("Ball120")
	await _approach_ball(ball)
	player.yaw = PI / 2
	_key(KEY_SPACE)
	await wait_frames(10)
	check(not player.is_riding_ball() and player.global_position.y > 0.15, "jump facing away from ball")
	await _approach_ball(ball)
	_key(KEY_SPACE)
	await wait_frames(25)
	check(player.get_riding_ball() == ball, "jump facing ball")
	_key(KEY_SPACE)
	await wait_frames(85)
	check(not player.is_riding_ball() and player.is_on_floor() and player.global_position.y < 0.04, "neutral jump clears the ball")
	check(not ball in player.get_collision_exceptions(), "restore ball collision")

	hall._travel(6)
	var barrel: RigidBody3D = hall.get_node("RollingBarrel")
	player.global_position = Vector3(6.05, 0.02, -23)
	player.pitch = -0.32
	await wait_frames(15)
	_key(KEY_E)
	await wait_frames(16)
	check(barrel.is_horizontal(), "tip barrel with E")
	_key(KEY_SPACE)
	await wait_frames(26)
	check(player.get_riding_ball() == barrel, "board tipped barrel")
	var start := player.global_position
	await _walk(&"move_up", 44)
	check(player.global_position.x > start.x + 1.0, "pedal across the track")
	_key(KEY_SPACE)
	await wait_frames(80)
	check(not player.is_riding_ball() and not barrel in player.get_collision_exceptions(), "release rolling barrel")


func _handle_and_ramp() -> void:
	hall._travel(5)
	await wait_frames(2)
	check(absf(player.velocity.y) < 0.05 and player.is_on_floor(), "no inherited velocity from rotating barrel")
	var cart: RigidBody3D = hall.get_node("Handcart")
	player.global_position = cart.to_global(Vector3(0, 0.02, 1.42))
	player.yaw = PI / 2
	await wait_frames(12)
	_key(KEY_E)
	await wait_frames(6)
	check(cart.is_being_pushed() and player.mounted_prop == cart, "take the handle")
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1
	var largest_gap := 0.0
	for action in [&"move_up", &"move_down"]:
		Input.action_press(action)
		for i in 16:
			await wait_frames(12)
			ray.from = player.global_position + Vector3.UP * 0.8
			ray.to = player.global_position + Vector3.DOWN * 1.6
			var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
			largest_gap = maxf(largest_gap, absf(player.global_position.y - hit.position.y) if hit else INF)
		Input.action_release(action)
		await wait_frames(18)
		check(cart.is_being_pushed(), "keep hold on the ramp")
		check(player.global_position.y > 0.74 if action == &"move_up" else player.global_position.y < 0.05, "finish ramp in both directions")
	check(largest_gap < 0.035, "operator's feet follow ramp instead of axle")

	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.3, 2.5, 2.0)
	collider.shape = shape
	wall.add_child(collider)
	hall.add_child(wall)
	wall.global_position = player.global_position + Vector3(1.55, 1.0, 0)
	await _walk(&"move_down", 78)
	check(not cart.is_being_pushed() and player.is_on_floor(), "let go when backing into wall")
	check(player.global_position.x < wall.global_position.x - 0.35 and player.global_position.y < 0.05, "handle cannot push operator through wall")
	wall.queue_free()
	await wait_frames(12)


func _deck_and_cargo() -> void:
	hall._travel(5)
	var cart: RigidBody3D = hall.get_node("Handcart")
	var full: RigidBody3D = hall.get_node("StackCart")
	player.global_position = full.to_global(Vector3(1.08, 0.01, 0))
	player.yaw = PI
	await wait_frames(9)
	_key(KEY_SPACE)
	await wait_frames(6)
	check(not player.is_mounted_on_prop(), "no riding inside cargo")
	hall._travel(5)
	player.global_position = cart.to_global(Vector3(1.08, 0.01, 0))
	player.yaw = cart.rotation.y + PI / 2
	await wait_frames(12)
	_key(KEY_SPACE)
	await wait_frames(10)
	check(cart.is_being_ridden() and player.mounted_prop == cart, "one jump from the side boards a clear cart")
	var yaw_before := player.yaw
	var start := cart.global_position
	Input.action_press("move_right", 0.35)
	await _walk(&"move_up", 50)
	Input.action_release("move_right")
	check(absf(angle_difference(yaw_before, player.yaw)) > 0.06 and cart.global_position.distance_to(start) > 0.6, "steer and kick")
	check(absf(angle_difference(player.yaw, player.body_yaw)) < 0.05 and "刹车" in hall._test_hud._last_hint, "ride view and controls follow cart")
	var speed := cart.linear_velocity.length()
	await _walk(&"move_down", 30)
	check(cart.linear_velocity.length() < speed, "brake")
	await _visit_ladders()
	check(not cart.is_being_ridden(), "no abandoned rider")
	hall._travel(5)
	_act("Freight1")
	player.global_position = full.to_global(Vector3(1.08, 0.01, 0))
	player.yaw = PI
	await wait_frames(16)
	var grid = hall._interface.placement
	var seen := {}
	for i in 5:
		_key(KEY_R)
		await wait_frames(2)
		check(grid.valid, "skip full stack")
		seen[grid.cart_cell] = true
	check(seen.size() == 5, "cycle every available column")
	_place_item()
	await wait_frames(20)
	check(not player.is_carrying_two_handed(), "put away freight")


func _swing_and_ladders() -> void:
	hall._travel(7)
	player.global_position = Vector3(-7.7, 0.02, -34.6)
	player.pitch = -0.35
	await wait_frames(18)
	_key(KEY_E)
	await wait_frames(20)
	check(player.mounted_prop == hall.get_node("Swing"), "sit on swing")
	for i in 3:
		await _walk(&"move_up" if i % 2 == 0 else &"move_down", 50)
	_key(KEY_SPACE)
	await wait_frames(3)
	check(not player.is_mounted_on_prop() and absf(player.velocity.x) > 1.0, "carry momentum off swing")
	await wait_frames(80)
	check(player.is_on_floor() and player.collision_layer == 2 and player.collision_mask == 5, "land with collisions restored")

	hall._travel(1)
	_act("ChessKnightPickup")
	var inv: SlotInventory = hall.get_inventory()
	var hand := inv.get_storage_container(&"right_hand")
	check(hand.has_item("chess_knight"), "take a personal item to the crossing")
	hall._travel(9)
	player.global_position = Vector3(-0.5, 0.02, -42.1)
	await wait_frames(16)
	_key(KEY_E)
	await _walk(&"move_up", 113)
	await wait_frames(12)
	check(player.is_on_floor() and player.global_position.y > 2.4, "step onto platform")
	player.global_position = Vector3(-0.46, 2.52, -44.52)
	player.yaw = PI
	await wait_frames(15)
	_key(KEY_E)
	check(player.mounted_prop == hall.get_node("Climb"), "take ladder from top")
	await _walk(&"move_down", 96)
	await wait_frames(12)
	check(player.is_on_floor() and player.global_position.y < 0.05, "return to ground")

	var ladder: RigidBody3D = hall.get_node("Folded")
	player.global_position = Vector3(1.38, 0.02, -41.45)
	player.yaw = 0
	player.pitch = -0.59
	await wait_frames(18)
	_key(KEY_E)
	await wait_frames(22)
	check(player.held_two_handed == ladder, "pick folded ladder")
	await _wall_ladder(ladder)
	player.global_position = Vector3(2.1, 0.02, -43.5)
	player.yaw = -PI / 2
	await wait_frames(8)
	_key(KEY_F)
	await wait_frames(45)
	check(ladder.is_passable_bridge(), "deploy over channel")
	await _walk(&"move_up", 60)
	_key(KEY_R)
	check(ladder.is_passable_bridge() and player.is_on_floor(), "cannot remove the bridge underfoot")
	await _walk(&"move_up", 54)
	check(player.global_position.x > 5.35 and player.is_on_floor(), "walk to the far bank")
	check(hand.has_item("chess_knight"), "stowed item restored after deployment")
	if hand.has_item("chess_knight"):
		var uid: String = hand.get_placement_in_slot(0).uid
		inv.toggle_lock(hand, uid)
		_key(KEY_R)
		check(ladder.is_passable_bridge() and hand.is_locked(uid), "do not collapse bridge when hands are locked")
		inv.toggle_lock(hand, uid)
	_key(KEY_R)
	check(player.held_two_handed == ladder, "recover from far bank")
	_key(KEY_Q)
	await wait_frames(10)
	check(ladder.get_parent() == hall, "return ladder to world")


func _floor_tiers() -> void:
	hall._travel(2)
	var preview: Node = hall._interface.placement
	for size in ["40x40", "80x80"]:
		var boxes: Array[Crate] = []
		var origin := Vector3(0, 0.01, -5 if size == "40x40" else -8)
		player.global_position = origin + Vector3.BACK * 0.95
		player.yaw = 0.0
		player.body_yaw = 0.0
		for i in (6 if size == "40x40" else 3):
			var box: Crate = preload("res://interactables/furniture/crate/Crate.tscn").instantiate()
			box.size_preset = size
			hall.add_child(box)
			box.global_position = origin + Vector3.RIGHT * (2 if i else 0)
			boxes.append(box)
			await wait_frames(16)
			if not i:
				continue
			hall._carry_cargo("carry_crate::%d" % box.get_instance_id())
			await wait_frames(20)
			if i == 1 and size == "40x40":
				await _walk(&"move_up", 25)
				check(boxes[0].global_position.distance_to(origin) < 0.05 and preview.valid, "close approach still targets the small lid")
			if i == 5:
				check(not preview.valid and preview._support_id == boxes[4].get_instance_id(), "no sixth floor tier")
				player.yaw = PI
				await wait_frames(4)
			else:
				check(preview.valid and preview.surface_tier == i, "%s floor preview tier %d" % [size, i])
			_place_item()
			await wait_frames(30)
			if player.is_carrying_two_handed():
				check(false, "floor stack release %s tier %d" % [size, i])
				return
			if i < 5:
				check(boxes[i - 1].to_local(box.global_position).distance_to(Vector3.UP * box.get_crate_dimension()) < 0.02 and not box.freeze, "settle on equal-size lid as free physics body")
		if size == "40x40":
			var top := boxes[4]
			top.apply_central_impulse(Vector3.RIGHT * top.mass * 6.0)
			await wait_frames(35)
			check(top.global_position.distance_to(boxes[3].global_position) > 0.6, "a struck floor crate leaves the stack")
			player.yaw = 0
			hall._carry_cargo("carry_crate::%d" % boxes[5].get_instance_id())
			await wait_frames(20)
			check(preview.valid and preview.surface_tier == 4, "recompute free tier after impact")
			_place_item()
			await wait_frames(25)
			# The loose column may have shifted or tilted from the blow.
			var relative := boxes[3].to_local(boxes[5].global_position)
			check(not player.is_carrying_two_handed() and relative.distance_to(Vector3.UP * 0.4) < 0.02, "restack fifth box after impact")
			var large: Crate = hall.get_node("CrateLarge")
			hall._carry_cargo("carry_crate::%d" % large.get_instance_id())
			for j in [1, 2, 3, 5]:
				boxes[j].queue_free()
			player.global_position = origin + Vector3.BACK * 0.95
			await wait_frames(20)
			_place_item()
			check(not preview.valid and player.held_two_handed == large, "reject large box on small lid")
			player.yaw = PI
			await wait_frames(5)
			_place_item()
		for box in boxes:
			if is_instance_valid(box):
				box.queue_free()
		await wait_frames(3)


func _swing_throw() -> void:
	hall._travel(7)
	await wait_frames(12)
	_key(KEY_F)
	await wait_frames(12)
	var swing: Node3D = hall.get_node("GiantSwing")
	check(player.global_position.distance_to(swing.global_position) < 6.0 and player.is_on_floor(), "07 enters the open swing field")
	check(is_equal_approx(swing.get_effective_rope_length(), 20.0), "full twenty metre suspension")
	_act("GiantBall")
	player.global_position = swing.to_global(Vector3(0, 0.02, 1.25))
	player.yaw = 0.0
	player.pitch = -0.18
	await wait_frames(20)
	_key(KEY_E)
	await wait_frames(18)
	var ball := player.held_two_handed as RigidBody3D
	check(player.mounted_prop == swing and ball != null, "sit on giant swing carrying ball")
	if not ball or player.mounted_prop != swing:
		return
	Input.action_press("move_up")
	_throw_button(true)
	await wait_frames(24)
	check(player._throw_arc_visible, "aiming during upswing")
	_place_item()
	_throw_button(false)
	check(not player._throw_arc_visible and player.held_two_handed == ball, "left cancels without leaving swing")
	_throw_button(true)
	await wait_frames(52)
	var seat: Vector3 = swing.get_seat_tangential_velocity()
	var expected: Vector3 = player._compute_throw_solution(ball, player._throw_charge_time).velocity
	_throw_button(false)
	Input.action_release("move_up")
	check(seat.length() > 2.0 and (expected - seat).length() > 5.0 and ball.linear_velocity.distance_to(expected) < 0.1, "release inherits seat velocity including lift")
	check(player.mounted_prop == swing and not player.is_carrying_two_handed() and hall._cargo == null and not ball.freeze, "release hands and continue swinging")
	await wait_frames(8)
	check(ball.global_position.distance_to(player.global_position) > 1.1, "ball clears rider")
	_key(KEY_E)
	await wait_frames(100)
	_key(KEY_F)
	await wait_frames(10)
	check(player.global_position.x > -15 and hall._station == 7, "F returns to indoor swing")
	var indoor: Node3D = hall.get_node("Swing")
	indoor.reset_swing()
	_act("SwingCrate")
	await wait_frames(18)
	_act("Swing")
	await wait_frames(18)
	_throw_button(true)
	_throw_button(false)
	check(player.mounted_prop == indoor and not player.is_carrying_two_handed() and hall._cargo == null, "quick throw a small crate without dismounting")


func _wall_ladder(ladder: RigidBody3D) -> void:
	player.global_position = Vector3(-6, 0.02, -45.2)
	player.body_yaw = 0
	player.yaw = 0
	player.pitch = -0.15
	await wait_frames(24)
	var local := player.facing.global_transform.affine_inverse() * ladder.global_transform
	var mid := local * Vector3(0, ladder.get_folded_length() * 0.5, 0)
	check(local.basis.y.dot(Vector3.FORWARD) > 0.97 and mid.x > 0.12 and mid.y > 1.4 and absf(mid.z) < 0.3, "ladder rides lengthwise on right shoulder")
	var plan: Dictionary = hall._interface.placement.deployment
	check(plan.ok and plan.context.has_wall and not plan.context.top_exit, "solid wall accepts a ladder without an exit")
	if not plan.ok:
		return
	_place_item()
	await wait_frames(30)
	var tip := ladder.to_global(Vector3(0, ladder.get_climb_vertical_reach(), -ladder.get_climb_base_standoff()))
	check(ladder.global_position.distance_to(plan.transform.origin) < 0.02 and absf(tip.z + 46.9) < 0.05 and tip.z < ladder.global_position.z - 0.7, "ladder leans from floor to wall as previewed")
	hall.runtime.refresh_interactions()
	_key(KEY_E)
	await _walk(&"move_up", 120)
	check(player.mounted_prop == ladder and player.global_position.y > 1.4 and player.global_position.z > -46.6, "stop at last handhold without entering wall")
	await _walk(&"move_down", 80)
	await wait_frames(12)
	check(player.is_on_floor() and not player.is_mounted_on_prop(), "descend wall ladder")
	_key(KEY_R)
	await wait_frames(22)
	check(player.held_two_handed == ladder, "recover wall ladder on shoulder")
