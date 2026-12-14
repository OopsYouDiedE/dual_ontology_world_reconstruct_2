extends "res://tests/gameplay/gallery_fixture.gd"
## Generate approach angles around collision seams, then push, reverse and try
## lateral escape without fast travel or the jump button during each attempt.
var rng := RandomNumberGenerator.new()
var clearance := PhysicsShapeQueryParameters3D.new()
var attempts := 0
var lateral := 0


func _exercise() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = player.movement.capsule_radius + 0.025
	capsule.height = player.movement.capsule_height
	clearance.shape = capsule
	clearance.collision_mask = 5
	clearance.exclude = [player.get_rid()]
	rng.seed = 833517
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--contact-seed="):
			rng.seed = int(arg.get_slice("=",1))
	# Previously reproducible on the outside edge of the landing platform.
	for sample in [
		Vector3(-5.092885,6.739,29.35084), Vector3(-4.784353,6.990,28.9221),
		Vector3(-11.02884,3.886,26.3826), Vector3(-11.07946,5.142,27.99506),
		Vector3(-11.08998,5.320,28.25726)]:
		await _rush(Vector3(sample.x,0,sample.z),sample.y,31)
	for center in [
		Vector3(-9.7,0,18.5), Vector3(-8.65,0,18.5), Vector3(-8,0,21),
		Vector3(-10,0,24.65), Vector3(-6,0,27.5), Vector3(-10,0,27.5),
		Vector3(1.4,0,22), Vector3(-1.4,0,22), Vector3(3,0,-43.5),
		Vector3(8,0,-11.55), Vector3(7.6,0,-9), Vector3(-6.2,0,-22),
		Vector3(-6.6,0,-24.8), Vector3(-7.7,0,-34.6), Vector3(8,0,28.8)]:
		var phase := rng.randf_range(0,TAU)
		for i in 5:
			var yaw := phase + TAU*i/5.0
			var origin: Vector3 = center + Vector3.BACK.rotated(Vector3.UP,yaw)*rng.randf_range(1.0,2.1)
			clearance.transform.origin = origin + Vector3.UP*(capsule.height*0.5+0.05)
			var space := player.get_world_3d().direct_space_state
			if not space.intersect_shape(clearance,1).is_empty():
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3.UP*0.12,origin+Vector3.DOWN*0.12,1)):
				continue
			# A one-sided surface can return no overlaps when a query is
			# already inside it. Only start on exposed ground.
			var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3.UP*2.2,origin+Vector3.UP*0.06,1))
			if top or space.intersect_ray(PhysicsRayQueryParameters3D.create(origin+Vector3.LEFT*0.35+Vector3.UP,origin+Vector3.RIGHT*0.35+Vector3.UP,1)):
				continue
			await _rush(origin,yaw)
	print("contact seed ",rng.seed," approaches ",attempts," needed lateral ",lateral)
	check(attempts >= 30,"sample enough valid starts")
	finished = true


func _rush(origin: Vector3, yaw: float, ticks := 0) -> void:
	attempts += 1
	player.fast_travel_to(origin+Vector3.UP*0.04,yaw,-0.24)
	await wait_frames(5)
	Input.action_press("rogue_sprint")
	Input.action_press("move_up")
	await wait_frames(ticks if ticks else rng.randi_range(24,43))
	Input.action_release("move_up")
	Input.action_release("rogue_sprint")
	var contact := player.global_position
	if contact.z > 27.52 and absf(contact.x+8.0) < 2.20:
		check(contact.y > 1.45, "cannot pass through landing wall from %s to %s" % [origin,contact])
	var distance := 0.0
	for action in [&"move_down",&"move_left",&"move_right",&"move_up"]:
		Input.action_press(action)
		for i in 25:
			await physics_frame
			var delta := player.global_position-contact
			distance = maxf(distance,Vector2(delta.x,delta.z).length())
		Input.action_release(action)
		if distance > 0.37:
			break
		if action == &"move_down":
			lateral += 1
	check(distance > 0.37 and player.global_position.y > -2.0, "seed %d start %s yaw %.3f contact %s end %s" % [rng.seed,origin,yaw,contact,player.global_position])
