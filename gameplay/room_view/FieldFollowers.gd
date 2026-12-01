extends Node3D
## Companion follower presentation powered by CharacterAnimator:
## - Breadcrumb trail following with smooth arrival damping & foot-speed matched BlendSpace1D
## - Shortest-arc exponential yaw interpolation (lerp_angle)
## - Personal-space sidestepping when the captain approaches
## - Social gaze awareness: Neck+Head LookAt first, body turns gently only if wider
## - Proximity-faded nameplates to keep the world clean at distance

const Visual := preload("res://gameplay/crossing/Roster.gd")
const STEP := 0.15
const PERSONAL_SPACE := 0.95
const GAZE_RANGE := 5.2
const BODY_TURN_THRESHOLD := 0.72

var captain: CharacterBody3D
var _model: Callable
var _actors := {}
var _tags := {}
var _rehearsal := {}
var _rehearsal_time := 0.0
var _trail: Array[Vector3] = []

func setup(player: CharacterBody3D, starting_points: Array[Vector3], model := Callable()) -> void:
	captain = player
	_model = model
	_trail.assign([player.position])
	for point in starting_points:
		var old := _trail.back() as Vector3
		var count := maxi(1, ceili(old.distance_to(point) / STEP))
		for i in range(1, count + 1):
			_trail.append(old.lerp(point, float(i) / count))

func sync(names: Array) -> void:
	for id in _actors.keys():
		if not names.has(id):
			_actors[id].queue_free()
			_actors.erase(id)
			_tags.erase(id)
	for i in names.size():
		var id: String = names[i]
		if _actors.has(id):
			continue
		var actor := Node3D.new()
		add_child(actor)
		actor.position = _slot(i)
		if _model.is_valid():
			_model.call(actor, id)
		else:
			Visual.attach(actor, id)
		var label := Label3D.new()
		label.text = id
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = 2.02
		label.pixel_size = 0.0022
		label.modulate = Color("eed4a4")
		actor.add_child(label)
		_actors[id] = actor
		_tags[id] = label

func rehearse(docks: Dictionary) -> void:
	_rehearsal = docks
	_rehearsal_time = .78

func _slot(index: int) -> Vector3:
	return _trail[mini((index + 1) * 7, _trail.size() - 1)]

func _smooth_turn_toward(actor: Node3D, look_pos: Vector3, delta: float, rate: float = 8.5) -> void:
	var flat := Vector2(look_pos.x - actor.position.x, look_pos.z - actor.position.z)
	if flat.length_squared() < 0.001:
		return
	var target_yaw := atan2(flat.x, flat.y)
	actor.rotation.y = lerp_angle(actor.rotation.y, target_yaw, 1.0 - exp(-rate * delta))

func _physics_process(delta: float) -> void:
	if not is_instance_valid(captain) or _trail.is_empty():
		return
	if captain.position.distance_to(_trail[0]) > 4.0:
		_trail.assign([captain.position])
	if captain.position.distance_to(_trail[0]) >= STEP:
		_trail.push_front(captain.position)
		if _trail.size() > 30:
			_trail.pop_back()
	_rehearsal_time = maxf(0.0, _rehearsal_time - delta)
	var captain_eye := captain.global_position + Vector3(0.0, 1.55, 0.0)
	var index := 0
	for id in _actors:
		var actor: Node3D = _actors[id]
		var anim := actor.get_meta("character_animator", null) as CharacterAnimator
		var target: Vector3 = _rehearsal[id] if _rehearsal_time > 0.0 and _rehearsal.has(id) else _slot(index)
		index += 1

		var to_actor := Vector3(actor.position.x - captain.position.x, 0.0, actor.position.z - captain.position.z)
		var cap_dist := to_actor.length()
		if cap_dist < PERSONAL_SPACE and cap_dist > 0.01 and _rehearsal_time <= 0.0:
			var push := to_actor.normalized() * (PERSONAL_SPACE - cap_dist) * 1.15
			target += push

		actor.visible = cap_dist > 0.36
		var dist := actor.position.distance_to(target)
		var moving := dist > 0.055
		var real_speed := 0.0
		if moving:
			_smooth_turn_toward(actor, target, delta, 9.5)
			var speed := clampf(dist * 3.8, 0.75, 4.6)
			var prev := actor.position
			actor.position = actor.position.move_toward(target, speed * delta)
			real_speed = Vector2(actor.position.x - prev.x, actor.position.z - prev.z).length() / maxf(delta, 0.0001)
			if anim != null:
				anim.clear_look_target()
		elif cap_dist < GAZE_RANGE:
			if anim != null:
				anim.set_look_target(captain_eye)
			var want_yaw := atan2(captain.position.x - actor.position.x, captain.position.z - actor.position.z)
			if absf(angle_difference(actor.rotation.y, want_yaw)) > BODY_TURN_THRESHOLD:
				_smooth_turn_toward(actor, captain.position, delta, 4.2)
		elif anim != null:
			anim.clear_look_target()

		var tag := _tags.get(id) as Label3D
		if is_instance_valid(tag):
			tag.modulate.a = clampf(1.0 - smoothstep(4.5, 9.0, cap_dist), 0.18, 0.95)

		if anim != null:
			anim.drive_locomotion(real_speed, delta)
			if not moving and _rehearsal_time > 0.0 and _rehearsal.has(id):
				anim.set_pose(&"interact")
			else:
				anim.clear_pose()
