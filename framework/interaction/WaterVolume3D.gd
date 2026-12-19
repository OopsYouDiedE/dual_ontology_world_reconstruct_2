extends Area3D
## Local Y = 0 is the free surface. The bank, bottom and rendering belong to the level.
## Entry opens a short, forgiving release interval. Only the item carried through
## the surface couples to this jet. Falling props and bystanders simply float.
const Tuning := preload("res://gameplay/player/GameFeel.tres")

signal splash(point: Vector3, strength: float)
signal jet(point: Vector3, speed: float)
signal dive_started(point: Vector3)
signal surfaced(point: Vector3)

const Current := preload("PoolCurrent.gd")
const Trajectory := preload("ThrowTrajectory.gd")
const WINDOW := 1.5
const BANK := 1.9
const BOTTOM := 1.7
@export_range(0, 10, 0.1, "suffix:m") var minimum_drop_m := 3.0
@export var size_m := Vector2(6, 5)
@export_range(10, 35, 0.5, "suffix:m") var apex_m := 24.0
@export_range(1, 20, 0.5, "suffix:kg") var max_mass := 10.0

var current: Current
var _age := INF
var _cargo_id := 0
var _entry_speed := 0.0
var _immersed := false
var _dive_time := INF
var _wet_time := 0.0
var _diver: CharacterBody3D
var _flight: RigidBody3D
var _peak := 0.0
var _elapsed := 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = 6
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size_m.x + 2*BANK, BOTTOM+minimum_drop_m+2.0, size_m.y + 2*BANK)
	shape.shape = box
	shape.position.y = (minimum_drop_m+2.0-BOTTOM)*0.5
	add_child(shape)
	body_exited.connect(depart)

func _exit_tree() -> void:
	if current:
		current.restore_contacts()
	if is_instance_valid(_diver) and _diver.water_volume == self:
		_diver.water_volume = null
	_diver = null
	if body_exited.is_connected(depart):
		body_exited.disconnect(depart)

func depart(body: Node3D) -> void:
	if body == _diver:
		if current:
			current.leave(body)
		if body.water_volume == self:
			body.water_volume = null
		_diver = null
		_immersed = false
		_dive_time = INF
		cancel()

func margin(point: Vector3) -> float:
	var p := to_local(point)
	return minf(size_m.x*0.5 - absf(p.x), size_m.y*0.5 - absf(p.z))

func cancel() -> void:
	_age = INF
	_cargo_id = 0

func eligible(prop: Node) -> bool:
	return prop is RigidBody3D and prop.mass <= max_mass and prop.has_method("is_throwable") and prop.is_throwable() and prop.has_method("apply_throw_impulse")

func ready_to_release(player: CharacterBody3D) -> bool:
	return _diver == player and _age <= WINDOW + 0.000001 and _cargo_id != 0 and player._held_prop_id == _cargo_id and eligible(player.held_two_handed) and margin(player.global_position) >= 0.0

func floating_with_cargo(player: CharacterBody3D) -> bool:
	return _immersed and _diver == player and eligible(player.held_two_handed)

func swimming(player: CharacterBody3D) -> bool:
	return player == _diver and _immersed and player.global_position.y < global_position.y - 0.32 and player.velocity.y < 3.4

func can_jump(player: CharacterBody3D) -> bool:
	return player == _diver and _immersed and player.global_position.y < global_position.y - 0.26 and absf(player.velocity.y) < 2.0

func diving(player: CharacterBody3D) -> bool:
	return _diver == player and _dive_time < 1.6

func dive_lean(player: CharacterBody3D) -> float:
	if not diving(player):
		return 0.0
	# Lean away from the lip, then straighten before the feet touch the surface.
	return smoothstep(0.0, 0.25, _dive_time) * (1.0 - smoothstep(4.0, 10.0, -player.velocity.y))

func remaining_fraction() -> float:
	return clampf(1.0 - _age / WINDOW, 0.0, 1.0)

func _on_platform(player: CharacterBody3D) -> bool:
	return player.global_position.y - global_position.y >= minimum_drop_m - 0.001 and margin(player.global_position) < 0

func takeoff(player: CharacterBody3D, wish: Vector3) -> void:
	cancel()
	_dive_time = INF
	if _immersed:
		if current and current.ride(player):
			return
		player.velocity.y = maxf(player.jump_velocity, 6.6)
	elif margin(player.global_position) < 0 and (_on_platform(player) or eligible(player.held_two_handed)):
		# A deliberate jump toward water works with or without cargo. Jumping
		# back down the stairs or along the bank retains ordinary locomotion.
		var heading := wish.normalized() if wish.length_squared() > 0.1 else Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
		if margin(player.global_position + heading * 2.4) > 0.08:
			# Bias shallow approaches just enough to clear the capsule at the lip.
			var aim := to_local(player.global_position + heading*1.62)
			var safe := size_m*0.5 - Vector2.ONE*0.70
			aim.x = clampf(aim.x, -safe.x, safe.x)
			aim.z = clampf(aim.z, -safe.y, safe.y)
			var hop := (to_global(aim)-player.global_position).slide(Vector3.UP)
			var speed := 4.8 + maxf(0.0, hop.length()-1.62)*1.95
			if _on_platform(player):
				_dive_time = 0.0
				speed += 0.90
				player.velocity.y = maxf(player.jump_velocity, 5.1)
				player.kick_fov(3.0)
				dive_started.emit(player.global_position)
			player.velocity.x = hop.normalized().x * speed
			player.velocity.z = hop.normalized().z * speed

func _physics_process(dt: float) -> void:
	if current:
		current.tick(dt)
	if _age <= WINDOW + 0.000001 and is_instance_valid(_diver) and not _diver._has_active_modal():
		_age += dt
	_elapsed += dt
	if is_instance_valid(_flight) and not _flight.freeze:
		_peak = maxf(_peak, _flight.global_position.y - global_position.y)
	for body in get_overlapping_bodies():
		if body is ShoulderPlayer3D:
			if not is_instance_valid(body.water_volume) or body.water_volume == self or margin(body.global_position) > 0:
				body.water_volume = self
				_diver = body
		elif body is RigidBody3D and not body.freeze and margin(body.global_position) > 0:
			_float_prop(body, dt)

func after_motion(player: CharacterBody3D, wish: Vector3, dt: float) -> void:
	_dive_time += dt
	if current:
		current.move_player(player, wish, dt)
	if diving(player) and (player.is_on_floor() or player.is_mounted_on_prop() or player.is_riding_ball()):
		_dive_time = INF
	var edge := margin(player.global_position)
	var y := player.global_position.y - global_position.y
	# Carry the feet over the lip while the player steers toward a bank.
	# With no floor under the capsule the normal stair stepper cannot do it.
	if _immersed and edge >= 0.0 and edge < 0.52 and y < 0.12 and margin(player.global_position + wish*0.12) < edge-0.01:
		player.velocity.y = maxf(player.velocity.y, 3.5)
		return
	if edge < 0.0 or y >= 0.0 or player.is_mounted_on_prop() or player.is_riding_ball():
		if _immersed:
			cancel()
		_immersed = false
		return
	if not _immersed:
		_immersed = true
		_dive_time = INF
		_wet_time = 0
		_entry_speed = maxf(0.0, -player.velocity.y)
		var strength := smoothstep(2.0, 11.0, _entry_speed)
		splash.emit(player.global_position, lerpf(0.16, 1.0, strength))
		if strength > 0.1:
			if current:
				current.pulse(player.global_position, strength)
			player.kick_fov(-6.0 * strength)
			player.add_camera_trauma(0.24 * strength)
		# Feet at takeoff, never the jump apex. Allow for the capsule's contact margin.
		var drop: float = player.jump_takeoff_y - global_position.y
		if drop >= minimum_drop_m - 0.001 and player.jumped_with == player._held_prop_id and eligible(player.held_two_handed) and _entry_speed > 1.5:
			_age = 0.0
			_cargo_id = player._held_prop_id
		player.jumped_with = 0
	_wet_time += dt
	if _wet_time >= 0.38 and _wet_time - dt < 0.38 and _entry_speed > 7.0:
		surfaced.emit(player.global_position)
	if player.velocity.y > 3.4:
		return
	# Fall through the free surface, settle at chest depth, then step out
	# without requiring another key. Keep horizontal control and camera yaw.
	var rising_bank := 1.0 - smoothstep(0.30, 0.85, edge)
	# Fast entries displace more water. A short dip and one buoyant rebound
	# make the impact readable without bouncing off the collision floor.
	var plunge := smoothstep(5.0, 11.0, _entry_speed)
	var sink := 0.42 * (1.0 - smoothstep(0.09, 0.28, _wet_time))
	var rebound := 0.18 * smoothstep(0.19, 0.36, _wet_time) * (1.0 - smoothstep(0.36, 0.64, _wet_time))
	var rest := lerpf(-0.94 + (rebound-sink)*plunge, -0.13, rising_bank)
	var target := clampf((rest-y)*8.0, -4.2, 3.25)
	player.velocity.y = lerpf(player.velocity.y + player.gravity*dt, target, 1.0-exp(-dt*20.0))
	if player._held_prop_id != _cargo_id:
		cancel()

func _float_prop(prop: RigidBody3D, dt: float) -> void:
	var ball := prop.has_method("get_radius")
	if not ball and not prop.has_method("get_crate_dimension"):
		return
	var half: float = prop.get_radius() if ball else prop.get_crate_dimension()*0.5
	var center := prop.global_position if ball else prop.to_global(Vector3.UP*half)
	var immersion := global_position.y + half*0.32 - center.y
	if immersion < -half*0.68 or prop.linear_velocity.y > 4.0:
		return
	if prop.has_method("finish_throw_on_surface"):
		prop.finish_throw_on_surface(self)
	if current and ball and prop.mass <= max_mass and current.skim_ball(prop, center):
		return
	if prop.linear_velocity.y < -2.2:
		splash.emit(center, 0.45)
	var v := prop.linear_velocity
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity")) * prop.gravity_scale
	v.y = lerpf(maxf(v.y, -2.0), clampf(immersion*9.0, -1.8, 2.0), 1.0-exp(-16.0*dt)) + g*dt
	var drag := exp((-1.78 if current else -4.0)*dt)
	v.x *= drag
	v.z *= drag
	prop.linear_velocity = current.advect(prop, center, v, dt) if current else v
	prop.angular_velocity *= exp(-5.0*dt)

static func path_at(plan: Dictionary, ticks: int) -> Vector3:
	return Trajectory.path_at(plan, ticks)

func plan_release(player: CharacterBody3D) -> Dictionary:
	if not ready_to_release(player):
		return {}
	var prop: RigidBody3D = player.held_two_handed
	var half: float = player._get_two_handed_half_size(prop)
	var dir := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	var p := to_local(player.global_position + dir*0.63)
	var bounds := size_m*0.5 - Vector2.ONE*(half+0.08)
	p.x = clampf(p.x, -bounds.x, bounds.x)
	p.z = clampf(p.z, -bounds.y, bounds.y)
	p.y = maxf(half+0.06, player.global_position.y-global_position.y+1.04)
	var height := apex_m * clampf(sqrt(4.0/prop.mass), 0.65, 1.08) * clampf(_entry_speed/4.4, 0.9, 1.25)
	var plan := {"origin":to_global(p), "half_size":half,
		"angular_velocity":Vector3.ZERO, "charge_ratio":1.0, "water":self, "height":height}
	Trajectory.configure(plan, prop, player._phys_default_gravity, player._phys_default_linear_damp)
	var dt: float = plan.dt
	var q: float = plan.drag
	var g: float = plan.gravity
	var low := 0.0
	var high := 80.0
	for i in 16:
		var speed := (low + high)*0.5
		plan.velocity = Vector3.UP*speed
		var ticks := speed/(g*dt) if q >= 0.999999 else log(1.0+speed*(1.0-q)/(g*dt))/-log(q)
		if path_at(plan, roundi(ticks)).y - global_position.y < height:
			low = speed
		else:
			high = speed
	var lateral := lerpf(0.0, 3.2, 1.0-smoothstep(-0.65, 0.40, player.pitch))
	plan.velocity = Vector3.UP*high + dir*lateral
	return plan

func released(prop: RigidBody3D, plan: Dictionary) -> void:
	cancel()
	if is_instance_valid(_diver):
		_diver.kick_fov(4.0)
	_flight = prop
	_elapsed = 0.0
	_peak = 0.0
	jet.emit(plan.origin, plan.velocity.y)

func guide(player: CharacterBody3D) -> String:
	if diving(player):
		return "入水后按 Q 或松开%s弹射" % Tuning.throw_label if eligible(player.held_two_handed) else "WASD  调整方向"
	if ready_to_release(player):
		return "Q / %s  水柱弹射     抬头直上，低头前送     %s  保留" % [Tuning.throw_label, Tuning.place_label]
	if current:
		var play_hint := current.guide(player)
		if not play_hint.is_empty() and not (_elapsed < 5.0 and is_instance_valid(_flight) and not _flight.freeze and _flight.global_position.y > global_position.y+1):
			return play_hint
	if floating_with_cargo(player):
		return "沿岸上楼  回到跳台     %s  放到水面" % Tuning.place_label
	if player.is_on_floor() and _on_platform(player):
		if eligible(player.held_two_handed):
			return "空格  跳水     入水后 %.1f 秒内按 Q 或松开%s" % [WINDOW, Tuning.throw_label]
		return "空格  跳水     E  抱球或小箱再跳，可触发水柱"
	if eligible(player.held_two_handed):
		return "从 %.1f 米以上跳台起跳     入水后 1.5 秒内松手     %s  放下" % [minimum_drop_m, Tuning.place_label]
	if _elapsed < 6.5 and is_instance_valid(_flight) and not _flight.freeze:
		var height := maxf(0.0, _flight.global_position.y - global_position.y)
		var status := "水柱弹射 · 当前 %.1f m · 最高 %.1f m" % [height, _peak]
		if height < 0.6 and margin(_flight.global_position) > 0:
			status += "     E  重新抱起"
		return status
	return "E  抱球或小箱     上跳台再跳水     Q  松手" if _immersed else ""
