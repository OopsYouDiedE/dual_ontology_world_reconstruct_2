extends "PhotoFrame.gd"
## The image marks an entrance on an intact wall. The other end is the
## first walkable floor under the lens at the instant of the exposure.
var actor: ShoulderPlayer3D
var destination := Vector3.ZERO
var heading := 0.0
var _pad: Node3D
var _armed := false
var _cooldown := 0.0
var _host: Node


static func floor_under(player: ShoulderPlayer3D, lens: Vector3) -> Variant:
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(lens,lens+Vector3.DOWN*64.0,1))
	if hit.is_empty() or hit.normal.y < 0.88:
		return null
	return safe_spot(player, hit.position)


static func safe_spot(player: ShoulderPlayer3D, base: Vector3) -> Variant:
	var space := player.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = player.movement.capsule_height + 0.05
	capsule.radius = player.movement.capsule_radius + 0.055
	probe.shape = capsule
	probe.collision_mask = 7
	probe.exclude = [player.get_rid()]
	for i in 17:
		var delta := Vector3.ZERO if i == 0 else Vector3.FORWARD.rotated(Vector3.UP,(i-1)*TAU/8.0)*(0.48 if i <= 8 else 0.92)
		var p := base + delta
		if i > 0 and space.intersect_ray(PhysicsRayQueryParameters3D.create(base+Vector3.UP*0.36,p+Vector3.UP*0.36,1)):
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.17,p-Vector3.UP*0.18,1))
		if hit.is_empty() or hit.normal.y < 0.88:
			continue
		p = hit.position + Vector3.UP*0.035
		probe.transform = Transform3D(Basis.IDENTITY,p+Vector3.UP*capsule.height*0.5)
		if space.intersect_shape(probe,1).is_empty():
			return p
	return null


func link(host: Node, player: ShoulderPlayer3D, point: Vector3, yaw: float) -> void:
	_host = host
	actor = player
	destination = point
	heading = yaw
	_pad = Node3D.new()
	add_child(_pad)
	_pad.top_level = true
	_pad.global_position = point
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.53
	ring.outer_radius = 0.59
	rim.mesh = ring
	var luminous := StandardMaterial3D.new()
	luminous.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luminous.albedo_color = Color.WHITE
	rim.material_override = luminous
	rim.set_meta(&"whitebox_preserve", true)
	_pad.add_child(rim)
	var label := Label3D.new()
	label.text = "返回照片"
	label.rotation = Vector3(-PI/2,heading,0)
	label.pixel_size = 0.0034
	_pad.add_child(label)
	_pad.hide()
	var sign := Label3D.new()
	sign.text = "走入照片"
	sign.position = Vector3(0, -0.44, 0.035)
	sign.pixel_size = 0.0022
	add_child(sign)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(wall) or not _pad or _host._has_active_modal():
		return
	_cooldown = maxf(0.0, _cooldown-dt)
	if actor.state != ShoulderPlayer3D.EXPLORE or actor.is_mounted_on_prop() or actor.is_riding_ball() or not actor.is_on_floor():
		return
	var dist := actor.global_position.distance_to(_pad.global_position)
	if _pad.visible and dist > 1.12:
		_armed = true
	if _cooldown > 0.0:
		return
	var offset := global_basis.orthonormalized().inverse()*(actor.global_position-global_position)
	var enter := absf(offset.x)<half_width-0.12 and offset.z>0 and offset.z<0.68 and absf(offset.y+1.1)<0.58 and actor.velocity.dot(global_basis.z.normalized()) < -0.08
	var back := _armed and _pad.visible and dist < 0.55
	if not enter and not back:
		return
	var normal := global_basis.z.normalized()
	var target := destination
	if back:
		target = global_position + normal*1.02
		target.y = wall.to_global(wall.start_point).y
	var feet = safe_spot(actor,target)
	_cooldown = 0.65
	if feet == null:
		_host.runtime.toast("落点被挡住了")
		return
	actor.fast_travel_to(feet, atan2(-normal.x,-normal.z) if back else heading, -0.16)
	_armed = false
	_pad.visible = not back
	if not back:
		_pad.global_position = feet
		_host.runtime.toast("走出白圈，再走回来可以返回照片")
