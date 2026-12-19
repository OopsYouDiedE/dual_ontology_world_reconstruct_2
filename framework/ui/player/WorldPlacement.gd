extends MeshInstance3D
## Preview and revalidate the active hand against a shared support plane.
## All coordinates below describe the bottom of the item, including on a moving cart.
const PlacementSurface := preload("res://framework/interaction/PlacementSurface.gd")
const Tuning := preload("res://gameplay/player/GameFeel.tres")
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
var _surface := PlacementSurface.new()
var _support_id := 0
var _layout := Vector2i.ZERO
var _index := 0
var cart_cell := -1
var surface_tier := 0
var cart_tier: int:
	get:
		return surface_tier if on_cart else 0
var occupied_cells := 0
var cart: RigidBody3D
var deployment: Dictionary = {}
var _mesh := ImmediateMesh.new()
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
	_ray.collision_mask = 5


func _exit_tree() -> void:
	if is_instance_valid(inventory) and inventory.inventory_changed.is_connected(_clear_slot_selection):
		inventory.inventory_changed.disconnect(_clear_slot_selection)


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
	if not is_instance_valid(inventory):
		return
	var hand: StringName = inventory.active_hand_id()
	var hand_container: Variant = inventory.get_storage_container(hand)
	if hand_container == null:
		return
	var slot: Dictionary = hand_container.get_placement_in_slot(0)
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
	if not is_instance_valid(player):
		return null
	var world := player.get_world_3d()
	if world == null or world.direct_space_state == null:
		return null
	var size := _dimensions(item)
	var space := world.direct_space_state
	var ignore: Array[RID] = [player.get_rid()]
	if player.held_two_handed is CollisionObject3D:
		ignore.append(player.held_two_handed.get_rid())
	_ray.exclude = ignore
	var forward := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	var target := player.global_position + forward * maxf(0.90, 0.55 + size.z * 0.5)
	target.x = snappedf(target.x, CELL)
	target.z = snappedf(target.z, CELL)
	# The normal waist-height ray may start inside the third box.
	var stacking := player.held_two_handed is Crate
	var ray_height := Tuning.carry.crate_reach_height + 0.5 if stacking else 1.10
	_ray.from = target + Vector3.UP * ray_height
	_ray.to = target + Vector3.DOWN * 2.5
	var hit := space.intersect_ray(_ray)
	if stacking and not hit.get("collider") is Crate:
		if not hit.is_empty() and hit.position.y > target.y + 1.10:
			_ray.from = target + Vector3.UP * 1.10
			hit = space.intersect_ray(_ray)
		if not hit.get("collider") is Crate:
			# At contact distance the normal drop point overshoots a 40 cm lid.
			var near_point := player.global_position + forward * 0.62
			_ray.from = near_point + Vector3.UP * ray_height
			_ray.to = near_point + Vector3.DOWN * 0.1
			var near_hit := space.intersect_ray(_ray)
			if near_hit.get("collider") is Crate and not near_hit.collider.freeze:
				hit = near_hit
	var water := player.water_volume
	if is_instance_valid(water) and water.margin(target) > size.x*0.5 and (hit.is_empty() or hit.position.y < water.global_position.y):
		hit = {"position": Vector3(target.x, water.global_position.y, target.z), "normal": Vector3.UP, "collider": water}
	_surface.setup(player, size)
	var support := _configure_support(target, hit, item)
	var id := support.get_instance_id() if is_instance_valid(support) else 0
	var nearest := _surface.nearest(target)
	if id != _support_id or _layout != _surface.cells or nearest != _last_nearest:
		_clear_slot_selection()
	_support_id = id
	_layout = _surface.cells
	_last_nearest = nearest
	_index = _slot_override if _slot_override >= 0 else nearest
	valid = _surface.accepts(_index)
	global_transform = _surface.pose(_index).translated_local(Vector3.UP * PlacementSurface.GAP)
	table_cell = _surface.cell_at(_index) if on_table else Vector2i(-1, -1)
	cart_cell = _index if on_cart and _surface.count() > 1 else -1
	surface_tier = maxi(0, _surface.tier(_index))
	occupied_cells = 0
	if on_cart:
		for i in _surface.count():
			if _surface.tier(i) < 0:
				occupied_cells |= 1 << i
	if not deployment.get("ok", false):
		_draw_grid(_surface.size, CLEAR if valid else BLOCKED)
	# Inventory drops must never bypass a table reservation.
	return global_transform if valid and not on_table else null


func _configure_support(target: Vector3, hit: Dictionary, item: Dictionary) -> Node:
	# A loaded deck or an exhibit may hide its supporting surface from the ray.
	target_table = null
	cart = _cart_under_target(target)
	on_cart = is_instance_valid(cart)
	if on_cart:
		cart.configure_placement(_surface, player)
		return cart
	if is_instance_valid(editor):
		target_table = editor.table_at_drop(target, item)
		if on_table:
			editor.configure_placement(_surface, target_table, item, editor._item_base_footprint(item))
			return target_table

	_surface.frame.origin = target
	_surface.enabled = not hit.is_empty() and hit.normal.y >= 0.78
	if hit.is_empty():
		return null
	var body: Node = hit.collider
	_surface.frame.origin = hit.position
	if body is RigidBody3D and not body.freeze:
		if body.has_method("configure_placement") and hit.normal.dot(body.global_basis.y) > 0.99:
			body.configure_placement(_surface, player)
			if body is Crate and hit.position.y - player.global_position.y > Tuning.carry.crate_reach_height:
				_surface.enabled = false
		else:
			_surface.enabled = false
		return body
	if _surface.enabled and hit.normal.y < 0.99999:
		var up: Vector3 = hit.normal
		var right := up.cross(Vector3.BACK).normalized()
		_surface.frame.basis = Basis(right, up, right.cross(up))
	# Never treat an ineligible table, leg or registered item as loose ground.
	var parent := body
	while parent != null:
		if parent.has_method("place_item_with_angle"):
			_surface.enabled = false
			break
		parent = parent.get_parent()
	return body


func place_active() -> bool:
	var hand: StringName = inventory.active_hand_id()
	var item: Dictionary = inventory.get_item(hand)
	if item.is_empty() or player.is_hand_item_locked():
		return false
	# Revalidate before picking the transaction, even between physics frames.
	resolve_drop(item)
	if not valid:
		return false
	if on_table:
		return editor.place_held_item_at_cell(table_cell, 0.0, target_table).get("ok", false)
	return not inventory.drop_hand_item(hand, false).is_empty()


func _clear_slot_selection() -> void:
	_slot_override = -1
	_last_nearest = -1


func can_cycle() -> bool:
	return _surface.enabled and _surface.count() > 1


func select_next_slot() -> bool:
	var item: Dictionary = inventory.get_item(inventory.active_hand_id())
	if item.is_empty():
		return false
	resolve_drop(item)
	if not can_cycle():
		return false
	var next := _surface.next_free(_index, _slot_override < 0)
	if next >= 0:
		_slot_override = next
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
