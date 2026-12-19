extends RigidBody3D
## Temporary collider for a display prop that normally has no moving body.
## Return the original node to its level once the fall is over.
var _prop: Node3D


func attach(prop: Node3D, size: Vector3) -> void:
	if not is_instance_valid(prop) or prop.get_parent() == null:
		queue_free()
		return
	_prop = prop
	prop.get_parent().add_child(self)
	global_transform = prop.global_transform.translated_local(Vector3.UP * size.y * 0.5)
	continuous_cd = true
	collision_layer = 4
	collision_mask = 5
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size * 0.96
	col.shape = box
	add_child(col)
	if prop.has_method("set_world_collision_enabled"):
		prop.set_world_collision_enabled(false)
	prop.reparent(self, true)
	if prop.has_method("get_interactable"):
		var it: Node = prop.get_interactable()
		if is_instance_valid(it):
			it.enabled = false


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_prop) or _prop.get_parent() != self:
		queue_free()
	elif sleeping:
		var host := get_parent()
		if is_instance_valid(host):
			_prop.reparent(host, true)
		if _prop.has_method("set_world_collision_enabled"):
			_prop.set_world_collision_enabled(true)
		if _prop is InteractablePropBase:
			_prop.interact_enabled = true
			_prop._sync_interactable_node()
		queue_free()
