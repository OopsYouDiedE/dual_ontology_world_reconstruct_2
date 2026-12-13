extends SceneTree
## Exercise F6 controls in physics time, with actual inventory and collisions.
var level: Node
var player: ShoulderPlayer3D
var failures := 0
var count := 0
var completed := 0
const OUT := "res://.runtime/interactable_review"

class TestPlayer extends ShoulderPlayer3D:
	func _is_window_focused() -> bool:
		return true

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(label)

func wait_frames(frames: int) -> void:
	for i in frames:
		await physics_frame

func snap(id: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OUT+"/"+id+".png")

func click(button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)

func equip(tool: Node) -> void:
	level.runtime.refresh_interactions()
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	level._input(e)
	await wait_frames(4)
	check(tool.held and player.field_tool == tool, "E picks up "+tool.name)

func run() -> void:
	root.get_node("WindowFocusMouseGuard").disable_mouse_capture()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in ["seesaw", "water_seesaw", "spring_mattress", "umbrella", "grapple_rope", "passage_camera"]:
		print("TEST ", id)
		level = load("res://interactables/props/%s/test_%s.tscn" % [id, id]).instantiate()
		player = level.get_node("Player")
		player.set_script(TestPlayer)
		player.hero_id = "whitebox"
		root.add_child(level)
		current_scene = level
		await wait_frames(25)
		await snap(id)
		await physics_frame
		match id:
			"seesaw": await lift()
			"water_seesaw": await water_jump()
			"spring_mattress": await jump()
			"umbrella": await glide()
			"grapple_rope": await hook()
			"passage_camera": await photo()
		check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "free mouse")
		level.queue_free()
		await process_frame
		await process_frame
	check(completed==6, "all six tests completed")
	print("Traversal: %d checks, %d failures" % [count, failures])
	quit(1 if failures else 0)

func lift() -> void:
	var ball: RigidBody3D = level.get_node("Ball")
	var box: RigidBody3D = level.get_node("Weight")
	var pad: Node = level.get_node("Seesaw")
	check(pad.last_launch_speed==0.0, "no initial launch")
	box.global_position = Vector3(-1.54, 1.75, 0)
	box.apply_throw_impulse(Vector3.DOWN*2.0, Vector3.ZERO, player.get_rid())
	var peak := 0.0
	for i in 80:
		await physics_frame
		peak = maxf(peak, ball.global_position.y)
		if i==38:
			await snap(pad.name+"_lift")
	print("height ", peak, " launch ", pad.last_launch_speed)
	check(not box.contact_monitor, "throw monitoring disarmed")
	check(peak>2.6 and pad.last_launch_speed<=pad.launch_limit, "bounded lift above source")
	# Jump onto the opposite end after the previous weight has settled.
	player.global_position = Vector3(1.5, 1.9, 0)
	player.velocity = Vector3.DOWN*2
	await wait_frames(35)
	check(box.global_position.y>0.85, "player can reverse ends")
	# Let the player throw a spinning crate using the real hand and release path.
	player.global_position = Vector3(-1.54, 0.02, 3.5)
	player.velocity = Vector3.ZERO
	player.pitch = -0.04
	player.yaw = 0
	await wait_frames(120)
	level._carry_cargo("carry_crate::%d" % box.get_instance_id())
	check(player.held_two_handed==box, "crate in both hands")
	await wait_frames(22)
	ball.global_position = Vector3(1.54, 0.53, 0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	await wait_frames(16)
	player._execute_two_handed_throw(0.66)
	await wait_frames(53)
	check(not player.is_carrying_two_handed() and ball.global_position.y>1.2, "spinning throw launches ball")
	completed += 1

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)

func jump_to_water() -> void:
	key(KEY_SPACE)
	for i in 90:
		await physics_frame
		if player.water_release_ready():
			return
	check(false, "jump with light cargo opens window")

func water_jump() -> void:
	var water: Node = level.get_node("WaterSeesaw").water
	var ball: RigidBody3D = level.get_node("Ball")
	var weight: RigidBody3D = level.get_node("Weight")
	key(KEY_E)
	await wait_frames(20)
	check(player.held_two_handed == ball, "spawn E holds the physical ball")
	check(not player.water_release_ready(), "dry ground")
	await jump_to_water()
	check(water._age == 0.0, "clock starts at surface crossing")
	var first := water.plan_release(player) as Dictionary
	key(KEY_Q)
	check(player.held_two_handed == null and level._cargo == null and level.get_inventory().are_both_hands_empty(), "Q at zero clears both hands")
	check(ball.linear_velocity.y > 20.0, "instant launch")
	var error := 0.0
	var peak := 0.0
	for i in range(1, 241):
		await physics_frame
		error = maxf(error, ball.global_position.distance_to(water.path_at(first, i)))
		peak = maxf(peak, ball.global_position.y - water.global_position.y)
		if i == 9:
			await snap("water_jet")
	print("Ball apex ",peak," m, max center error ",error," m")
	check(peak > 20 and absf(peak-first.height) < 0.05 and error<0.025, "predicted and actual free flight")
	check(player.global_position.y < -0.6 and player.global_position.y > -1.25, "stable waterline")
	await wait_frames(85)
	# Re-arm from the water without leaving the pool.
	level._carry_cargo(ball.get_carry_action_id())
	await wait_frames(22)
	await jump_to_water()
	await wait_frames(roundi(0.75*Engine.physics_ticks_per_second))
	check(player.water_release_ready() and player._throw_arc_visible, "preview at mid-window")
	await snap("water_aim")
	click(MOUSE_BUTTON_RIGHT)
	check(not player.water_release_ready() and player.held_two_handed == ball, "right click preserves held cargo")
	await jump_to_water()
	await wait_frames(roundi(1.5*Engine.physics_ticks_per_second)+1)
	check(not player.water_release_ready() and player.held_two_handed == ball, "retain after timeout")
	key(KEY_Q)
	await wait_frames(50)
	check(not player.is_carrying_two_handed() and absf(ball.global_position.y-water.global_position.y)<0.14 and absf(ball.linear_velocity.y)<0.25, "late release just floats")
	key(KEY_E)
	await wait_frames(24)
	check(player.held_two_handed == ball, "pick floating ball back up")
	await jump_to_water()
	player.pitch = 0.55
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down,true)
	await wait_frames(roundi(1.5*Engine.physics_ticks_per_second))
	check(player.water_release_ready() and absf(water._age-1.5)<0.0001, "inclusive final tick")
	var last: Dictionary = water.plan_release(player)
	down.pressed = false
	root.push_input(down,true)
	check(not player.is_carrying_two_handed() and ball.linear_velocity.y>20, "left release at 1.5 seconds")
	await wait_frames(90)
	check(ball.global_position.distance_to(water.path_at(last,90)) < 0.025, "pitch selects straight ascent")
	Input.action_press("move_down")
	await wait_frames(104)
	Input.action_release("move_down")
	check(player.is_on_floor() and player.global_position.y > -0.02 and player.global_position.z > 2.6, "walk out without jumping")
	await wait_frames(125)
	player.global_position = Vector3(0,0.02,3.25)
	player.pitch = -0.2
	player.velocity = Vector3.ZERO
	await wait_frames(12)
	level._carry_cargo("carry_crate::%d"%weight.get_instance_id())
	await wait_frames(23)
	player.yaw = 1.0 # Shallow angle to the bank
	await jump_to_water()
	await wait_frames(30)
	check(absf(ball.global_position.y-water.global_position.y)<0.2, "no remote launch")
	var crate_plan: Dictionary = water.plan_release(player)
	check(not crate_plan.is_empty() and crate_plan == water.plan_release(player), "same state produces identical trajectory")
	click()
	await wait_frames(55)
	var actual := weight.to_global(weight.center_of_mass)
	check(actual.distance_to(water.path_at(crate_plan,55)) < 0.035 and actual.y > 10.0, "crate mass and damping")
	completed += 1

func jump() -> void:
	var bed: Node = level.get_node("SpringMattress")
	player.global_position = Vector3(0, 1.2, -0.4)
	var high := 0.0
	for i in 183:
		await physics_frame
		high = maxf(high, player.global_position.y)
	print("chain ", bed.chain, " height ", high)
	check(bed.chain==3 and high>3.3 and high<4.4, "three rising bounces capped")
	player.set_ai_input(Vector3.RIGHT)
	await wait_frames(116)
	check(player.global_position.x>2.0 and bed.chain==0, "steer away and reset")
	player.set_ai_input(Vector3.ZERO)
	player.global_position = Vector3(0, 1.2, -0.4)
	player.velocity = Vector3.DOWN
	player.set_crouching(true)
	await wait_frames(46)
	check(player.is_on_floor() and bed.chain==0, "crouched soft landing")
	var ball: RigidBody3D = level.get_node("Ball")
	ball.global_position = Vector3(-0.9, 2.0, -0.4)
	ball.apply_throw_impulse(Vector3.DOWN*3.5)
	await wait_frames(38)
	check(ball.linear_velocity.y>0 and not ball.contact_monitor, "ball rebounds after throw")
	completed += 1

func glide() -> void:
	var tool: Node = level.get_node("Umbrella")
	await equip(tool)
	click()
	check(tool.opened, "toggle canopy")
	player.global_position = Vector3(0, 3, -1.5)
	player.velocity = Vector3.DOWN*6
	player.set_ai_input(Vector3.FORWARD)
	await wait_frames(36)
	print("glide ", player.velocity, " ", player.global_position)
	check(player.velocity.y>=-2.0 and player.global_position.z < -3.1, "glide and steer")
	await snap("canopy")
	click(MOUSE_BUTTON_RIGHT)
	check(not tool.opened, "close")
	await wait_frames(5)
	click()
	await wait_frames(2)
	check(player.velocity.y<0, "no extra altitude by spamming")
	level.get_inventory().drop_hand_item()
	check(not tool.held and player.field_tool == null and not tool.opened, "stow cancels canopy")
	completed += 1

func hook() -> void:
	var rope: Node = level.get_node("GrappleRope")
	await equip(rope)
	player.pitch = 0.39
	await wait_frames(24)
	click()
	check(rope.attached, "assisted anchor")
	player.set_ai_input(Vector3.FORWARD)
	await wait_frames(24)
	print("swing ", player.global_position, " velocity ", player.velocity)
	await snap("tether")
	check(rope.attached and player.global_position.y>0.8 and player.global_position.z<2, "real swing")
	click(MOUSE_BUTTON_RIGHT)
	check(not rope.attached and player.velocity.length()>1, "release keeps momentum")
	click()
	check(rope.attached, "reattach")
	var jump_event := InputEventAction.new()
	jump_event.action = "jump"
	jump_event.pressed = true
	level._input(jump_event)
	check(not rope.attached and player.velocity.y>=4.3, "jump away")
	player.set_ai_input(Vector3.ZERO)
	player.global_position = Vector3(3, 0.1, 2)
	player.velocity = Vector3.ZERO
	var box: RigidBody3D = level.get_node("Weight")
	await wait_frames(20)
	player.camera.look_at(box.global_position+Vector3.UP*0.2)
	click()
	check(rope.cargo == box, "target crate")
	await wait_frames(52)
	check(box.global_position.z > -1 and not rope.attached, "pull close then release")
	completed += 1

func photo() -> void:
	var cam: Node = level.get_node("PassageCamera")
	var gate: Node = level.get_node("ThroughWay")
	await equip(cam)
	click()
	check(cam.negative==gate, "photograph passage")
	level.get_inventory().swap_hands()
	check(not cam.held and player.field_tool==null and cam.negative==null, "offhand stows camera")
	level.get_inventory().swap_hands()
	check(cam.held and player.field_tool==cam, "equip camera again")
	click()
	click(MOUSE_BUTTON_RIGHT)
	check(cam.negative==null and not cam.preview.visible, "discard unused image")
	click()
	await wait_frames(5)
	if "--capture" in OS.get_cmdline_user_args():
		check(cam._image != null, "actual still")
	click()
	check(cam.negative==gate and not cam.poster.visible, "reject empty space")
	player.global_position = Vector3(0, 0.02, 6.5)
	player.yaw = PI
	player.pitch = -0.10
	await wait_frames(25)
	await snap("photo_guide")
	check(cam.preview.visible, "preview")
	click()
	check(cam.poster.visible and cam.route==gate, "paste on smart wall")
	await wait_frames(5)
	await snap("photo_print")
	var box: RigidBody3D = level.get_node("Ball")
	box.global_position = gate.destination()+Vector3.UP*0.21
	await wait_frames(5)
	player.global_position = cam.poster.to_global(Vector3(0, 0, 0.48))
	await wait_frames(3)
	check(player.global_position.z>8, "blocked exit")
	box.global_position = Vector3(3, 0.25, -10)
	player.global_position = cam.poster.to_global(Vector3(0, 0, 1.5))
	await wait_frames(4)
	player.set_ai_input(Vector3.BACK)
	await wait_frames(38)
	player.set_ai_input(Vector3.ZERO)
	print("after passage ", player.global_position, " yaw ", player.yaw)
	check(player.global_position.z < -8 and absf(wrapf(player.yaw, -PI, PI))<0.1, "walk through to far end")
	completed += 1
