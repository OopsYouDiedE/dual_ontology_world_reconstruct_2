extends SceneTree
## Bake original in-place gait cycles on the controller's actual bind lengths.
## The skeleton faces +Z. Distances are metres, joint angles below are degrees.
const SOURCE = "res://assets/characters/animations/whitebox_controller_anims.glb"
const TARGET = "res://assets/characters/animations/DetectiveGait.res"
const FRAMES = 72
var skel: Skeleton3D
var ids := {}
var rest := {}
var pose := {}
var hip := Vector3.ZERO
var library := AnimationLibrary.new()


func _initialize() -> void:
	var source := load(SOURCE).instantiate() as Node3D
	skel = source.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		var key := String(skel.get_bone_name(i)).trim_prefix("mixamorig_")
		ids[key] = i
		rest[key] = skel.get_bone_global_rest(i)
	bake("idle", 3.8, 0.0, 0.0)
	bake("walk_formal", 1.12, 1.12, 0.0)
	bake("walk", 0.82, 1.85, 0.0)
	bake("run", 0.74, 2.50, 0.55)
	bake("sprint", 0.66, 3.40, 1.0)
	source.free()
	var err := ResourceSaver.save(library, TARGET, ResourceSaver.FLAG_COMPRESS)
	print("Detective gait library ", library.get_animation_list(), " save ", err)
	quit(err)


func rest_offset(a: String, b: String) -> Vector3:
	return rest[b].origin - rest[a].origin


func angles(pitch: float, yaw: float, roll: float) -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, roll) * (PI / 180.0))


func aim(bone: String, child: String, direction: Vector3) -> Basis:
	return Basis(Quaternion(rest_offset(bone, child).normalized(), direction.normalized()))


func hermite(a: float, b: float, start: float, end: float, t: float) -> float:
	return lerpf(a, b, t*t*(3.0-2.0*t)) + t*(1.0-t)*((1.0-t)*start-t*end)


# Ankle position, heel roll and toe bend. In stance the shoe travels backward
# at the exact reference speed. The last part rolls over the ball of the foot.
func step(t: float, stride: float, run: float) -> Vector4:
	var running := run > 0.0
	var slow := stride < 1.4
	var stance := 0.36-0.06*run if running else (0.60 if slow else 0.56)
	var strike := 0.149+0.028*run if running else (0.218 if slow else 0.280)
	var pitch := 7.0 if running else 13.0
	var push := 39.0+9.0*run if running else (33.0 if slow else 42.0)
	var ankle := 0.067
	if t <= stance:
		var heel := pitch * (1.0-smoothstep(0.0, 0.095, t))
		var toe := push * smoothstep(stance*(0.49 if running else 0.59), stance+0.026, t)
		var roll := deg_to_rad(toe-heel)
		var pivot := 0.163 if roll > 0.0 else -0.043
		var lift := pivot*sin(roll) + ankle*(cos(roll)-1.0)
		var shift := pivot*(1.0-cos(roll)) + ankle*sin(roll)
		return Vector4(strike-t*stride+shift, ankle+lift, toe-heel, -toe*0.76)
	# Smoothly recover from toe-off, pass close to the floor, then reach
	# the next heel strike with the correct backwards velocity.
	var a := step(stance, stride, run)
	var u := (t-stance)/(1.0-stance)
	var past := 0.29 if running else 0.16
	var reach := 0.83
	var rear := a.x - (0.115 if running else 0.022)
	var apex := 0.193+run*0.143 if running else (0.16 if slow else 0.174)
	var peak := 53.0+run*16.0 if running else (32.0 if slow else 40.0)
	var z: float
	var h: float
	var x: float
	if u < past:
		var k := u/past
		z = hermite(a.x, rear, -stride*(1.0-stance)*past*0.74, 0.0, k)
		h = lerpf(a.y, apex, smoothstep(0.0, 1.0, k))
		x = lerpf(a.z, peak, smoothstep(0.0, 1.0, k))
	elif u < reach:
		var k := (u-past)/(reach-past)
		z = hermite(rear, strike+stride*(1.0-stance)*0.093, 0.0, 0.0, k)
		h = lerpf(apex, 0.119 if running else 0.108, smoothstep(0.0, 0.87, k))
		x = lerpf(peak, -pitch, smoothstep(0.02, 0.99, k))
	else:
		var k := (u-reach)/(1.0-reach)
		z = hermite(strike+stride*(1.0-stance)*0.093, strike+ankle*sin(deg_to_rad(-pitch))-0.043*(1.0-cos(deg_to_rad(pitch))), 0.0, -stride*(1.0-stance)*(1.0-reach), k)
		h = lerpf(0.119 if running else 0.108, step(0.0,stride,run).y, smoothstep(0.0, 1.0, k))
		x = -pitch
	return Vector4(z, h, x, a.w*(1.0-smoothstep(0.0, 0.38, u)))


func solve_leg(side: String, sign_x: float, ankle: Vector3, foot: Vector4) -> void:
	var thigh := side+"UpLeg"
	var shin := side+"Leg"
	var boot := side+"Foot"
	var start: Vector3 = hip + pose.Hips * rest_offset("Hips", thigh)
	var axis := (ankle-start).normalized()
	var a := rest_offset(thigh, shin).length()
	var b := rest_offset(shin, boot).length()
	var d := minf(ankle.distance_to(start), a+b-0.001)
	var along := (d*d+a*a-b*b)/(2.0*d)
	var pole := Vector3(sign_x*0.10, 0, 1).slide(axis).normalized()
	var knee := start + axis*along + pole*sqrt(maxf(0.0,a*a-along*along))
	pose[thigh] = aim(thigh, shin, knee-start)
	pose[shin] = aim(shin, boot, start+axis*d-knee)
	pose[boot] = angles(foot.z, sign_x*5.0, 0.0)
	pose[side+"ToeBase"] = angles(foot.z+foot.w, sign_x*5.0, 0.0)


func sample(t: float, stride: float, run: float) -> void:
	var idle := stride == 0.0
	var slow := stride < 1.4
	var phase := TAU*t
	var swing := cos(phase-0.18)
	var sway := sin(phase-0.17)
	var incline := 1.0 if idle else 2.0+7.0*run
	var yaw := 1.8*sin(phase) if idle else (4.0+2.5*run)*swing
	var bank := 0.45 if idle else 1.45*sway
	var breath := sin(phase) if idle else 0.0
	hip = Vector3(0.006+breath*0.003, 0.912+breath*0.002, 0.012)
	if not idle:
		hip.x = (0.023-0.012*run)*sway
		hip.y = 0.893-(0.013 if slow else 0.021)*cos(phase*2.0-0.34)
		if run > 0.0:
			hip.y = 0.852-0.009*run-(0.028+0.014*run)*cos(phase*2.0-1.84)
	pose.Hips = angles(incline*0.28, -yaw, -bank)
	pose.Spine = angles(incline*0.67, -yaw*0.35, -bank*0.3)
	pose.Spine1 = angles(incline, yaw*0.34, bank*0.5)
	pose.Spine2 = angles(incline-0.55*breath, yaw*0.92, bank)
	pose.Neck = angles(incline*0.51, yaw*0.3, bank*0.4)
	pose.Head = angles(0.8+run*1.7+breath*0.23, yaw*0.11, 0.2*bank)
	var feet := []
	for sign_x: float in [1.0,-1.0]:
		var side := "Left" if sign_x > 0.0 else "Right"
		var foot := Vector4(-0.06+0.067*sign_x,0.067,0,0) if idle else step(fposmod(t+(0.5 if sign_x < 0 else 0.0),1.0),stride,run)
		var width := 0.125 if idle else 0.098-0.027*run
		var ankle := Vector3(sign_x*width,foot.y,foot.x)
		var offset: Vector3 = pose.Hips * rest_offset("Hips",side+"UpLeg")
		var dist := (ankle-hip-offset) * Vector3(1,0,1)
		var length := rest_offset(side+"UpLeg",side+"Leg").length()+rest_offset(side+"Leg",side+"Foot").length()-0.003
		var limit := foot.y-offset.y+sqrt(maxf(0.0,length*length-dist.length_squared()))
		# Soft minimum keeps a little knee flexion even on the longest step.
		var overlap := maxf(0.0,0.024-absf(limit-hip.y))
		hip.y = minf(hip.y,limit)-overlap*overlap/0.096
		feet.append([side,sign_x,ankle,foot])
		var drive := -sign_x*cos(phase-0.23)
		var upper := -7.5+breath if idle else -10.0-25.0*run+drive*((12.0 if slow else 18.0)+11.0*run)
		var elbow := 16.0 if idle else 20.0+67.0*run+drive*(4.0+4.0*run)
		var lower := upper+elbow
		var arm := side+"Arm"
		var fore := side+"ForeArm"
		var hand := side+"Hand"
		pose[side+"Shoulder"] = pose.Spine2
		# The elbow hangs near the side seam. Clear the hip on the pass,
		# then swing the wrist inwards once it is in front of the thigh.
		var front := 0.0 if idle else smoothstep(-0.05, 1.0, drive)
		var rear := 0.0 if idle else smoothstep(0.08, 1.0, -drive)
		var out := 0.098+0.066*run+0.026*rear-0.026*front
		var reach := angles(-upper,0,0)*Vector3.DOWN
		reach.x = sign_x*out
		var lift := angles(-lower,0,0)*Vector3.DOWN
		var across := (0.119 if slow else 0.177)+0.11*run
		lift.x = sign_x*(0.026-0.039*run-across*front+0.035*rear*run)
		pose[arm] = aim(arm,fore,reach)
		pose[fore] = aim(fore,hand,lift)
		var relax := 4.0+front*1.8+run*rear*5.0
		pose[hand] = angles(-6.0-6.0*run,-sign_x*4.0,sign_x*relax)*pose[fore]
	for item in feet:
		solve_leg(item[0],item[1],item[2],item[3])


func bake(key: String, duration: float, speed: float, run: float) -> void:
	var clip := Animation.new()
	clip.resource_name = key
	clip.length = duration
	clip.loop_mode = Animation.LOOP_LINEAR
	clip.set_meta("stride_m",duration*speed)
	var root_track := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(root_track, "whitebox_rig/Skeleton3D:mixamorig_Hips")
	var tracks := {}
	for i in range(FRAMES+1):
		var time := duration*i/FRAMES
		sample(float(i)/FRAMES, duration*speed, run)
		clip.position_track_insert_key(root_track,time,hip)
		for k: String in pose:
			var j: int = ids[k]
			if i == 0:
				tracks[k] = clip.add_track(Animation.TYPE_ROTATION_3D)
				clip.track_set_path(tracks[k], "whitebox_rig/Skeleton3D:"+skel.get_bone_name(j))
			var basis: Basis = pose[k]*rest[k].basis
			var parent := skel.get_bone_parent(j)
			if parent >= 0:
				var p := String(skel.get_bone_name(parent)).trim_prefix("mixamorig_")
				basis = (pose[p]*rest[p].basis).inverse()*basis
			clip.rotation_track_insert_key(tracks[k],time,basis.orthonormalized().get_rotation_quaternion())
	library.add_animation(key,clip)
