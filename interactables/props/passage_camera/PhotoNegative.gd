extends RefCounted
## Only authored architecture and supported, loose props cross the shutter.
## Never duplicate live interaction nodes, physics state, owners or cameras.
const Passage := preload("res://interactables/PhotoPassage.gd")
const WIDTH := 3.0
const HEIGHT := 2.95
const STUDIO_DEPTH := 3.8
var depth: float
var walls: Array[Dictionary] = []
var objects: Array[Dictionary] = []
var floor_finish: Material
var studio := false

static func can_copy(node: Node) -> bool:
	if not (node is BallProp or node is Crate or node is DeskLamp or node is SwivelChairProp or node is RollingBarrelProp):
		return false
	if node.scene_file_path.is_empty() or node.has_meta(&"photo_copy") or not node.is_visible_in_tree():
		return false
	if node is RigidBody3D and node.freeze:
		return false
	if node is SwivelChairProp and node.is_occupied():
		return false
	if node is RollingBarrelProp and (not node.is_upright() or node.is_transitioning_visual()):
		return false
	return true

static func focus_point(node: Node3D) -> Vector3:
	if node is SwivelChairProp:
		return node.global_position + Vector3.UP * 0.58
	if node is DeskLamp:
		return node.global_position + Vector3.UP * 0.28
	if node is Crate:
		return node.to_global(Vector3.UP * node.get_half_height())
	return node.global_position

static func _radius(node: Node3D) -> float:
	if node is BallProp or node is RollingBarrelProp:
		return node.get_radius()
	if node is Crate:
		return node.get_half_height() * 1.42
	return 0.45 if node is SwivelChairProp else 0.21

static func _base_y(node: Node3D) -> float:
	if node is BallProp:
		return node.global_position.y - node.get_radius()
	if node is RollingBarrelProp:
		return node.global_position.y - node.get_half_height()
	return node.global_position.y

func _init(gate: Passage, level: Node3D, focus: Node3D = null, heading := Vector3.FORWARD, eye := Vector3.ZERO) -> void:
	if not gate and not focus:
		return # A regular print can show the entire environment.
	var frame: Transform3D
	if gate:
		depth = gate.depth_m
		frame = gate.global_transform
	else:
		studio = true
		depth = STUDIO_DEPTH
		var center := focus.global_position
		center.y = _base_y(focus)
		frame = Transform3D(Basis.looking_at(heading), center - heading * depth * 0.5)
	var inverse := frame.affine_inverse()
	var bounds := AABB(Vector3(-WIDTH/2, -0.05, -depth), Vector3(WIDTH, HEIGHT, depth)).grow(0.01)
	var space := level.get_world_3d().direct_space_state
	for node: Node3D in level.find_children("*", "Node3D", true, false):
		if node is SmartWall3D and not studio:
			var xf := inverse * node.global_transform
			if bounds.has_point(xf * node.start_point) and bounds.has_point(xf * node.end_point):
				walls.append({ "pose": xf, "start": node.start_point, "end": node.end_point,
					"height": node.wall_height, "thickness": node.wall_thickness,
					"material": node.wall_material, "trim": node.skirting_enabled,
					"openings": node.openings.duplicate(true) })
		elif can_copy(node):
			var pose := inverse * node.global_transform
			if not bounds.has_point(pose.origin):
				continue
			var radius := _radius(node)
			if absf(pose.origin.x) + radius > 1.31 or pose.origin.z > -radius or pose.origin.z < -depth + radius:
				continue
			if studio:
				# Only the visible cluster on the same support belongs to the shot.
				if absf(_base_y(node) - frame.origin.y) > 0.12:
					continue
				var sight := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, focus_point(node), 1))
				if not sight.is_empty() and sight.collider != node and not node.is_ancestor_of(sight.collider):
					continue
			var settings := {}
			for property in node.get_property_list():
				if property.name in [&"action_id", &"interactable_id"]:
					continue
				if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and property.usage & PROPERTY_USAGE_EDITOR:
					var value: Variant = node.get(property.name)
					if not value is Object and not value is Array and not value is Dictionary:
						settings[property.name] = value
			objects.append({"scene": load(node.scene_file_path), "pose": pose, "settings": settings, "name": node.name})
	var midpoint := frame * Vector3(0, 0, -depth/2)
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(midpoint+Vector3.UP*0.1, midpoint-Vector3.UP*0.25, 1))
	if not ground.is_empty() and ground.collider.get_parent() is SmartFloorZone3D:
		floor_finish = ground.collider.get_parent().floor_material

func develop(level: Node3D, pose: Transform3D, close_end: bool) -> Node3D:
	var room := Node3D.new()
	room.name = "PhotoRoom"
	room.transform = level.global_transform.affine_inverse() * pose
	var gate := Passage.new()
	gate.depth_m = depth
	gate.replica = true
	gate.studio = studio
	room.add_child(gate)
	var floor_zone := SmartFloorZone3D.new()
	floor_zone.polygon = PackedVector2Array([Vector2(-1.5, -depth), Vector2(1.5, -depth), Vector2(1.5, 0), Vector2(-1.5, 0)])
	floor_zone.floor_material = floor_finish
	floor_zone.ceiling_enabled = false
	floor_zone.show_grid = false
	room.add_child(floor_zone)
	for part in walls:
		var wall := SmartWall3D.new()
		wall.grid_snap = 0
		wall.transform = part.pose
		wall.start_point = part.start
		wall.end_point = part.end
		wall.wall_height = part.height
		wall.wall_thickness = part.thickness
		wall.wall_material = part.material
		wall.skirting_enabled = part.trim
		wall.openings = part.openings.duplicate(true)
		room.add_child(wall)
	if studio:
		for side in [-1, 1]:
			var wing := SmartWall3D.new()
			wing.grid_snap = 0.0
			wing.position = Vector3(1.40 * side, 0, 0)
			wing.end_point = Vector3(0, 0, -depth)
			wing.wall_height = 2.8
			wing.wall_thickness = 0.16
			room.add_child(wing)
	if close_end or studio:
		var back := SmartWall3D.new()
		back.position = Vector3(-1.5, 0, -depth)
		back.end_point = Vector3(3, 0, 0)
		back.wall_height = 2.8
		room.add_child(back)
	for record in objects:
		var item: Node3D = record.scene.instantiate()
		item.name = record.name
		item.set_meta(&"photo_copy", true)
		for key in record.settings:
			item.set(key, record.settings[key])
		if item is DeskLamp:
			item.action_id = "photo_lamp"
		item.transform = record.pose
		room.add_child(item)
	room.set_meta(&"photo_bounds", AABB(Vector3(-WIDTH/2, -0.1, -depth), Vector3(WIDTH, HEIGHT+0.1, depth)))
	room.add_to_group(&"photo_rooms")
	level.add_child(room, true)
	preload("PhotoSilver.gd").develop(room)
	level.runtime.refresh_interactions()
	return room
