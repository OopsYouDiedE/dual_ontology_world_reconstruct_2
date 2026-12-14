extends MeshInstance3D
## A hand drop is resolved once, before the inventory commits the transfer.
## All coordinates below describe the bottom of the item, including on a moving cart.
const CELL := 0.10
const CLEAR := Color(0.08, 0.96, 0.78, 0.96)
const BLOCKED := Color(1.0, 0.22, 0.08, 0.95)
var player: ShoulderPlayer3D
var inventory: Node
var valid := false
var on_cart := false
var target_table: GridTable
var on_table: bool:
	get:
		return is_instance_valid(target_table)
var editor: Node
var table_cell := Vector2i(-1, -1)
var _slot_override := -1
var _last_nearest := -1
var _table_slots := Vector2i.ZERO
var _table_footprint := Vector2i.ONE
var cart_cell := -1
var cart_tier := 0
var _tiers := PackedInt32Array()
var occupied_cells := 0
var cart: RigidBody3D
var deployment: Dictionary = {}
var _mesh := ImmediateMesh.new()
var _box := BoxShape3D.new()
var _query_height := 0.0
var _query := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _last_size := Vector3.ZERO
var _last_color := Color.TRANSPARENT


func bind(actor: ShoulderPlayer3D, bag: Node) -> void:
	name = "WorldPlacement"
	player = actor
	inventory = bag
	inventory.world_drop_query = resolve_drop
	inventory.inventory_changed.connect(_clear_slot_selection)
	visible = false
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_override = mat
	_query.shape = _box
	_query.collision_mask = 5
	_ray.collision_mask = 5


func _physics_process(_delta: float) -> void:
	visible = false
	deployment = {}
	if not is_instance_valid(player) or player.state != ShoulderPlayer3D.EXPLORE or player.is_mounted_on_prop() or player._has_active_modal():
		_clear_slot_selection()
		return
	# Aiming suspends the preview. Cancelling should restore the chosen slot.
	if player._throw_held:
		return
	if player.is_diving() or player.water_release_ready() or player.is_riding_ball() or player.is_hand_item_locked():
		_clear_slot_selection()
		valid = false
		return
	var hand: StringName = inventory.active_hand_id()
	var slot: Dictionary = inventory.get_storage_container(hand).get_placement_in_slot(0)
	if not slot.is_empty():
		var prop := player.held_two_handed
		if is_instance_valid(prop) and prop.has_method("plan_deployment"):
			var exclude: Array[RID] = [player.get_rid()]
			deployment = prop.plan_deployment(player.global_position, Vector3.FORWARD.rotated(Vector3.UP, player.yaw), exclude, true, true)
			resolve_drop(slot.item)
			if deployment.ok:
				var length: float = prop.get_deployed_length()
				var frame: Transform3D = deployment.transform
				var climb: bool = deployment.context.has_wall
				if climb:
					frame.basis *= Basis(Vector3.RIGHT, prop.get_climb_tilt_rad())
				global_transform = frame.translated_local(Vector3(0, 0.075, -length * 0.5))
				_draw_grid(Vector3(prop.get_ladder_width(), 0, length), CLEAR)
			prop.set_deploy_readiness_hint(deployment.ok, deployment.get("recommended_state", 0))
		else:
			resolve_drop(slot.item)
		visible = true
		return


func _dimensions(item: Dictionary) -> Vector3:
	var prop := player.held_two_handed
	if is_instance_valid(prop):
		if prop.has_method("get_folded_length"):
			return Vector3(prop.get_ladder_width(), prop.get_folded_length(), 0.18)
		if prop.has_method("get_seat_world_transform"):
			return Vector3(0.70, 1.0, 0.70)
		if prop.has_method("get_radius") or prop.has_method("get_crate_dimension"):
			return Vector3.ONE * player._get_two_handed_half_size(prop) * 2.0
	var cells: Vector2i = item.get("table_footprint", Vector2i(2, 2)) if item.get("table_footprint") is Vector2i else Vector2i(2, 2)
	return Vector3(maxf(cells.x * CELL, 0.12), maxf(float(item.get("prop_height", 0.20)), 0.08), maxf(cells.y * CELL, 0.12))


func resolve_drop(item: Dictionary) -> Variant:
	var size := _dimensions(item)
	var space := player.get_world_3d().direct_space_state
	var ignore: Array[RID] = [player.get_rid()]
	if player.held_two_handed is CollisionObject3D:
		ignore.append(player.held_two_handed.get_rid())
	_ray.exclude = ignore
	_query.exclude = ignore
	var forward := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	var target := player.global_position + forward * maxf(0.90, 0.55 + size.z * 0.5)
	target.x = snappedf(target.x, CELL)
	target.z = snappedf(target.z, CELL)
	_ray.from = target + Vector3.UP * 1.10
	_ray.to = target + Vector3.DOWN * 2.5
	var hit := space.intersect_ray(_ray)
	var water := player.water_volume
	if is_instance_valid(water) and water.margin(target) > size.x*0.5 and (hit.is_empty() or hit.position.y < water.global_position.y):
		hit = {"position": Vector3(target.x, water.global_position.y, target.z), "normal": Vector3.UP, "collider": water}
	var previous_cart := cart
	var previous_table := target_table
	var surface := Transform3D(Basis.IDENTITY, target)
	valid = not hit.is_empty() and hit.normal.y >= 0.78
	target_table = null
	cart = _cart_under_target(target)
	on_cart = is_instance_valid(cart)
	if not on_cart and is_instance_valid(editor):
		target_table = editor.table_at_drop(target, item)
	if cart != previous_cart or target_table != previous_table:
		_clear_slot_selection()
	if on_cart:
		var local := cart.to_local(target)
		var deck: Vector2 = cart.get_deck_size()
		valid = size.x <= deck.x and size.z <= deck.y and cart.global_basis.y.y > 0.90
		var can_load := is_instance_valid(player.held_two_handed) and (player.held_two_handed.has_method("get_crate_dimension") or player.held_two_handed.has_method("get_radius"))
		valid = valid and can_load
		var closest := Vector3(0, cart.get_deck_top_y(), 0)
		cart_cell = -1
		cart_tier = 0
		occupied_cells = 0
		if can_load and size.x <= 0.405 and size.z <= 0.405:
			var best := INF
			var slots: Array[Vector3] = cart.get_cargo_slot_local_positions()
			var cargo: Array[RigidBody3D] = cart.get_cargo_bodies()
			_tiers = cart.loading_tiers(is_instance_valid(player.held_two_handed) and player.held_two_handed.has_method("get_crate_dimension"))
			for index in slots.size():
				var cell := slots[index]
				if _tiers[index] < 0:
					occupied_cells |= 1 << index
				for box in cargo:
					if box.freeze:
						continue
					var offset := cart.to_local(box.global_position) - cell
					var clearance := 0.19 + player._get_two_handed_half_size(box)
					if absf(offset.x) < clearance and absf(offset.z) < clearance:
						occupied_cells |= 1 << index
						break
				var d := local.distance_squared_to(cell)
				if d < best:
					cart_cell = index
					best = d
			cart_cell = _selected_slot(cart_cell)
			closest = slots[cart_cell]
			valid = valid and not (occupied_cells & (1 << cart_cell))
			cart_tier = maxi(0, _tiers[cart_cell])
			closest.y += cart_tier * cart.STACK_PITCH
		surface = cart.global_transform * Transform3D(Basis.IDENTITY, closest)
	elif on_table:
		var table := target_table
		var footprint: Vector2i = editor._item_base_footprint(item)
		# One slot per possible footprint origin. Large tables can exceed 64 cells.
		var slots := Vector2i(table.grid_cols, table.grid_rows) - footprint + Vector2i.ONE
		if slots != _table_slots or footprint != _table_footprint:
			_clear_slot_selection()
		_table_slots = slots
		_table_footprint = footprint
		table_cell = table.world_to_cell(target, footprint)
		if slots.x > 0 and slots.y > 0:
			var nearest := table_cell.y * slots.x + table_cell.x
			table_cell = _table_cell_at(_selected_slot(nearest))
		valid = item.get("allow_table_place", true) and editor.slot_available(table, table_cell, footprint)
		surface = _table_surface(table_cell)
		size.x = footprint.x * table.grid_step
		size.z = footprint.y * table.grid_step
	elif not hit.is_empty():
		surface.origin = hit.position
		if valid and hit.normal.y < 0.99999:
			var up: Vector3 = hit.normal
			var right := up.cross(Vector3.BACK).normalized()
			surface.basis = Basis(right, up, right.cross(up))
		var body: Node = hit.collider
		if body is Crate and not body.freeze and player.held_two_handed is Crate:
			# Keep the entire footprint on the lid, even on a rotated crate.
			var width: float = body.get_crate_dimension()
			var inset := (width - size.x) * 0.5
			valid = valid and inset > 0.0 and body.is_stable_base() and hit.normal.dot(body.global_basis.y) > 0.99
			if valid:
				var at: Vector3 = body.to_local(hit.position)
				at.x = clampf(snappedf(at.x, CELL), -inset, inset)
				at.z = clampf(snappedf(at.z, CELL), -inset, inset)
				at.y = width
				surface = body.global_transform.translated_local(at)
		elif body is RigidBody3D and not body.freeze:
			valid = false
		# Table occupancy must be reserved through the tabletop editor.
		while body != null:
			if body.has_method("place_item_with_angle"):
				valid = false
				break
			body = body.get_parent()
	_ray.from = player.global_position + Vector3.UP * 1.10
	if on_cart:
		# The actor can reach over the handle and lower tiers, never through a wall.
		var reach_exclude := ignore.duplicate()
		for box in cart.get_cargo_bodies():
			reach_exclude.append(box.get_rid())
		_ray.exclude = reach_exclude
	_box.size = size - Vector3.ONE * 0.008
	_query_height = size.y * 0.5 + 0.012
	valid = valid and _slot_clear(space, surface)
	global_transform = surface.translated_local(Vector3.UP * 0.012)
	if not deployment.get("ok", false):
		_draw_grid(size, CLEAR if valid else BLOCKED)
	# Tables commit through SurfacePlacement, never as an unregistered loose body.
	return global_transform if valid and not on_table else null


func place_on_table() -> bool:
	if not is_instance_valid(editor):
		return false
	var hand: Dictionary = editor.get_active_hand_placement()
	if hand.is_empty():
		return false
	resolve_drop(hand.item)
	if not on_table or not valid:
		return false
	return editor.place_held_item_at_cell(table_cell, 0.0, target_table).get("ok", false)


func _clear_slot_selection() -> void:
	_slot_override = -1
	_last_nearest = -1


func _selected_slot(nearest: int) -> int:
	if nearest != _last_nearest:
		_slot_override = -1
	_last_nearest = nearest
	return _slot_override if _slot_override >= 0 else nearest


func _table_cell_at(index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(index % _table_slots.x, index / _table_slots.x)


func _table_surface(cell: Vector2i) -> Transform3D:
	return target_table.global_transform.translated_local(target_table.cell_to_local_center(cell, _table_footprint))


func _slot_clear(space: PhysicsDirectSpaceState3D, surface: Transform3D) -> bool:
	_ray.to = Vector3(surface.origin.x, _ray.from.y, surface.origin.z)
	if not space.intersect_ray(_ray).is_empty():
		return false
	_query.transform = surface.translated_local(Vector3.UP * _query_height)
	return space.intersect_shape(_query, 1).is_empty()


func select_next_slot() -> bool:
	if not on_table and not (on_cart and cart_cell >= 0 and is_instance_valid(cart)):
		return false
	var item: Dictionary = inventory.get_item(inventory.active_hand_id())
	if item.is_empty() or (on_table and not item.get("allow_table_place", true)):
		return false
	# Refresh the target and query filters before cycling, including between physics ticks.
	resolve_drop(item)
	if _last_nearest < 0:
		return false
	var count := _table_slots.x * _table_slots.y if on_table else _tiers.size()
	var first := _slot_override < 0
	var start := _last_nearest if first else _slot_override
	var lowest := INF
	var space := player.get_world_3d().direct_space_state
	for step in range(1, count):
		var candidate := (start + step) % count
		var tier := 0
		if on_table:
			var cell := _table_cell_at(candidate)
			if not editor.slot_available(target_table, cell, _table_footprint) or not _slot_clear(space, _table_surface(cell)):
				continue
		else:
			if occupied_cells & (1 << candidate):
				continue
			tier = _tiers[candidate]
		# First press prefers an empty column. Later presses visit every available tier.
		if not first or tier < lowest:
			lowest = tier
			_slot_override = candidate
			if not first or lowest == 0:
				break
	if _slot_override >= 0:
		resolve_drop(item)
	return true


func _cart_under_target(target: Vector3) -> RigidBody3D:
	# A downward ray can hit a loaded box or the handle before reaching the deck.
	for body: RigidBody3D in get_tree().get_nodes_in_group(&"handcart"):
		if body.get_world_3d() != player.get_world_3d():
			continue
		var local := body.to_local(target)
		var half: Vector2 = body.get_deck_size() * 0.5
		if absf(local.x) <= half.x + 0.15 and absf(local.z) <= half.y + 0.19 and absf(local.y - body.get_deck_top_y()) < 0.85:
			return body
	return null


func _strip(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var side := (b - a).normalized().cross(Vector3.UP) * width * 0.5
	_mesh.surface_set_color(color)
	for vertex in [a-side, b-side, a+side, a+side, b-side, b+side]:
		_mesh.surface_add_vertex(vertex)


func _draw_grid(size: Vector3, color: Color) -> void:
	if size == _last_size and color == _last_color:
		return
	_last_size = size
	_last_color = color
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := size.x * 0.5
	var z := size.z * 0.5
	_strip(Vector3(-x, 0, 0), Vector3(x, 0, 0), size.z, Color(color, 0.22))
	for axis in 2:
		var count := maxi(1, roundi((size.x if axis == 0 else size.z) / CELL))
		for i in count + 1:
			var t := 2.0 * float(i) / count - 1.0
			var a := Vector3(t*x, 0, -z) if axis == 0 else Vector3(-x, 0, t*z)
			var b := Vector3(t*x, 0, z) if axis == 0 else Vector3(x, 0, t*z)
			_strip(a, b, 0.014 if i == 0 or i == count else 0.004, color)
	if not valid:
		_strip(Vector3(-x, 0, -z), Vector3(x, 0, z), 0.016, color)
		_strip(Vector3(-x, 0, z), Vector3(x, 0, -z), 0.016, color)
	_mesh.surface_end()
