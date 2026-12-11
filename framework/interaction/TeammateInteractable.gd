@tool
extends "res://framework/interaction/AcademyInteractable.gd"
class_name TeammateInteractable
## A teammate is selected and ordered exactly like an object: one interaction group in the
## DualModeInteractionHud, its orders are the group's hotspots (C+: mouse wheel / 1–4 picks the
## verb; Detroit: the hotspots sit on his body — hand "stop / hold it", shoulder "pull back",
## head "ask", body "come / follow"). Same three states, same E.
##
## Teammate differences are data, not a second UI:
##   - larger distances (you call out to a teammate, you don't touch him): 6 / 9 / 14 m and a
##     wider aim cone;
##   - urgent orders (e.g. "Stop!" during a rule-mistake wind-up) force-select the group;
##   - Q calls the nearest teammate: `summon()` force-selects his group for a few seconds;
##   - orders that need a place ("Go there") switch to pointing: a second group at the aim
##     point offers "Send him here"; E confirms, Esc / Q cancels.
##
## The teammate node (the parent, or `provider_path`) implements
##   teammate_orders() -> Array[{id, verb_zh, verb_en, part: "head"|"shoulder"|"hand"|"body",
##                               urgent: bool, needs_point: bool}]
##   on_teammate_order(id: String, ctx: Dictionary)   ctx: {point: Vector3} for pointed orders

const PARTS := {
	"head": Vector3(0.0, 1.68, 0.0),
	"shoulder": Vector3(0.24, 1.42, 0.0),
	"hand": Vector3(0.36, 1.0, 0.18),
	"body": Vector3(0.0, 1.15, 0.0),
}
const SUMMON_SECONDS := 4.0
const POINT_SECONDS := 8.0

static var _pointing: TeammateInteractable = null

@export var provider_path: NodePath
@export_range(10.0, 60.0, 1.0) var aim_half_angle := 38.0

## Set by AcademyInteractionDirector before describe(): {camera, player_pos, …}.
var view_context: Dictionary = {}
var _summoned_until := 0.0
var _point_order := ""
var _point_until := 0.0
var _cached_aim_point: Variant = null
var _has_cached_aim_point := false

func _init() -> void:
	verb_zh = "交谈"
	verb_en = "Talk"
	anchor_offset = Vector3(0, 1.95, 0)
	dist_selected = 6.0
	dist_activatable = 9.0
	dist_potential = 14.0

func provider() -> Node:
	var p := get_node_or_null(provider_path) if not provider_path.is_empty() else get_parent()
	return p

func orders() -> Array:
	var p := provider()
	if p == null or not p.has_method("teammate_orders"):
		return []
	return p.teammate_orders()

## Q: bring this teammate's orders up in the HUD for a moment, wherever you look.
func summon(seconds := SUMMON_SECONDS) -> void:
	_summoned_until = maxf(_summoned_until, _now() + seconds)

func summoned() -> bool:
	return _now() < _summoned_until

func pointing() -> bool:
	return _pointing == self and _now() < _point_until

static func current_pointing() -> TeammateInteractable:
	if _pointing != null and is_instance_valid(_pointing) and _pointing.pointing():
		return _pointing
	return null

## Esc / Q while choosing a place.
static func cancel_pointing() -> bool:
	if current_pointing() == null:
		_pointing = null
		return false
	_pointing._point_order = ""
	_pointing = null
	return true

## Game time (physics steps), not the wall clock: a summon lasts the same in play, while paused
## frames do not tick it away, and in fixed-fps / headless runs.
static func _now() -> float:
	return float(Engine.get_physics_frames()) / float(maxi(1, Engine.physics_ticks_per_second))

func describe(flags: Dictionary, on_activate: Callable = Callable()) -> Dictionary:
	if not enabled or not is_visible_in_tree():
		return {}
	if not unlock_flag.is_empty() and not bool(flags.get(unlock_flag, false)):
		return {}
	var gid := resolved_id()
	var list := orders()
	if list.is_empty():
		return {}
	var urgent := false
	var used := {}
	var hotspots: Array = []
	for o: Dictionary in list:
		var oid := str(o.get("id", ""))
		if oid.is_empty():
			continue
		var part := str(o.get("part", "body"))
		var base: Vector3 = PARTS.get(part, PARTS.body)
		var stack := int(used.get(part, 0))
		used[part] = stack + 1
		var wpos := global_transform * (base + Vector3(0, 0.16 * stack, 0))
		var hid := "%s.%s" % [gid, oid]
		var h := Schema.hotspot(hid, display_title(), R18n.pick(str(o.get("verb_zh", oid)), str(o.get("verb_en", oid))),
			wpos, _order_callable(hid, o, on_activate), {"action_id": "teammate:" + oid, "order_id": oid})
		if bool(o.get("urgent", false)):
			h["force_selected"] = true
			urgent = true
		hotspots.append(h)
	if hotspots.is_empty():
		return {}
	var is_pointing := pointing()
	return Schema.group(gid, display_title(), anchor_world(), hotspots, {
		"dist_selected": dist_selected,
		"dist_activatable": dist_activatable,
		"dist_potential": dist_potential,
		"aim_half_angle": aim_half_angle,
		"force_selected": (urgent or summoned()) and not is_pointing,
		# Beats an object's force-selection: a called / urgent teammate wins the tie.
		"force_priority": 0 if is_pointing else (2 if urgent else (1 if summoned() else 0)),
		"teammate": true,
	})

## The pointing group ("Send him here" at the aim point) while a place is being chosen.
func describe_pointing(on_activate: Callable = Callable()) -> Dictionary:
	if not pointing():
		return {}
	var at = aim_point()
	if at == null:
		return {}
	var gid := resolved_id() + ".target"
	var cb := func() -> void:
		var oid := _point_order
		_point_order = ""
		_pointing = null
		_has_cached_aim_point = false
		_cached_aim_point = null
		var p := provider()
		if p != null and p.has_method("on_teammate_order"):
			p.on_teammate_order(oid, {"point": at})
		activated.emit(gid, "teammate:" + oid)
		if on_activate.is_valid():
			on_activate.call(self, gid, "teammate:" + oid, "")
	return Schema.single(gid, R18n.pick("目标位置", "Target"), at, R18n.pick("让%s去这里" % display_title(), "Send %s here" % display_title()), cb,
		{"force_selected": true, "force_priority": 3, "teammate": true})

func _order_callable(hid: String, o: Dictionary, on_activate: Callable) -> Callable:
	var oid := str(o.get("id", ""))
	var needs_point := bool(o.get("needs_point", false))
	return func() -> void:
		if needs_point:
			_summoned_until = 0.0
			_point_order = oid
			_point_until = _now() + POINT_SECONDS
			_pointing = self
			_has_cached_aim_point = false
			return
		var p := provider()
		if p != null and p.has_method("on_teammate_order"):
			p.on_teammate_order(oid, {})
		activated.emit(hid, "teammate:" + oid)
		if on_activate.is_valid():
			on_activate.call(self, hid, "teammate:" + oid, "")

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if pointing():
		_cached_aim_point = _compute_aim_point_physics()
		_has_cached_aim_point = true
	else:
		_has_cached_aim_point = false
		_cached_aim_point = null

## Floor point under the view centre (the place a pointed order goes to).
## Physics raycasts run exclusively in _physics_process(); _process() callers read the cached hit.
func aim_point():
	if Engine.is_in_physics_frame():
		_cached_aim_point = _compute_aim_point_physics()
		_has_cached_aim_point = true
		return _cached_aim_point
	if _has_cached_aim_point:
		return _cached_aim_point
	return _fallback_floor_aim_point()

func _compute_aim_point_physics():
	var cam = view_context.get("camera", null)
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		return null
	var world: World3D = cam.get_world_3d()
	if world == null:
		return _fallback_floor_aim_point()
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_basis.z
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var exclude := _collect_aim_exclude_rids()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 30.0, 0xFFFFFFFF, exclude)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	q.hit_from_inside = false
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		return hit.position
	return _fallback_floor_aim_point()

func _fallback_floor_aim_point():
	var cam = view_context.get("camera", null)
	if cam == null or not is_instance_valid(cam) or not cam.is_inside_tree():
		return null
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_basis.z
	var floor_y := float(view_context.get("player_pos", Vector3.ZERO).y)
	if absf(dir.y) < 0.01:
		return null
	var t := (floor_y - from.y) / dir.y
	if t > 0.0 and t < 30.0:
		return from + dir * t
	return null

func _collect_aim_exclude_rids() -> Array[RID]:
	var rids: Array[RID] = []
	_append_collision_rids(self, rids)
	var p := provider()
	if p != null and is_instance_valid(p):
		_append_collision_rids(p, rids)
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group(&"player"):
			if is_instance_valid(n):
				_append_collision_rids(n, rids)
	return rids

func _append_collision_rids(root: Node, out: Array[RID]) -> void:
	if root is CollisionObject3D:
		var rid := (root as CollisionObject3D).get_rid()
		if not out.has(rid):
			out.append(rid)
	for c in root.get_children():
		if c is CollisionObject3D:
			var crid := (c as CollisionObject3D).get_rid()
			if not out.has(crid):
				out.append(crid)
