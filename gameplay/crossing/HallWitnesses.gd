extends Node3D
## Public Hall residents & teammates:
## - Continuous velocity-tracked locomotion via CharacterAnimator (no overlapping 0.25s Tween jerks)
## - Shortest-arc exponential yaw turning (fixes ±PI 360° reverse spin)
## - Natural Neck+Head LookAt toward the player when approached; body only turns past ~42°
## - Proximity-faded nameplates and first-person camera anti-clipping fade

const Cast := preload("Roster.gd")
const ACK_RANGE := 3.8
const BODY_TURN_THRESHOLD := 0.74  # ~42 deg: head looks first, body turns only if wider

var actors := {}
var _tags := {}
var _targets := {}
var _speeds := {}
var _using := {}
var _moving := {}

func sync(rows: Dictionary, step_seconds: float) -> Array[Dictionary]:
	var targets: Array[Dictionary] = []
	for id: String in rows:
		var cell: Vector2i = rows[id].cell
		var at := Vector3(cell.x + .5, 0, cell.y + .5)
		if not actors.has(id):
			var actor := Node3D.new()
			add_child(actor)
			actor.position = at
			Cast.attach(actor, id)
			var tag := Label3D.new()
			tag.text = id
			tag.modulate = Color("ecdbb9")
			tag.pixel_size = .002
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			actor.add_child(tag)
			tag.position.y = 1.92
			actors[id] = actor
			_tags[id] = tag
			_targets[id] = at
			_speeds[id] = 1.4
		var actor: Node3D = actors[id]
		var prev_target: Vector3 = _targets.get(id, actor.position)
		_targets[id] = at
		_using[id] = (rows[id].status == &"using_object")
		var step_dist := actor.position.distance_to(at)
		if step_seconds <= 0.0:
			actor.position = at
			_moving[id] = false
			var anim := actor.get_meta("character_animator", null) as CharacterAnimator
			if anim != null:
				anim.drive_locomotion(0.0, 0.016)
				if _using[id]:
					anim.set_pose(&"interact")
				else:
					anim.clear_pose()
		else:
			_moving[id] = step_dist > 0.06
			# Natural walking speed matched to cell step without frantic sprinting
			var desired_speed := clampf(step_dist / maxf(step_seconds, 0.15), 1.05, 2.8)
			_speeds[id] = lerpf(float(_speeds.get(id, 1.4)), desired_speed, 0.45)
			if prev_target.distance_squared_to(at) > 0.04 and step_dist < 0.06:
				_moving[id] = false
		targets.append({"kind": "witness", "id": id, "label": id, "position": actor.position})
	return targets

## Continuous locomotion, shortest-arc turning, LookAt gaze, nameplate fade & camera anti-clip.
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var has_cam := camera != null
	var cam_pos := camera.global_position if has_cam else Vector3.ZERO

	for id: String in actors:
		var actor: Node3D = actors[id]
		var anim := actor.get_meta("character_animator", null) as CharacterAnimator
		var target: Vector3 = _targets.get(id, actor.position)
		var flat := Vector3(target.x - actor.position.x, 0.0, target.z - actor.position.z)
		var dist := flat.length()
		var real_speed := 0.0

		if dist > 0.04:
			_moving[id] = true
			var max_spd := clampf(float(_speeds.get(id, 1.5)), 1.0, 3.0)
			# Smooth arrival easing instead of abrupt stop-start
			var step_spd := minf(max_spd, maxf(0.45, dist * 4.2))
			var step := minf(dist, step_spd * delta)
			var dir := flat / dist
			actor.position += dir * step
			real_speed = step / maxf(delta, 0.0001)
			var move_yaw := atan2(dir.x, dir.z)
			actor.rotation.y = lerp_angle(actor.rotation.y, move_yaw, 1.0 - exp(-9.0 * delta))
		else:
			_moving[id] = false

		if anim != null:
			anim.drive_locomotion(real_speed, delta)
			if real_speed < 0.15 and bool(_using.get(id, false)):
				anim.set_pose(&"interact")
			elif real_speed >= 0.15 or not bool(_using.get(id, false)):
				anim.clear_pose()

		if not has_cam:
			continue

		var local_eye := actor.to_local(cam_pos)
		var flat_d2 := Vector2(local_eye.x, local_eye.z).length_squared()
		actor.visible = not (local_eye.y > 0.0 and local_eye.y < 2.1 and flat_d2 < 0.16)

		var cam_dist := Vector2(cam_pos.x - actor.position.x, cam_pos.z - actor.position.z).length()
		if not bool(_moving.get(id, false)) and cam_dist < ACK_RANGE and cam_dist > 0.35:
			if anim != null:
				anim.set_look_target(cam_pos)
			var want_yaw := atan2(cam_pos.x - actor.position.x, cam_pos.z - actor.position.z)
			var yaw_diff := absf(angle_difference(actor.rotation.y, want_yaw))
			if yaw_diff > BODY_TURN_THRESHOLD:
				actor.rotation.y = lerp_angle(actor.rotation.y, want_yaw, 1.0 - exp(-3.8 * delta))
		elif anim != null:
			anim.clear_look_target()

		var tag := _tags.get(id) as Label3D
		if is_instance_valid(tag):
			tag.modulate.a = clampf(1.0 - smoothstep(3.8, 8.2, cam_dist), 0.12, 0.95)
