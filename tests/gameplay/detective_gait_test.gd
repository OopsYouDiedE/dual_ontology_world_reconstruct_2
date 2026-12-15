extends SceneTree
## Check the game animation tree, including transitions between different clip lengths.
const Cast = preload("res://gameplay/crossing/ProductionCast.gd")
const Driver = preload("res://gameplay/player/LocomotionPoseDriver3D.gd")
const DT := 1.0 / 60.0
var failures := 0
var steps: Array[int] = []


func _initialize() -> void:
	check_gait.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func check_gait() -> void:
	var person := Node3D.new()
	root.add_child(person)
	check(Cast.attach_hero(person,"whitebox"), "default player")
	var actor: CharacterAnimator = person.get_meta("character_animator")
	var rig := actor._skeleton
	var left := rig.find_bone("mixamorig_LeftFoot")
	var right := rig.find_bone("mixamorig_RightFoot")
	var wrist := rig.find_bone("mixamorig_LeftHand")
	var right_wrist := rig.find_bone("mixamorig_RightHand")
	var elbow := rig.find_bone("mixamorig_LeftForeArm")
	var right_elbow := rig.find_bone("mixamorig_RightForeArm")
	var other := Node3D.new()
	root.add_child(other)
	check(Cast.attach_hero(other,"hale"), "load shared controller")
	var second: CharacterAnimator = other.get_meta("character_animator")
	check(not second.has_stride_curve(), "detective overrides leaked into Hale")
	check(actor.has_stride_curve() and actor._anim.get_animation_list().size() == 31, "clip bank")
	var driver := Driver.new()
	person.add_child(driver)
	driver.footstep.connect(func(side: int, _speed: float) -> void: steps.append(side))
	actor._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var previous := Vector3.ZERO
	for speed: float in [0.0, 1.12, 1.85, 2.5, 3.4, 1.85, 0.0]:
		var contact: Array[float] = []
		var peak := 0.0
		var counter_swing := 0.0
		var wrist_min := INF
		var wrist_max := 0.0
		var elbow_max := 0.0
		steps.clear()
		for frame in 180:
			actor.drive_locomotion(speed, DT)
			actor._tree.advance(DT)
			rig.force_update_all_bone_transforms()
			var phase := actor.stride_phase()
			var pos := rig.get_bone_global_pose(left).origin
			var step_count := steps.size()
			driver.update_motion(Vector3.FORWARD*speed,0.0,true,0.0,DT,phase)
			if steps.size() > step_count:
				check(steps.back() == int(phase*2.0) % 2, "footstep phase")
			for key in ["walk_formal","run","sprint"]:
				var p := float(actor._tree.get("parameters/loco/"+key+"/current_position"))
				check(absf(wrapf(p-phase,-0.5,0.5)) < 0.001, "phase drift "+key)
			if frame >= 60:
				peak = maxf(peak,pos.y)
				if pos.y < 0.070 and previous.y < 0.070:
					contact.append((previous.z-pos.z)/DT)
				var lead := pos.z-rig.get_bone_global_pose(right).origin.z
				var hand := rig.get_bone_global_pose(wrist).origin
				counter_swing += lead*hand.z
				var span := hand.x-rig.get_bone_global_pose(right_wrist).origin.x
				wrist_min = minf(wrist_min,span)
				wrist_max = maxf(wrist_max,span)
				var elbows := rig.get_bone_global_pose(elbow).origin.x-rig.get_bone_global_pose(right_elbow).origin.x
				elbow_max = maxf(elbow_max,elbows)
			previous = pos
		contact.sort()
		check(contact.size() >= 8, "no flat support")
		if contact.is_empty():
			continue
		var median: float = contact[contact.size()/2]
		check(absf(median-speed)<0.055,"stance velocity")
		if speed < 2.0:
			check(elbow_max < 0.46, "elbows held too far out")
			check(wrist_min > 0.39 and wrist_max < 0.47, "wrist spacing")
			if speed > 0.0:
				check(wrist_max-wrist_min > 0.02, "arms stuck in parallel planes")
		if speed > 0:
			check(counter_swing < 0.0,"leg and arm should oppose")
			check(steps.size() >= 4 and steps.size() <= 10,"cadence")
			for i in range(1,steps.size()):
				check(steps[i-1] != steps[i], "same foot twice")
			check(peak < (0.20 if speed < 2.0 else 0.36),"excessive heel lift")
		else:
			check(steps.is_empty() and peak<0.075,"unstable idle")
		print("Speed %.2f m/s, stance %.3f, peak ankle %.3f, contacts %s" % [speed,median,peak,steps])
	print("Detective gait 1260 samples, failures=",failures)
	quit(1 if failures else 0)
