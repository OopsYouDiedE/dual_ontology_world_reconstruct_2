extends RefCounted
class_name StreamingZone
## One streamed sub-level (UE5 "level instance"): a Node3D tree that was built in its own local frame and is
## placed in the persistent world by a transform. The zone knows its colliders so the world can switch the whole
## sub-level on and off (visibility, physics, processing) without touching the generated content.

var id: String = ""
var title: String = ""
var root: Node3D = null
var active: bool = true
var _bodies: Array[CollisionObject3D] = []
var _aabb: AABB = AABB()
var _aabb_ready: bool = false


func setup(zone_id: String, zone_root: Node3D, zone_title: String = "") -> StreamingZone:
	id = zone_id
	root = zone_root
	title = zone_title if not zone_title.is_empty() else zone_id
	root.set_meta("streaming_zone_id", zone_id)
	refresh_bodies()
	return self


## Re-collects colliders (call after carving / adding geometry to the zone).
func refresh_bodies() -> void:
	_bodies.clear()
	_collect(root)
	_aabb_ready = false


func _collect(n: Node) -> void:
	if n is CollisionObject3D:
		var co := n as CollisionObject3D
		if co is Area3D:
			var area := co as Area3D
			if not area.has_meta("zone_monitoring"):
				area.set_meta("zone_monitoring", area.monitoring)
				area.set_meta("zone_monitorable", area.monitorable)
		elif not co.has_meta("zone_layer"):
			co.set_meta("zone_layer", co.collision_layer)
			co.set_meta("zone_mask", co.collision_mask)
		_bodies.append(co)
	for c in n.get_children():
		_collect(c)


func place(xform: Transform3D) -> void:
	root.transform = xform
	_aabb_ready = false


func set_active(on: bool) -> void:
	if on == active and root.visible == on:
		return
	active = on
	root.visible = on
	root.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for b in _bodies:
		if not is_instance_valid(b):
			continue
		if b is Area3D:
			var area := b as Area3D
			area.monitoring = bool(area.get_meta("zone_monitoring", true)) if on else false
			area.monitorable = bool(area.get_meta("zone_monitorable", true)) if on else false
		elif on:
			b.collision_layer = int(b.get_meta("zone_layer", 1))
			b.collision_mask = int(b.get_meta("zone_mask", 1))
		else:
			b.collision_layer = 0
			b.collision_mask = 0


## World-space bounds of all box/shape colliders, cached until the zone moves or changes.
func world_aabb() -> AABB:
	if _aabb_ready:
		return _aabb
	var first := true
	for b in _bodies:
		if not is_instance_valid(b):
			continue
		for c in b.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape != null and not (c as CollisionShape3D).disabled:
				var m: Mesh = (c as CollisionShape3D).shape.get_debug_mesh()
				if m == null:
					continue
				var bb: AABB = (c as CollisionShape3D).global_transform * m.get_aabb()
				if first:
					_aabb = bb
					first = false
				else:
					_aabb = _aabb.merge(bb)
	_aabb_ready = true
	return _aabb


## Finds the zone id a collider belongs to by walking up to the zone root meta.
static func zone_of(node: Node) -> String:
	var n := node
	while n != null:
		if n.has_meta("streaming_zone_id"):
			return str(n.get_meta("streaming_zone_id"))
		n = n.get_parent()
	return ""
