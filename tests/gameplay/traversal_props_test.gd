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
	check(peak>1.15 and peak<1.80 and pad.last_launch_speed<=pad.launch_limit, "lossy transfer from damped 8 kg crate")
	await wait_frames(280)
	check(maxf(ball.linear_velocity.length(),box.linear_velocity.length())<0.12 and pad.pulse == 0.0, "passive loads come to rest")
	# Jump onto the opposite end after the previous weight has settled.
	player.global_position = Vector3(2.32, 1.9, 0) # clear the resting ball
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
	var tossed_peak := 0.0
	for i in 60:
		await physics_frame
		tossed_peak = maxf(tossed_peak, ball.global_position.y)
	check(not player.is_carrying_two_handed() and tossed_peak > 0.85 and tossed_peak < 1.7, "spinning throw transfers its downward motion")
	completed += 1

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)

func back_to_platform() -> void:
	player.global_position = Vector3(0, 2.95, 3.25)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	await wait_frames(12)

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
	check(absf(player.jump_takeoff_y-water.global_position.y-3.0) < 0.003, "3m threshold measured at takeoff")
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
	# Neither a water hop nor a low bank jump can prime another release.
	level._carry_cargo(ball.get_carry_action_id())
	await wait_frames(22)
	key(KEY_SPACE)
	await wait_frames(88)
	check(not player.water_release_ready() and water._immersed, "water hop below minimum")
	player.global_position = Vector3(3.75,0.02,0)
	player.velocity = Vector3.ZERO
	player.yaw = PI/2
	await wait_frames(14)
	key(KEY_SPACE)
	await wait_frames(65)
	check(water._immersed and not player.water_release_ready(), "bank jump below minimum")
	await back_to_platform()
	water.minimum_drop_m = 3.01
	key(KEY_SPACE)
	await wait_frames(77)
	check(water._immersed and not player.water_release_ready(), "a jump apex above the threshold cannot make up a 1cm deficit")
	water.minimum_drop_m = 3.0
	await back_to_platform()
	await jump_to_water()
	await wait_frames(roundi(0.75*Engine.physics_ticks_per_second))
	check(player.water_release_ready() and player._throw_arc_visible, "preview at mid-window")
	await snap("water_aim")
	click(MOUSE_BUTTON_RIGHT)
	check(not player.water_release_ready() and player.held_two_handed == ball, "right click preserves held cargo")
	await back_to_platform()
	await jump_to_water()
	await wait_frames(roundi(1.5*Engine.physics_ticks_per_second)+1)
	check(not player.water_release_ready() and player.held_two_handed == ball, "retain after timeout")
	key(KEY_Q)
	await wait_frames(50)
	check(not player.is_carrying_two_handed() and absf(ball.global_position.y-water.global_position.y)<0.14 and absf(ball.linear_velocity.y)<0.25, "late release just floats")
	key(KEY_E)
	await wait_frames(24)
	check(player.held_two_handed == ball, "pick floating ball back up")
	await back_to_platform()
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
	player.yaw = -PI/2
	Input.action_press("move_up")
	await wait_frames(158)
	Input.action_release("move_up")
	check(player.is_on_floor() and player.global_position.y > -0.02 and player.global_position.x > 3.1, "walk out without jumping")
	await wait_frames(125)
	await back_to_platform()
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
	await wait_frames(18)
	var hands := player._carry_hands
	var knees: Array[Vector3] = []
	var feet: Array[Vector3] = []
	var sample := func():
		var skel := hands.get_skeleton()
		var frame := player.facing.global_basis.inverse()*skel.global_basis
		for chain in hands._legs:
			if not chain.has(-1):
				var hip := skel.get_bone_global_pose(chain[0]).origin
				var knee := skel.get_bone_global_pose(chain[1]).origin
				var foot := skel.get_bone_global_pose(chain[2]).origin
				knees.append(frame*(knee-hip))
				feet.append(frame*(foot-knee))
	hands.modification_processed.connect(sample)
	await wait_frames(18)
	hands.modification_processed.disconnect(sample)
	var motion := 0.0
	for i in range(2, feet.size()):
		motion = maxf(motion, maxf(feet[i].distance_to(feet[i%2]), knees[i].distance_to(knees[i%2])))
	print("Glide leg samples ", feet.size(), ", peak deviation ", motion)
	check(feet.size() >= 12 and motion < 0.015 and feet[0].z > 0.04 and feet[1].z > 0.04, "legs trail without cycling")
	print("glide ", player.velocity, " ", player.global_position)
	check(player.velocity.y>=-2.0 and player.global_position.z < -3.1, "glide and steer")
	check(player._carry_hands._suspension > 0.99, "glide pose reaches full weight")
	await snap("canopy")
	click(MOUSE_BUTTON_RIGHT)
	check(not tool.opened, "close")
	await wait_frames(5)
	click()
	await wait_frames(2)
	check(player.velocity.y<0, "no extra altitude by spamming")
	level.get_inventory().drop_hand_item()
	check(not tool.held and player.field_tool == null and not tool.opened, "stow cancels canopy")
	await wait_frames(14)
	check(hands._suspension == 0 and not hands.gliding, "release glide pose")
	completed += 1

func hook() -> void:
	var rope: Node = level.get_node("GrappleRope")
	await equip(rope)
	player.pitch = 0.39
	await wait_frames(24)
	var pipe: Node = level.get_node("OverheadPipe")
	check(rope.target().get("node") == pipe, "aim at the visible pipe")
	click()
	check(not rope.attached and rope.phase == rope.Phase.CASTING, "hook has a flight time")
	await wait_frames(42)
	check(rope.attached and rope._endpoint == pipe, "contact with the pipe")
	player.set_ai_input(Vector3.FORWARD)
	await wait_frames(24)
	print("swing ", player.global_position, " velocity ", player.velocity)
	await snap("tether")
	check(rope.attached and player.global_position.y>0.8 and player.global_position.z<2, "real swing")
	click(MOUSE_BUTTON_RIGHT)
	check(not rope.attached and player.velocity.length()>1, "release keeps momentum")
	player.set_ai_input(Vector3.ZERO)
	await wait_frames(36)
	player.global_position = Vector3(0, 0.02, 3.2)
	player.velocity = Vector3.ZERO
	await wait_frames(20)
	click()
	await wait_frames(38)
	check(rope.attached, "reattach")
	var jump_event := InputEventAction.new()
	jump_event.action = "jump"
	jump_event.pressed = true
	root.push_input(jump_event, true)
	check(not rope.attached and player.velocity.y>=4.3, "jump away")
	await wait_frames(38)
	player.global_position = Vector3(3, 0.1, 2)
	player.velocity = Vector3.ZERO
	var box: RigidBody3D = level.get_node("Weight")
	await wait_frames(20)
	player.camera.look_at(box.global_position+Vector3.UP*0.2)
	click()
	await wait_frames(28)
	check(rope.cargo == box, "target crate")
	await wait_frames(65)
	check(box.global_position.z > -1 and rope.attached, "pull close and keep the clip attached")
	click()
	check(not rope.attached and not rope.cargo, "second click releases cargo")
	await wait_frames(18)
	check(rope.phase == rope.Phase.READY, "hook is stowed")
	completed += 1

func photo() -> void:
	var cam: Node = level.get_node("PassageCamera")
	await equip(cam)
	click()
	check(cam.negative != null and cam.negative.objects.size()==3 and cam.negative.walls.size()==2, "photograph passage and contents")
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
	check(cam.negative != null and cam.room == null, "reject empty space")
	var original: RigidBody3D = level.get_node("Ball")
	var lamp: DeskLamp = level.get_node("PhotoLamp")
	lamp.toggle()
	original.freeze = true
	original.global_position = Vector3(0, 0.24, 12)
	player.global_position = Vector3(0, 0.02, 6.5)
	player.yaw = PI
	player.pitch = -0.10
	await wait_frames(25)
	click()
	check(cam.negative != null and cam.room == null, "blocked copy retains negative")
	original.global_position = Vector3(3, 0.22, -10)
	original.freeze = false
	original.linear_velocity = Vector3.ZERO
	await wait_frames(6)
	await snap("photo_guide")
	check(cam.preview.visible, "preview")
	click()
	check(cam.room != null and cam.negative == null, "develop physical space on smart wall")
	if not cam.room:
		return
	await wait_frames(12)
	await snap("photo_print")
	var copy: RigidBody3D = cam.room.get_node("Ball")
	var light: DeskLamp = cam.room.get_node("PhotoLamp")
	check(copy != original and cam.room.to_local(copy.global_position).distance_to(Vector3(0.45,0.2,-2))<0.07, "copy retains shutter position")
	check(light.is_on and not lamp.is_on, "shutter keeps original light state")
	check(get_nodes_in_group("photo_passage").size() == 1, "no recursive capture")
	player.global_position = cam.room.to_global(Vector3(0, 0.02, 1.5))
	await wait_frames(4)
	player.set_ai_input(Vector3.BACK)
	var walked := true
	for i in 80:
		var last := player.global_position
		await physics_frame
		walked = walked and player.global_position.distance_to(last) < 0.25
		if cam.room.to_local(player.global_position).z < -0.95:
			break
	player.clear_ai_input()
	await wait_frames(8)
	print("inside copy ", cam.room.to_local(player.global_position))
	check(walked and player.global_position.z>10.8 and player.is_on_floor(), "walk into copy without teleport")
	await snap("photo_inside")
	level.runtime.refresh_interactions()
	key(KEY_E)
	await wait_frames(10)
	check(player.held_two_handed==copy and not original.freeze, "E takes copied ball independently")
	player.yaw = 0.0
	Input.action_press("move_up")
	await wait_frames(68)
	Input.action_release("move_up")
	await wait_frames(8)
	check(player.held_two_handed==copy and copy.global_position.z<9.9, "walk back out with the replica")
	player.yaw = PI
	key(KEY_Q)
	await wait_frames(16)
	player.global_position = cam.room.to_global(Vector3(0.45, 0.02, -2.62))
	player.pitch = -0.5
	await wait_frames(24)
	level.runtime.refresh_interactions()
	key(KEY_E)
	await wait_frames(4)
	check(not light.is_on and not lamp.is_on, "operate lamp in copy")
	light.toggle()
	check(light.is_on and not lamp.is_on, "independent lamp")
	completed += 1
