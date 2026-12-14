extends "res://tests/gameplay/gallery_fixture.gd"
## The full return route starts on the board and uses only player input.
var water: Node
var flow: RefCounted
var ball: BallProp
var lifts := 0
var strokes := 0
var deliveries := 0
var skips: Array[int] = []


func _exercise() -> void:
	hall._travel(11)
	water = hall.get_node("WaterSeesaw").water
	flow = water.current
	ball = hall.get_node("LiftBall1")
	flow.lift.connect(func(_at: Vector3): lifts += 1)
	flow.stroke.connect(func(_at: Vector3, _dir: Vector3): strokes += 1)
	flow.delivered.connect(func(): deliveries += 1)
	flow.skim.connect(func(_at: Vector3, count: int): skips.append(count))
	await _round_trip()
	await _occupied()
	await _skip()
	await _displacement()
	await _equipment()
	await _interrupt()
	finished = true


func _settle(at: Vector3) -> void:
	player.global_position = water.to_global(at)
	player.velocity = Vector3.ZERO
	await wait_frames(42)


func _round_trip() -> void:
	await wait_frames(18)
	_key(KEY_E)
	await wait_frames(18)
	check(player.held_two_handed == ball, "real pickup on board")
	player.yaw = PI-0.37
	await wait_frames(15)
	_key(KEY_SPACE)
	for i in 100:
		await physics_frame
		if player.water_release_ready():
			break
	check(player.water_release_ready(), "angled dive")
	_place_item()
	await wait_frames(58)
	var direction: Vector3 = (water.to_global(flow.INLET) - player.global_position).slide(Vector3.UP).normalized()
	player.yaw = atan2(-direction.x,-direction.z)
	await wait_frames(18)
	_place_item()
	await wait_frames(22)
	check(not player.is_carrying_two_handed() and absf(water.to_local(ball.global_position).y)<0.17, "gentle drop on water")
	var start := ball.global_position
	Input.action_press("move_up")
	Input.action_press("rogue_sprint")
	await wait_frames(10)
	check(ball.linear_velocity.dot(direction) > 2.1 and ball.global_position.distance_to(start)>0.59, "stroke propels ball ahead")
	check(player._carry_hands.swimming and player._carry_hands._swim_effort > 0.30, "active swim pose")
	var high := 0.0
	for i in 80:
		await physics_frame
		if flow.near_inlet(player.global_position) or i > 47:
			Input.action_release("move_up")
			Input.action_release("rogue_sprint")
		high = maxf(high, water.to_local(ball.global_position).y)
	check(lifts == 1 and strokes == 1 and high > 4.0, "one burst and a free return arc")
	check(not ball.get_collision_exceptions().has(player), "restored collision after launch")
	check(water.can_jump(player) and flow.near_inlet(player.global_position), "let go to stay in the inlet")
	_key(KEY_SPACE)
	await wait_frames(46)
	check(lifts == 2 and player.global_position.y > 3.6, "take the current back")
	check(not player.water_release_ready(), "return ride cannot charge a dive")
	await wait_frames(60)
	check(deliveries == 1 and flow._full, "one delivery")
	check(water.to_local(ball.global_position).distance_to(flow.CRADLE) < 0.56, "ball actually lands in tray")
	check(player.is_on_floor() and water.to_local(player.global_position).distance_to(flow.LANDING) < 0.68, "dry feet at top")
	check(player._carry_hands._swim_weight <= 0.001, "leave swimming pose")


func _occupied() -> void:
	var crate: RigidBody3D = hall.get_node("LiftCrate1")
	crate.global_position = water.to_global(flow.INLET + Vector3.DOWN*0.23)
	crate.sleeping = false
	await wait_frames(64)
	check(lifts == 2 and flow.near_inlet(crate.global_position), "wait for an empty tray")
	ball.global_position = water.to_global(Vector3(-1.62,3.21,4.3))
	ball.linear_velocity = Vector3.ZERO
	ball.sleeping = false
	await wait_frames(145)
	check(lifts == 3 and deliveries == 2, "automatically return the box next")
	check(water.to_local(crate.global_position).distance_to(flow.CRADLE) < 0.4, "crate drag and offset handled")
	crate.global_position = water.to_global(Vector3(-1.72,3.04,3.1))
	crate.sleeping = false
	await wait_frames(18)
	ball.global_position = water.to_global(flow.CRADLE+Vector3.UP*0.26)
	crate.global_position = water.to_global(flow.INLET + Vector3.DOWN*0.21)
	for item in [ball,crate]:
		item.sleeping = false
	await wait_frames(43)
	check(lifts == 3 and flow._full and flow.near_inlet(crate.global_position), "same tick tray and inlet arrivals")
	crate.global_position = water.to_global(Vector3(-1.78,3.04,3.1))
	crate.sleeping = false
	await wait_frames(12)


func _skip() -> void:
	_act("LiftBall1")
	await wait_frames(20)
	player.yaw = PI-0.48
	player.pitch = -0.39
	await _settle(Vector3(-1.85,-0.64,1.51))
	check(player.held_two_handed == ball and not player.water_release_ready(), "shallow entry")
	_throw_button(true)
	await wait_frames(50)
	check(player._throw_arc_visible, "surface throw gets a preview")
	var plan := player._compute_throw_solution(ball,1.0).duplicate()
	_throw_button(false)
	var error := 0.0
	for i in range(1,7):
		await physics_frame
		error = maxf(error, ball.global_position.distance_to(water.path_at(plan,i)))
	check(error < 0.035, "ordinary arc matches real ticks: %.3f" % error)
	await wait_frames(42)
	check(skips == [1,2] and ball.global_position.z > 24.0, "skip twice and climb out on the far side")
	check(not player._throw_arc_visible, "preview cleared")


func _displacement() -> void:
	hall._travel(11)
	ball.global_position = water.to_global(Vector3(-1.12,0.09,0.91))
	ball.linear_velocity = Vector3.ZERO
	ball.sleeping = false
	await wait_frames(28)
	_key(KEY_SPACE)
	for i in 90:
		await physics_frame
		if water._immersed:
			break
	await wait_frames(9)
	check(ball.linear_velocity.x > 1.6, "high dive displaces nearby floating load")
	await wait_frames(42)
	check(not player.water_release_ready(), "loose load is never armed")


func _equipment() -> void:
	hall._travel(10)
	await wait_frames(14)
	_key(KEY_E)
	var tool: Node = hall.get_node("Umbrella")
	await wait_frames(15)
	hall._travel(11)
	await _settle(Vector3(-0.8,-0.7,0.0))
	_left(true)
	_left(false)
	await wait_frames(42)
	check(tool.opened and not tool.is_gliding() and player.global_position.y < -0.90, "opening a submerged canopy gives no infinite lift")
	_key(KEY_Q)
	await wait_frames(22)


func _interrupt() -> void:
	await _settle(flow.INLET+Vector3.DOWN*0.65)
	_key(KEY_SPACE)
	await wait_frames(17)
	check(flow._ride > 0.0, "mid-return")
	hall._travel(11)
	await wait_frames(16)
	check(flow._ride == 0 and not water._immersed and player.velocity.length() < 0.1, "travel within same pool clears the current")
	hall._travel(4)
	await wait_frames(19)
	check(player.water_volume == null and not player._carry_hands.swimming, "no stale current")
