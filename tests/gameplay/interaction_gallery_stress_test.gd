extends "res://tests/gameplay/gallery_fixture.gd"
## Unscripted combinations. Log a replayable seed, step and recent inputs on failure.
const MOVES := [&"move_up",&"move_down",&"move_left",&"move_right",&"rogue_sprint"]
var rng := RandomNumberGenerator.new()
var history: Array[String] = []


func _feel() -> void:
	hall._travel(3)
	var chair: Node3D = hall._chair
	player.global_position = chair.global_position + Vector3.RIGHT
	await wait_frames(14)
	_act("SwivelChair")
	await wait_frames(24)
	_key(KEY_R)
	await wait_frames(30)
	check(chair.seat_height >= 0.539,"raise through full range")
	_key(KEY_F)
	await wait_frames(28)
	check(chair.seat_height <= 0.441,"lower through full range")
	var y := chair.global_position.y
	_key(KEY_SPACE)
	await wait_frames(19)
	print("chair height ",chair.global_position.y-y)
	check(player.mounted_prop == chair and chair.global_position.y > y+0.31,"chair and occupant jump together")
	for i in 4:
		_key(KEY_SPACE)
		await wait_frames(4)
	await wait_frames(70)
	check(player.mounted_prop == chair and absf(chair.global_position.y-y)<0.08,"no midair hop stacking")
	_key(KEY_E)
	await wait_frames(14)
	check(not player.is_mounted_on_prop(),"exit after hop")
	hall._travel(7)
	player.global_position = Vector3(-7.7,0.02,-34.6)
	player.pitch = -0.35
	await wait_frames(18)
	_key(KEY_E)
	await wait_frames(20)
	var swing: Node = hall.get_node("Swing")
	var front := 0.0
	var back := 0.0
	Input.action_press("move_up")
	for i in 290:
		await physics_frame
		front = maxf(front, swing._swing_angle)
		back = minf(back, swing._swing_angle)
	Input.action_release("move_up")
	check(front > 0.57 and back < -0.36 and player.mounted_prop == swing,"hold forward through complete return swing")
	hall._travel(10)
	await wait_frames(18)
	_key(KEY_E)
	await wait_frames(18)
	_key(KEY_SPACE)
	await wait_frames(22)
	_left(true)
	_left(false)
	var peak := player.global_position.y
	for i in 60:
		await physics_frame
		peak = maxf(peak,player.global_position.y)
	check(player.is_on_floor() and peak < 0.71,"opening does not add altitude")
	var inv: Node = hall.get_inventory()
	inv.equip_container(&"bag", {"id":"detective_bag","container_model":"detective_bag"})
	_key(KEY_H)
	await wait_frames(8)
	check(not player.field_tool and inv.get_storage_container(&"bag").has_item("tool_umbrella"),"bag receives the wrist tool")
	hall._travel(8)
	var load_ball := hall.get_node("Load2")
	await wait_frames(18)
	_key(KEY_E)
	await wait_frames(23)
	check(player.held_two_handed == load_ball,"pickup on first interaction")
	player.global_position = Vector3(0,0.02,-3)
	player.yaw = 0.0
	await wait_frames(8)
	Input.action_press("move_up")
	await wait_frames(40)
	var walk := player.velocity.length()
	Input.action_press("rogue_sprint")
	await wait_frames(40)
	print("carry speeds ", walk, " ", player.velocity.length())
	check(player.velocity.length() > walk*1.22,"sprint when carrying")
	Input.action_release("move_up")
	Input.action_release("rogue_sprint")
	_place_item()
	await wait_frames(30)
	hall._travel(5)
	var cart: RigidBody3D = hall.get_node("StackCart")
	var ids: Array = cart._secured.keys()
	check(ids.size() == 17,"complete load")
	for i in 6:
		cart.apply_central_impulse(cart.global_basis.z * (450 if i%2 else -450))
		await wait_frames(9)
	for id in ids:
		var cargo := instance_from_id(id) as RigidBody3D
		check(cart._secured.has(id) and cargo.freeze and cart.to_local(cargo.global_position).distance_to(cart._secured[id].anchor) < 0.035,"cargo retained %s" % id)
	hall._travel(0)
	await wait_frames(20)


func _exercise() -> void:
	await _feel()
	for seed_value in [7139, 78031, 39671]:
		rng.seed = seed_value
		history.clear()
		for step in 84:
			var action := rng.randi_range(0,12)
			if step % 14 == 0:
				var station := rng.randi_range(1,11)
				hall._travel(station)
				history.append("M%d" % station)
			elif action < MOVES.size():
				var move: StringName = MOVES[action]
				if Input.is_action_pressed(move):
					Input.action_release(move)
				else:
					Input.action_press(move)
				history.append(str(move))
			elif action == 5:
				player.yaw = rng.randf_range(-PI,PI)
				player.pitch = rng.randf_range(-1.0,0.97)
				history.append("turn")
			elif action == 6:
				_throw_button(true)
				if rng.randf() < 0.4:
					_place_item()
				_throw_button(false)
				history.append("click")
			else:
				var key: Key = [KEY_E,KEY_SPACE,KEY_F,KEY_H,KEY_R,KEY_Q][action-7]
				_key(key)
				history.append(OS.get_keycode_string(key))
			if history.size() > 10:
				history.pop_front()
			await wait_frames(rng.randi_range(1,8))
			var ok := player.global_position.is_finite() and player.velocity.is_finite() and player.global_position.y > -3 and player.velocity.length() < 26
			check(ok, "seed %d step %d %s at %s velocity %s" % [seed_value,step,history,player.global_position,player.velocity])
			if guard.has_modal():
				_cancel()
				_key(KEY_ESCAPE)
		for move in MOVES:
			Input.action_release(move)
		hall._travel(0)
		await wait_frames(24)
		check(player.is_on_floor() and not player.is_mounted_on_prop() and player.collision_mask == 5, "recover after seed %d" % seed_value)
	finished = true
