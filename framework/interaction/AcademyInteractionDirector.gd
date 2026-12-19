extends Node
class_name AcademyInteractionDirector
## Bridges scene-side selectables and the interaction UI.
##
##   scene side  ──descriptors──▶  Director  ──present()──▶  presenter (DualModeInteractionHud)
##   (AcademyInteractable nodes,                                  ▲ never sees scene nodes
##    registered provider Callables)                              │
##   ◀──activated / action_requested──────────────────────────────┘ (via hotspot callbacks)
##
## Levels never call the HUD to show prompts. They (a) place AcademyInteractable nodes or
## (b) register a provider Callable returning AcademyInteractionSchema groups, and
## (c) give the director a view provider (camera / rect / player position / can_show).

const Schema := preload("res://framework/interaction/AcademyInteractionSchema.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

## Vertical separation limit (meters) between player feet and interactable anchor/hotspot.
const MAX_VERTICAL_DELTA := 2.35
const TEAMMATE_MAX_VERTICAL_DELTA := 5.0
const FORCE_MAX_VERTICAL_DELTA := 12.0
## Targets closer than this 3D distance from player eye skip raycast occlusion.
const MIN_OCCLUSION_RAY_DIST := 0.65
## Hits within this margin of the target point count as hitting its own surface/mount.
const OCCLUSION_HIT_MARGIN := 0.22
const PLAYER_EYE_OFFSET := Vector3(0.0, 1.35, 0.0)
const OCCLUSION_LIFT_OFFSET := Vector3(0.0, 0.18, 0.0)

## Fired for AcademyInteractable activations: ctx = {group_id, hotspot_id, node, dialogue_id}.
signal action_requested(action_id: String, ctx: Dictionary)
## Fired when an activated interactable/hotspot declares a dialogue id.
signal dialogue_requested(dialogue_id: String)

## Any object exposing `sync_groups(camera, rect, vp_size, player_pos, groups, enabled)`.
var presenter: Object
## Callable() -> {camera: Camera3D, rect: Rect2, vp_size: Vector2, player_pos: Vector3, can_show: bool}
var view_provider: Callable
## When true the director refreshes every frame; hosts with their own update cadence call refresh().
var auto_refresh := true
## Only AcademyInteractable nodes below these roots are collected (default: the host).
var scan_roots: Array[Node] = []
var flags: Dictionary = {}
var validate_contract := OS.is_debug_build()
var occlusion_collision_mask: int = 1

var _providers: Dictionary = {}   # name -> Callable() -> Array
var _provider_order: PackedStringArray = []
var _excluded_ids: Dictionary = {}
var _reported: Dictionary = {}
var _last_groups: Array[Dictionary] = []
var _node_by_group_id: Dictionary = {}
## Last view handed to the presenter; teammates read it for their pointed orders.
var _view: Dictionary = {}
var _occlusion_cache: Dictionary = {}
var _ray_query := PhysicsRayQueryParameters3D.new()
var _pending_occlusion_checks: Array[Dictionary] = []

func register_provider(provider_name: String, provider: Callable) -> void:
	if not _providers.has(provider_name):
		_provider_order.append(provider_name)
	_providers[provider_name] = provider

func unregister_provider(provider_name: String) -> void:
	_providers.erase(provider_name)
	var idx := _provider_order.find(provider_name)
	if idx >= 0:
		_provider_order.remove_at(idx)

func has_provider(provider_name: String) -> bool:
	return _providers.has(provider_name)

func add_scan_root(node: Node) -> void:
	if node != null and not scan_roots.has(node):
		scan_roots.append(node)

func set_flag(flag: String, value := true) -> void:
	flags[flag] = value

## Hide groups by id this frame onward (e.g. a provider already wires that target itself).
func set_excluded_ids(ids: PackedStringArray) -> void:
	_excluded_ids.clear()
	for id in ids:
		_excluded_ids[id] = true

func view() -> Dictionary:
	return _view

## Teammates (TeammateInteractable) under the scan roots.
func teammates() -> Array:
	return _scene_interactables().filter(func(n): return n.has_method("summon"))

func last_groups() -> Array[Dictionary]:
	return _last_groups

func _process(_dt: float) -> void:
	if auto_refresh:
		refresh()

func _physics_process(_dt: float) -> void:
	_refresh_occlusion_cache_physics()

func _refresh_occlusion_cache_physics() -> void:
	if _pending_occlusion_checks.is_empty():
		return
	if not is_instance_valid(_view.get("camera")):
		_pending_occlusion_checks.clear()
		_occlusion_cache.clear()
		return
	var cam := _view.camera as Camera3D
	if not is_instance_valid(cam) or not cam.is_inside_tree() or cam.get_world_3d() == null:
		return
	var space := cam.get_world_3d().direct_space_state
	var player_pos: Vector3 = _view.get("player_pos", Vector3.ZERO)
	var eye_pos := player_pos + PLAYER_EYE_OFFSET
	var player_exclude := _collect_player_rids()
	var exclude_by_gid: Dictionary = {}
	var next_cache: Dictionary = {}
	for entry in _pending_occlusion_checks:
		var key: String = str(entry.get("key", ""))
		var gid: String = str(entry.get("gid", ""))
		var wpos: Vector3 = entry.get("world_pos", Vector3.ZERO)
		var exclude: Array[RID]
		if exclude_by_gid.has(gid):
			exclude = exclude_by_gid[gid]
		else:
			exclude = []
			exclude.append_array(player_exclude)
			var target_node: Variant = _node_by_group_id.get(gid)
			if is_instance_valid(target_node):
				_collect_target_rids(target_node, exclude)
			exclude_by_gid[gid] = exclude
		next_cache[key] = _is_point_occluded(space, eye_pos, wpos, exclude)
	_occlusion_cache = next_cache

## Collect descriptors from every source and hand them to the presenter.
func refresh() -> void:
	if not is_instance_valid(presenter):
		return
	var view_data: Dictionary = view_provider.call() if view_provider.is_valid() else {}
	if not bool(view_data.get("can_show", false)) or not is_instance_valid(view_data.get("camera", null)):
		_last_groups = []
		_pending_occlusion_checks.clear()
		_node_by_group_id.clear()
		presenter.sync_groups(null, Rect2(), Vector2.ONE, Vector3.ZERO, _last_groups, false)
		return
	_view = view_data
	var groups := collect()
	var filtered := _filter_groups_for_view(groups, view_data)
	_last_groups = filtered
	presenter.sync_groups(view_data.camera, view_data.get("rect", Rect2()), view_data.get("vp_size", Vector2.ONE),
		view_data.get("player_pos", Vector3.ZERO), filtered, true)

func hide_all() -> void:
	_pending_occlusion_checks.clear()
	_node_by_group_id.clear()
	_last_groups = []
	if is_instance_valid(presenter):
		presenter.sync_groups(null, Rect2(), Vector2.ONE, Vector3.ZERO, _last_groups, false)

func collect() -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	var seen := {}
	_node_by_group_id.clear()
	for provider_name in _provider_order:
		var provider: Callable = _providers[provider_name]
		if not provider.is_valid():
			continue
		var produced = provider.call()
		if not produced is Array:
			_report("provider '%s' must return an Array" % provider_name)
			continue
		for g in produced:
			_append(groups, seen, g)
	for node in _scene_interactables():
		if "view_context" in node:
			node.view_context = _view
		var desc = node.describe(flags, _on_interactable)
		if desc is Dictionary and not (desc as Dictionary).is_empty():
			var dgid := str((desc as Dictionary).get("id", ""))
			if not dgid.is_empty():
				_node_by_group_id[dgid] = node
		_append(groups, seen, desc)
		if node.has_method("describe_pointing"):
			_append(groups, seen, node.describe_pointing(_on_interactable))
	if validate_contract:
		for err in Schema.validate_groups(groups):
			_report(err)
	_last_groups = groups
	return groups

func _filter_groups_for_view(groups: Array[Dictionary], view_data: Dictionary) -> Array[Dictionary]:
	_pending_occlusion_checks.clear()
	if groups.is_empty():
		_occlusion_cache.clear()
		return groups
	var player_pos: Vector3 = view_data.get("player_pos", Vector3.ZERO)
	var cam: Camera3D = view_data.get("camera", null) as Camera3D
	var in_physics := Engine.is_in_physics_frame()
	var space: PhysicsDirectSpaceState3D = null
	if in_physics and is_instance_valid(cam) and cam.is_inside_tree() and cam.get_world_3d() != null:
		space = cam.get_world_3d().direct_space_state
	var eye_pos := player_pos + PLAYER_EYE_OFFSET
	var player_exclude: Array[RID] = []
	if space != null:
		player_exclude = _collect_player_rids()
	var out: Array[Dictionary] = []
	for g in groups:
		var gid := str(g.get("id", ""))
		var is_teammate := bool(g.get("teammate", false))
		var group_forced := bool(g.get("force_selected", false))
		var default_dy := FORCE_MAX_VERTICAL_DELTA if group_forced else (TEAMMATE_MAX_VERTICAL_DELTA if is_teammate else MAX_VERTICAL_DELTA)
		var group_max_dy := float(g.get("max_vertical_delta", default_dy))
		var anchor: Vector3 = g.get("anchor_world", Vector3.ZERO)
		var orig_hotspots: Array = g.get("hotspots", [])
		var kept_hotspots: Array[Dictionary] = []
		var exclude_ready := false
		var exclude: Array[RID] = []
		for h in orig_hotspots:
			if not h is Dictionary:
				continue
			var hd: Dictionary = h
			var wpos: Vector3 = hd.get("world_pos", anchor)
			var h_forced := group_forced or bool(hd.get("force_selected", false))
			var h_max_dy := float(hd.get("max_vertical_delta", FORCE_MAX_VERTICAL_DELTA if h_forced else group_max_dy))
			if absf(wpos.y - player_pos.y) > h_max_dy:
				continue
			if not h_forced:
				var d_pot := float(hd.get("dist_potential", g.get("dist_potential", 9.5)))
				var flat_d := Vector2(player_pos.x - wpos.x, player_pos.z - wpos.z).length()
				if flat_d <= d_pot + 0.5:
					var hid := str(hd.get("id", ""))
					var occ_key := "%s::%s" % [gid, hid]
					if space != null:
						if not exclude_ready:
							exclude = []
							exclude.append_array(player_exclude)
							var target_node: Variant = _node_by_group_id.get(gid)
							if is_instance_valid(target_node):
								_collect_target_rids(target_node, exclude)
							exclude_ready = true
						var occ := _is_point_occluded(space, eye_pos, wpos, exclude)
						_occlusion_cache[occ_key] = occ
						if occ:
							continue
					else:
						_pending_occlusion_checks.append({
							"key": occ_key,
							"gid": gid,
							"world_pos": wpos,
						})
						if bool(_occlusion_cache.get(occ_key, false)):
							continue
			kept_hotspots.append(hd)
		if kept_hotspots.is_empty():
			continue
		if kept_hotspots.size() == orig_hotspots.size() and absf(anchor.y - player_pos.y) <= group_max_dy:
			out.append(g)
		else:
			var copy := g.duplicate(false)
			copy["hotspots"] = kept_hotspots
			if absf(anchor.y - player_pos.y) > group_max_dy:
				copy["anchor_world"] = kept_hotspots[0].get("world_pos", anchor)
			out.append(copy)
	return out

func _is_point_occluded(space: PhysicsDirectSpaceState3D, from: Vector3, target_pos: Vector3, exclude: Array[RID]) -> bool:
	if from.distance_to(target_pos) <= MIN_OCCLUSION_RAY_DIST:
		return false
	if not _ray_blocked(space, from, target_pos, exclude):
		return false
	# Fallback slightly above anchor so props flush with a desk or floor surface are not falsely occluded.
	var lifted := target_pos + OCCLUSION_LIFT_OFFSET
	if from.distance_to(lifted) <= MIN_OCCLUSION_RAY_DIST:
		return false
	return _ray_blocked(space, from, lifted, exclude)

func _ray_blocked(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	_ray_query.from = from
	_ray_query.to = to
	_ray_query.collision_mask = occlusion_collision_mask
	_ray_query.exclude = exclude
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true
	_ray_query.hit_from_inside = false
	var hit: Dictionary = space.intersect_ray(_ray_query)
	if hit.is_empty():
		return false
	var hit_pos: Vector3 = hit.get("position", to)
	return hit_pos.distance_to(to) > OCCLUSION_HIT_MARGIN

func _collect_player_rids() -> Array[RID]:
	var rids: Array[RID] = []
	if not is_inside_tree():
		return rids
	for n in get_tree().get_nodes_in_group(&"player"):
		if n is CollisionObject3D:
			rids.append((n as CollisionObject3D).get_rid())
	return rids

func _collect_target_rids(node: Node, out: Array[RID]) -> void:
	if node is CollisionObject3D:
		out.append((node as CollisionObject3D).get_rid())
	for c in node.get_children():
		if c is CollisionObject3D:
			out.append((c as CollisionObject3D).get_rid())
	var parent := node.get_parent()
	if parent == null or parent == get_parent() or scan_roots.has(parent):
		return
	if parent is CollisionObject3D:
		out.append((parent as CollisionObject3D).get_rid())
	if parent.get_child_count() <= 16:
		for sibling in parent.get_children():
			if sibling is CollisionObject3D:
				out.append((sibling as CollisionObject3D).get_rid())

func _append(groups: Array[Dictionary], seen: Dictionary, g) -> void:
	if not g is Dictionary or (g as Dictionary).is_empty():
		return
	var gid := str(g.get("id", ""))
	if _excluded_ids.has(gid) or seen.has(gid):
		return
	seen[gid] = true
	groups.append(g)

func _scene_interactables() -> Array:
	var out: Array = []
	if not is_inside_tree():
		return out
	var roots := scan_roots if not scan_roots.is_empty() else [get_parent()]
	for node in get_tree().get_nodes_in_group(Interactable.GROUP):
		if not node is Interactable:
			continue
		for r in roots:
			if is_instance_valid(r) and (r == node or r.is_ancestor_of(node)):
				out.append(node)
				break
	return out

func _on_interactable(node: Node, hotspot_id: String, action_id: String, dialogue_id: String) -> void:
	if not is_instance_valid(node):
		return
	if not dialogue_id.is_empty():
		dialogue_requested.emit(dialogue_id)
	action_requested.emit(action_id, {
		"group_id": node.resolved_id() if node.has_method("resolved_id") else str(node.name),
		"hotspot_id": hotspot_id,
		"node": node,
		"dialogue_id": dialogue_id,
	})

func _report(msg: String) -> void:
	if _reported.has(msg):
		return
	_reported[msg] = true
	push_warning("AcademyInteractionDirector contract: " + msg)
