@tool
class_name CustodianPresence3D
extends "res://world/environment/EnvFieldPiece3D.gd"
## The unseen custodian walking its route (axiom VI). The mind's blind spot hides the body, but
## not what light does with it: it casts a shadow with no owner (SHADOWS_ONLY caster, rule 05),
## it shows in glass as someone who is not in the room (a figure only the glass-reflection
## cameras render, layer GLASS_LAYER, rule 06), and where it passes a latched door its
## undispersed wake springs the latch (rule 07). Route points are plan handles (p0, p1, …).

const GLASS_LAYER := 20
const LATCH_GROUP := &"env_latch"

@export var path := PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, 6)]):
	set(v): path = v; shape_changed()
@export_range(0.1, 4.0, 0.05) var speed := 0.8
@export var loop := true
@export var active := true:
	set(v): active = v; _field_changed()
@export_range(0.3, 4.0, 0.05) var presence_radius := 1.2
@export_range(1.0, 120.0, 0.5) var wake_decay := 25.0
@export_range(1.4, 2.4, 0.01) var figure_height := 1.86

## Wake marks: {pos: Vector3, t: float}
var wakes: Array = []
var _caster: MeshInstance3D
var _figure: MeshInstance3D
var _entity: Node3D
var _entity_revealed := false
var _entity_pos := Vector3.ZERO
var _woken := {}
## Consequence override (approach): a walk from where the route had it to a point.
var _ap_on := false
var _ap_from := Vector3.ZERO
var _ap_to := Vector3.ZERO
var _ap_age := 0.0
var _ap_sec := 1.0
var _ap_was_active := true

func env_kind() -> String:
	return "presence"

func env_color() -> Color:
	return Color(0.62, 0.62, 0.7)

func plan_label() -> String:
	return "代管者路线 %.1f m/s" % speed

func route_length() -> float:
	var l := 0.0
	for i in range(1, path.size()):
		l += path[i - 1].distance_to(path[i])
	return l

## Violation consequence: wake the custodian if need be and walk it from its current route position
## (or `from`) to `stop_dist` short of `point` in `seconds`. It stays there until `release()`.
func approach(point: Vector3, seconds: float, stop_dist := 1.2, from := Vector3.INF) -> void:
	var sys := EnvSystem.of(self)
	var start: Vector3 = from if from != Vector3.INF else position_at(sys.elapsed if sys != null else 0.0)
	if not _ap_on:
		_ap_was_active = active
	var back := Vector3(start.x - point.x, 0.0, start.z - point.z)
	back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	_ap_from = start
	_ap_to = Vector3(point.x, start.y, point.z) + back * stop_dist
	_ap_age = 0.0
	_ap_sec = maxf(0.05, seconds)
	_ap_on = true
	active = true

## Back to the authored route (and to the on/off state it had before `approach`).
func release() -> void:
	if not _ap_on:
		return
	_ap_on = false
	wakes.clear()
	_woken.clear()
	active = _ap_was_active

func approaching() -> bool:
	return _ap_on

## World position at level time t.
func position_at(t: float) -> Vector3:
	if _ap_on:
		var k := clampf(_ap_age / _ap_sec, 0.0, 1.0)
		return _ap_from.lerp(_ap_to, k * k * (3.0 - 2.0 * k))
	if path.is_empty():
		return global_position
	if path.size() == 1 or route_length() <= 0.001:
		return global_transform * path[0]
	var total := route_length()
	var s := t * speed
	if loop:
		# Walk there and back along the open route.
		s = fposmod(s, total * 2.0)
		if s > total:
			s = total * 2.0 - s
	else:
		s = minf(s, total)
	for i in range(1, path.size()):
		var seg := path[i - 1].distance_to(path[i])
		if s <= seg or i == path.size() - 1:
			return global_transform * path[i - 1].lerp(path[i], clampf(s / maxf(seg, 0.001), 0.0, 1.0))
		s -= seg
	return global_transform * path[path.size() - 1]

func env_presence(p: Vector3, t: float) -> float:
	if not active:
		return 0.0
	var d := Vector2(p.x, p.z).distance_to(Vector2(position_at(t).x, position_at(t).z))
	return exp(-d * d / (2.0 * presence_radius * presence_radius))

func env_wake(p: Vector3, t: float) -> float:
	var w := 0.0
	for mark in wakes:
		var age: float = t - float(mark.t)
		if age < 0.0:
			continue
		w = maxf(w, exp(-p.distance_squared_to(mark.pos) / 0.8) * exp(-age / wake_decay))
	return w

func env_tick(sys, dt: float) -> void:
	if _ap_on:
		_ap_age += dt
	var here := position_at(sys.elapsed)
	if is_instance_valid(_caster):
		_caster.global_position = here + Vector3(0, figure_height * 0.5, 0)
		_caster.visible = active
	if is_instance_valid(_figure):
		_figure.global_position = here + Vector3(0, figure_height * 0.5, 0)
		_figure.visible = active
	if is_instance_valid(_entity):
		_entity.visible = _entity_revealed
		if _entity_revealed:
			_entity.global_position = _entity_pos
	if not active or Engine.is_editor_hint():
		return
	for latch in get_tree().get_nodes_in_group(LATCH_GROUP):
		if not (latch is Node3D):
			continue
		var near := Vector2(here.x, here.z).distance_to(Vector2(latch.global_position.x, latch.global_position.z)) < 0.9
		var id: int = latch.get_instance_id()
		if near and not _woken.get(id, false):
			wakes.append({"pos": latch.global_position, "t": sys.elapsed})
		_woken[id] = near
	while wakes.size() > 32:
		wakes.pop_front()

## Drawn as an open line on the plan (a path, not an area).
func plan_open_path() -> bool:
	return true

func plan_outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in path:
		out.append(to_plan(p))
	return out

func plan_handles() -> Array:
	var out: Array = []
	for i in path.size():
		out.append({"id": StringName("p%d" % i), "position": to_plan(path[i])})
	return out

func set_plan_handle(id: StringName, plan_position: Vector2) -> void:
	var i := str(id).trim_prefix("p").to_int()
	if i < 0 or i >= path.size():
		return
	var next := path.duplicate()
	next[i] = from_plan(plan_position, path[i].y)
	path = next

func plan_insert_handle(plan_position: Vector2) -> bool:
	var next := path.duplicate()
	next.append(from_plan(plan_position))
	path = next
	return true

func plan_remove_handle(id: StringName) -> bool:
	var i := str(id).trim_prefix("p").to_int()
	if path.size() <= 2 or i < 0 or i >= path.size():
		return false
	var next := path.duplicate()
	next.remove_at(i)
	path = next
	return true

func shape_key() -> Array:
	return [path]

func rebuild() -> void:
	clear_generated()
	var body := CapsuleMesh.new()
	body.radius = 0.26
	body.height = figure_height
	# The shadow with no owner: invisible itself, it still blocks light.
	_caster = MeshInstance3D.new()
	_caster.name = "UnownedShadow"
	_caster.mesh = body
	_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_generated(_caster)
	# Seen only in glass (reflection cameras render GLASS_LAYER; player cameras never do).
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.08, 0.1)
	_figure = MeshInstance3D.new()
	_figure.name = "GlassFigure"
	_figure.mesh = body
	_figure.material_override = dark
	_figure.layers = 1 << (GLASS_LAYER - 1)
	_figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_generated(_figure)
	_caster.position = path[0] + Vector3(0, figure_height * 0.5, 0) if not path.is_empty() else Vector3.ZERO
	_figure.position = _caster.position
	_entity = _build_unconverged_entity()
	_entity.visible = false
	add_generated(_entity)
	if not show_markers() or path.size() < 2:
		return
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, marker_material(0.8))
	for p in path:
		lines.surface_add_vertex(p + Vector3(0, 0.06, 0))
	lines.surface_end()
	var mi := MeshInstance3D.new()
	mi.name = "CustodianRoute"
	mi.mesh = lines
	add_generated(mi)
	add_sphere_marker(0.3, path[0] + Vector3(0, 1.0, 0), 0.25)
	add_tag(plan_label(), 2.2).position = path[0] + Vector3(0, 2.2, 0)

## Axiom VI: reveal the motionless unconverged custodian silhouette (stands still watching back;
## looking away lets the player escape, staring 2.5-3.5 s triggers cognitive overload).
func reveal_entity(world_pos: Vector3, face_target: Vector3) -> void:
	_entity_pos = Vector3(world_pos.x, world_pos.y, world_pos.z)
	_entity_revealed = true
	if is_instance_valid(_entity):
		_entity.global_position = _entity_pos
		var to := Vector3(face_target.x - _entity_pos.x, 0.0, face_target.z - _entity_pos.z)
		if to.length() > 0.05:
			_entity.rotation.y = atan2(to.x, to.z)
		_entity.visible = true

func hide_entity() -> void:
	_entity_revealed = false
	if is_instance_valid(_entity):
		_entity.visible = false

func entity_revealed() -> bool:
	return _entity_revealed

func entity_position() -> Vector3:
	return _entity_pos

func _build_unconverged_entity() -> Node3D:
	var root_e := Node3D.new()
	root_e.name = "UnconvergedEntity"
	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(0.03, 0.03, 0.045)
	core_mat.roughness = 0.95
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.45, 0.52, 0.68, 0.24)
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Tall Victorian butler coat + shoulders + head + brimmed hat silhouette.
	var coat := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.19; cm.bottom_radius = 0.30; cm.height = 1.38
	coat.mesh = cm; coat.material_override = core_mat; coat.position = Vector3(0, 0.72, 0)
	root_e.add_child(coat)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.13; hm.height = 0.28
	head.mesh = hm; head.material_override = core_mat; head.position = Vector3(0, 1.56, 0)
	root_e.add_child(head)
	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.22; bm.bottom_radius = 0.22; bm.height = 0.025
	brim.mesh = bm; brim.material_override = core_mat; brim.position = Vector3(0, 1.68, 0)
	root_e.add_child(brim)
	var crown := MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 0.12; crm.bottom_radius = 0.13; crm.height = 0.18
	crown.mesh = crm; crown.material_override = core_mat; crown.position = Vector3(0, 1.78, 0)
	root_e.add_child(crown)
	# Subtle double-edge geometric ghost offset (unconverged dimensional shell).
	for off in [Vector3(0.05, 0.02, -0.02), Vector3(-0.05, -0.01, 0.02)]:
		var ghost := MeshInstance3D.new()
		var gm := CapsuleMesh.new()
		gm.radius = 0.24; gm.height = figure_height
		ghost.mesh = gm; ghost.material_override = rim_mat
		ghost.position = Vector3(0, figure_height * 0.5, 0) + off
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root_e.add_child(ghost)
	return root_e
