@tool
extends Node
class_name AcademyEnvironmentSystem
## The unified environment field of a level (axioms I–VIII). One system per edited scene /
## running level, created on demand by `of(node)` as an internal (never saved) child of the
## scene root, so editor previews and the running game sample the very same field.
##
## Sources are authored scene nodes (world/environment/Env*3D) in group "env_source", each
## answering `env_kind()` and the duck-typed queries below. Instruments are nodes in group
## "env_sensor" with `env_sample_point() -> Vector3` and `apply_env(sample, system)`; they get
## a fresh sample 3 times a second (editor included).
##
## Source kinds and their queries:
##   "phi"       env_phi_local(p, t) -> float, env_emission(t) -> float   (pockets, leaks)
##   "tide"      env_tide_contains(p) -> bool, env_tide_height(t) -> float, tide_concentration,
##               humidity_bonus, harmless_sea_fog
##   "metric"    env_metric_weight(p) -> float, g_magnitude, curvature (Vector2), time_rate,
##               glass_lag, metric_doppler, priority
##   "boundary"  env_boundary(p, t) -> {pressure, sound, telegraph}
##   "presence"  env_presence(p, t) -> float, env_wake(p, t) -> float
##   "anchor"    env_anchor_contains(p) -> bool (unanchored subgraph)
##   "climate"   one per level: clock / day / danger phase defaults (EnvClimate3D)
## Sources may also implement env_tick(system, dt) for their own time evolution.

const Sample := preload("res://framework/environment/EnvSample.gd")
const RoomGraph := preload("res://framework/environment/EnvRoomGraph.gd")
const NODE_NAME := "__AcademyEnvironment"
const SOURCE_GROUP := &"env_source"
const SENSOR_GROUP := &"env_sensor"

signal hour_chime_started(hour: int)
signal hour_chime_finished(hour: int)
signal danger_phase_changed(phase: int)
signal field_refreshed

enum DangerPhase { PROLOGUE, MAIN }

## Doorway blend half-width (axiom II: 0.5 m transition band on either side of an opening).
const DOORWAY_BAND := 0.5
const GRADIENT_STEP := 0.15
const SENSOR_HZ := 3.0
## Residual draught below this speed counts as "no draught" (rule 04).
const BREEZE_THRESHOLD := 0.15

var graph := RoomGraph.new()
## Seconds of level time since start (editor: scrubbed by the env dock).
var elapsed := 0.0
## Editor only: advance time while true (the dock's play button).
var editor_play := false
var danger_phase: int = DangerPhase.PROLOGUE
var chime_active := false
var _chime_left := 0.0
var _last_hour := -1
var _sources: Array = []
var _sensors: Array = []
var _climate: Node = null
var _refresh_left := 0.0
var _sensor_left := 0.0
## Per phi source: room index and path factors to every room (rebuilt with the graph).
var _phi_reach: Dictionary = {}
var _root: Node = null
## Systems created for a scene still setting up (never stored on the scene: metadata would be saved).
static var _pending := {}

## The system of the scene `node` belongs to (created on first use).
static func of(node: Node) -> AcademyEnvironmentSystem:
	if node == null or not node.is_inside_tree():
		return null
	var root := scene_root_of(node)
	if root == null:
		return null
	var sys := root.get_node_or_null(NODE_NAME) as AcademyEnvironmentSystem
	if sys == null and _pending.has(root.get_instance_id()):
		sys = _pending[root.get_instance_id()] as AcademyEnvironmentSystem
	if sys == null or not is_instance_valid(sys):
		sys = AcademyEnvironmentSystem.new()
		sys.name = NODE_NAME
		sys._root = root
		_pending[root.get_instance_id()] = sys
		# While the scene is still setting up its children (instruments asking from their
		# _ready), the system joins on the next idle frame.
		if root.is_node_ready():
			root.add_child(sys, false, Node.INTERNAL_MODE_BACK)
			sys.refresh()
		else:
			root.add_child.call_deferred(sys, false, Node.INTERNAL_MODE_BACK)
	return sys

static func _is_level_container(n: Node) -> bool:
	if n == null:
		return false
	var lvl := n.get_node_or_null("Level")
	if lvl != null and "audit_report" in lvl:
		return true
	for c in n.get_children():
		if c.has_method("env_kind") and str(c.env_kind()) == "climate":
			return true
	return false

static func scene_root_of(node: Node) -> Node:
	if node == null:
		return null
	var tree := node.get_tree()
	if tree == null:
		return node
	var probe := node
	while probe != null and probe != tree.root:
		if _is_level_container(probe):
			return probe
		probe = probe.get_parent()
	if Engine.is_editor_hint():
		var edited := tree.edited_scene_root
		if edited != null and (edited == node or edited.is_ancestor_of(node)):
			return edited
	var cur := tree.current_scene
	if cur != null and (cur == node or cur.is_ancestor_of(node)):
		return cur
	var n := node
	while n.get_parent() != null and n.get_parent() != tree.root:
		n = n.get_parent()
	return n

func _ready() -> void:
	if _root == null:
		_root = get_parent()
	_pending.erase(_root.get_instance_id() if _root != null else 0)
	refresh()
	if _climate != null:
		danger_phase = int(_climate.get("danger_phase"))

# ── clock (P1: 1 game minute = seconds_per_minute real seconds) ───────────────

func seconds_per_minute() -> float:
	return float(_climate.get("seconds_per_minute")) if _climate != null else 10.0

func start_minutes() -> float:
	return float(_climate.get("start_minutes")) if _climate != null else 218.0

func clock_minutes() -> float:
	return start_minutes() + elapsed / maxf(0.01, seconds_per_minute())

func clock_text() -> String:
	var m := int(floor(clock_minutes()))
	return "%02d:%02d" % [(m / 60) % 24, m % 60]

## Real seconds until the next hourly chime.
func seconds_to_chime() -> float:
	var m := clock_minutes()
	return (ceil((m + 0.0001) / 60.0) * 60.0 - m) * seconds_per_minute()

func set_clock_minutes(minutes: float) -> void:
	elapsed = maxf(0.0, (minutes - start_minutes()) * seconds_per_minute())
	_last_hour = int(floor(clock_minutes() / 60.0))
	_push_sensors()

## 0 = night, 1 = full day (axiom VIII); the climate may pin it.
func daylight() -> float:
	if _climate != null and float(_climate.get("day_override")) >= 0.0:
		return float(_climate.get("day_override"))
	var h := fposmod(clock_minutes() / 60.0, 24.0)
	if h < 5.5 or h > 19.5:
		return 0.0
	if h < 7.0:
		return (h - 5.5) / 1.5
	if h > 18.0:
		return (19.5 - h) / 1.5
	return 1.0

func set_danger_phase(phase: int) -> void:
	if phase == danger_phase:
		return
	danger_phase = phase
	danger_phase_changed.emit(phase)

func is_lethal() -> bool:
	return danger_phase == DangerPhase.MAIN

## Fire the hourly chime now (tests, the testbed's "jump to the hour" button).
func ring_chime() -> void:
	var hour := int(floor(clock_minutes() / 60.0))
	chime_active = true
	_chime_left = chime_seconds()
	hour_chime_started.emit(hour)
	for s in _sources:
		if is_instance_valid(s) and s.has_method("env_on_chime"):
			s.env_on_chime(self, hour)

func chime_seconds() -> float:
	return float(_climate.get("chime_seconds")) if _climate != null else 8.0

# ── per-frame ─────────────────────────────────────────────────────────────────

func _process(dt: float) -> void:
	var running := not Engine.is_editor_hint() or editor_play
	if running:
		elapsed += dt
		var hour := int(floor(clock_minutes() / 60.0))
		if _last_hour < 0:
			_last_hour = hour
		elif hour != _last_hour:
			_last_hour = hour
			ring_chime()
		if chime_active:
			_chime_left -= dt
			if _chime_left <= 0.0:
				chime_active = false
				hour_chime_finished.emit(hour)
	for s in _sources:
		if is_instance_valid(s) and s.has_method("env_tick"):
			s.env_tick(self, dt if running else 0.0)
	_refresh_left -= dt
	if _refresh_left <= 0.0:
		refresh()
	_sensor_left -= dt
	if _sensor_left <= 0.0:
		_sensor_left = 1.0 / SENSOR_HZ
		_push_sensors()

## Re-read sources, sensors and the room graph (cheap; also every half second).
func refresh() -> void:
	_refresh_left = 0.5
	if _root == null or not is_instance_valid(_root) or not is_inside_tree():
		return
	_sources.clear()
	_sensors.clear()
	_climate = null
	for n in get_tree().get_nodes_in_group(SOURCE_GROUP):
		if not _root.is_ancestor_of(n) or not n.has_method("env_kind"):
			continue
		if n is Node3D and not (n as Node3D).is_visible_in_tree():
			continue
		if "enabled" in n and not bool(n.get("enabled")):
			continue
		if n.env_kind() == "climate":
			_climate = n
		else:
			_sources.append(n)
	for n in get_tree().get_nodes_in_group(SENSOR_GROUP):
		if _root.is_ancestor_of(n):
			_sensors.append(n)
	graph.build(_root)
	_phi_reach.clear()
	for s in _sources:
		if s.env_kind() == "phi":
			var r := graph.room_at((s as Node3D).global_position)
			_phi_reach[s.get_instance_id()] = {"room": r, "reach": graph.reach_from(r, hop_decay())}
	field_refreshed.emit()

func hop_decay() -> float:
	return float(_climate.get("hop_decay")) if _climate != null else 0.45

func sources(kind := "") -> Array:
	return _sources.filter(func(s): return is_instance_valid(s) and (kind == "" or s.env_kind() == kind))

func climate() -> Node:
	return _climate

func _push_sensors() -> void:
	for s in _sensors:
		if is_instance_valid(s) and s.is_inside_tree():
			s.apply_env(sample(s.env_sample_point()), self)

# ── sampling ──────────────────────────────────────────────────────────────────

func sample(p: Vector3) -> EnvSample:
	var s := Sample.new()
	var t := elapsed
	var room := graph.room_at(p)
	s.room_id = graph.room_id(room)
	var floor_y := graph.floor_y(room, 0.0)
	var day := daylight()
	if _climate != null:
		s.humidity = lerpf(float(_climate.night_humidity), float(_climate.day_humidity), day)
		s.temperature = lerpf(float(_climate.night_temperature), float(_climate.day_temperature), day)
	# Floor tide (01) and sea fog decoy.
	for tide in sources("tide"):
		if not tide.env_tide_contains(p):
			continue
		var h: float = tide.env_tide_height(t)
		s.humidity = clampf(s.humidity + float(tide.humidity_bonus), 0.0, 1.0)
		s.temperature -= 2.0 * float(tide.humidity_bonus)
		if bool(tide.harmless_sea_fog):
			s.sea_fog = maxf(s.sea_fog, clampf(h / 0.4, 0.0, 1.0))
		else:
			s.tide_height = maxf(s.tide_height, h)
	s.phi = phi_at(p, room, floor_y)
	s.grad_phi = Vector3(
		phi_at(p + Vector3(GRADIENT_STEP, 0, 0), -2, floor_y) - phi_at(p - Vector3(GRADIENT_STEP, 0, 0), -2, floor_y),
		phi_at(p + Vector3(0, GRADIENT_STEP, 0), -2, floor_y) - phi_at(p - Vector3(0, GRADIENT_STEP, 0), -2, floor_y),
		phi_at(p + Vector3(0, 0, GRADIENT_STEP), -2, floor_y) - phi_at(p - Vector3(0, 0, GRADIENT_STEP), -2, floor_y)) / (2.0 * GRADIENT_STEP)
	s.wind = wind_at(p, room)
	s.draught_free = s.wind.length() < BREEZE_THRESHOLD
	# Metric and optics (axiom IV): base + field coupling + independent distortion.
	var g_mag := Sample.G_STANDARD
	var curv := Vector2.ZERO
	var rate := 1.0
	var lag := 0.0
	var dop := 0.0
	var zones := sources("metric")
	zones.sort_custom(func(a, b): return int(a.priority) < int(b.priority))
	for z in zones:
		var w: float = z.env_metric_weight(p)
		if w <= 0.0:
			continue
		g_mag = lerpf(g_mag, float(z.g_magnitude), w)
		curv = curv.lerp(z.curvature, w)
		rate = lerpf(rate, float(z.time_rate), w)
		lag = lerpf(lag, float(z.glass_lag), w)
		dop = lerpf(dop, float(z.metric_doppler), w)
	var coupling := float(_climate.get("glass_phi_coupling")) if _climate != null else 0.4
	s.glass_lag = lag + coupling * s.phi
	s.time_rate = clampf(rate, 0.0, 4.0)
	s.metric_doppler = dop
	var down := sqrt(maxf(0.0, g_mag * g_mag - curv.length_squared()))
	s.g_eff = Vector3(curv.x, -down, curv.y)
	# Boundary (axiom V).
	for b in sources("boundary"):
		var info: Dictionary = b.env_boundary(p, t)
		if float(info.get("pressure", 0.0)) > s.boundary_pressure:
			s.boundary_pressure = float(info.pressure)
			s.exterior_sound = str(info.get("sound", ""))
		s.boundary_telegraph = s.boundary_telegraph or bool(info.get("telegraph", false))
	# Presence and wake (axiom VI).
	for c in sources("presence"):
		s.presence = maxf(s.presence, c.env_presence(p, t))
		s.wake = maxf(s.wake, c.env_wake(p, t))
	for a in sources("anchor"):
		if a.env_anchor_contains(p):
			s.anchored = false
	return s

## Field potential: local analytic sources of this room + graph diffusion from other rooms,
## blended across doorways; plus the heavy floor layer below its tide line.
## room = -2: look it up (gradient probes).
func phi_at(p: Vector3, room := -2, floor_y := 0.0) -> float:
	if room == -2:
		room = graph.room_at(p)
		floor_y = graph.floor_y(room, floor_y)
	var t := elapsed
	var total := 0.0
	for src in sources("phi"):
		var info: Dictionary = _phi_reach.get(src.get_instance_id(), {})
		var src_room := int(info.get("room", -1))
		if src_room == room or src_room < 0 or room < 0:
			total += float(src.env_phi_local(p, t))
		else:
			total += _diffused(src, info, room, p, t)
	for tide in sources("tide"):
		if bool(tide.harmless_sea_fog) or not tide.env_tide_contains(p):
			continue
		var h: float = tide.env_tide_height(t)
		var above := p.y - (tide as Node3D).global_position.y
		total += float(tide.tide_concentration) * clampf((h - above) / 0.08 + 0.5, 0.0, 1.0)
	return total

## Diffused share in `room`, cross-faded with the neighbour's share inside the doorway band.
func _diffused(src: Node, info: Dictionary, room: int, p: Vector3, t: float) -> float:
	var reach: PackedFloat32Array = info.reach
	var emission: float = src.env_emission(t)
	var base_own := emission * (reach[room] if room < reach.size() else 0.0)
	if base_own <= 0.0001:
		return 0.0
	# Attenuate gently with distance from the highest-reach conducting portal so -grad(phi)
	# points back toward the leaking doorway throughout the neighbour room (axiom II).
	var best_upstream_d := INF
	var best_upstream_reach := -1.0
	for portal in graph.portals_of(room):
		if portal.b < 0 or RoomGraph.conductance(portal) <= 0.0:
			continue
		var other: int = portal.b if portal.a == room else portal.a
		var r_other := reach[other] if other < reach.size() else 0.0
		if r_other > (reach[room] if room < reach.size() else 0.0) + 0.0001:
			var dp := Vector2(p.x - portal.centre.x, p.z - portal.centre.z).length()
			if r_other > best_upstream_reach + 0.001 or (absf(r_other - best_upstream_reach) <= 0.001 and dp < best_upstream_d):
				best_upstream_reach = r_other
				best_upstream_d = dp
	var own := base_own * (exp(-best_upstream_d / 9.0) if best_upstream_d < INF else 1.0)
	var best_d := DOORWAY_BAND
	var blended := own
	for portal in graph.portals_of(room):
		if portal.b < 0 or RoomGraph.conductance(portal) <= 0.0:
			continue
		var d := Vector2(p.x - portal.centre.x, p.z - portal.centre.z).length()
		if d >= best_d:
			continue
		best_d = d
		var other: int = portal.b if portal.a == room else portal.a
		var their := emission * (reach[other] if other < reach.size() else 0.0)
		if other == int(info.room):
			their = float(src.env_phi_local(portal.centre, t))
		blended = lerpf(their, own, 0.5 + 0.5 * d / DOORWAY_BAND)
	return blended

## Real draught: open exterior openings blow inward; open inner doors pass a share on.
func wind_at(p: Vector3, room := -2) -> Vector3:
	if room == -2:
		room = graph.room_at(p)
	if room < 0:
		return Vector3.ZERO
	var strength := float(_climate.get("exterior_draught")) if _climate != null else 0.8
	var w := Vector3.ZERO
	for portal in graph.portals:
		var open := RoomGraph.openness(portal)
		if open <= 0.0:
			continue
		var d := Vector2(p.x - portal.centre.x, p.z - portal.centre.z).length()
		if portal.b < 0 and portal.a == room:
			w += -Vector3(portal.normal) * strength * open * exp(-d / 3.5)
		elif portal.b >= 0 and (portal.a == room or portal.b == room):
			var src_room: int = portal.a if portal.b == room else portal.b
			var src_draught := _room_draught(src_room) * RoomGraph.conductance(portal) * 0.6
			if src_draught > 0.0:
				var dir: Vector3 = portal.normal if portal.b == room else -Vector3(portal.normal)
				w += dir * src_draught * exp(-d / 3.0)
	return w

func _room_draught(room: int) -> float:
	var strength := float(_climate.get("exterior_draught")) if _climate != null else 0.8
	var total := 0.0
	for portal in graph.portals:
		if portal.b < 0 and portal.a == room:
			total += strength * RoomGraph.openness(portal)
	return total

## Grid of scalar samples over an XZ rectangle at height y (editor overlay, tests).
func sample_grid(rect: Rect2, y: float, step: float, channel: String) -> Array:
	var rows: Array = []
	var z := rect.position.y
	while z <= rect.end.y + 0.001:
		var row := PackedFloat32Array()
		var x := rect.position.x
		while x <= rect.end.x + 0.001:
			row.append(sample(Vector3(x, y, z)).scalar(channel))
			x += step
		rows.append(row)
		z += step
	return rows
