@tool
class_name FoucaultPendulum3D
extends GothicHallPiece3D
## Suspended brass Foucault pendulum over the flush meridian dial (MeridianWell), with the
## calibration bezel, perimeter railing and essence light. The node sits on the dial centre.
## Axiom I/IV: the pendulum carries no anomaly switch. It reads g_eff from the environment field
## at its dial: period = 2π√(L/|g|) with L = 12.24 m (7.02 s under standard gravity), the
## horizontal part of g pulls the swing off centre. The opening hall's 8.1 s comes from the
## authored EnvMetricZone3D tagged "hall" (g ≈ 7.37 m/s²); set_drift_state() switches that zone.

const MeridianWell := preload("res://world/hall/props/MeridianWell.gd")
const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")
const GRAVITY_STANDARD := 9.80665
const NORMAL_PERIOD_S := 7.0196 # 2*pi*sqrt(12.24/9.80665)
const DRIFT_PERIOD_S := 8.1

## Suspension height (the vault crown).
@export var ceiling_height := CROWN_H + 0.02:
	set(v): ceiling_height = v; changed()
## Dial size in floor cells (square, centred on the node).
@export_range(2, 8, 2) var well_cells := 4:
	set(v):
		well_cells = clampi(v + (v % 2), 2, 8)
		shape_changed()
@export var flush_dial := true:
	set(v): flush_dial = v; changed()
## The rail blocks bodies (the hall: nobody walks into the bob's sweep). Off only where a compact
## fixture packs actors inside the rail on purpose (the rule/env testbed).
@export var solid_rail := true:
	set(v): solid_rail = v; changed()
## Physical length used for the period (the real hall pendulum, not the drawn cable).
@export var pendulum_length := 12.24
## True while the field makes the swing abnormal (period off by > 0.2 s or off centre).
var drifting: bool:
	get: return absf(_period - NORMAL_PERIOD_S) > 0.2 or _g_horizontal.length() > 0.05
## Swing in the editor viewport too.
@export var preview_swing := false

var pendulum_pivot: Node3D
var pendulum_bob: Node3D
var drift_bezel: MeshInstance3D
var essence_light: OmniLight3D
var _time := 0.0
var _phase := 0.0
var _drift_angle := 0.24

func shape_key() -> Array: return [well_cells]
func plan_outline() -> PackedVector2Array:
	var h := well_cells * 0.5
	return _rect_outline(Rect2(-h, -h, well_cells, well_cells))

## Dial cells in structure space (no floor tiles are laid there).
func well_rect() -> Rect2i:
	var c := to_plan(Vector3.ZERO)
	var half := well_cells / 2
	return Rect2i(Vector2i(roundi(c.x) - half, roundi(c.y) - half), Vector2i(well_cells, well_cells))

var _period := NORMAL_PERIOD_S
var _g_horizontal := Vector2.ZERO
var _metric_doppler := 0.0
var _doppler_mat: StandardMaterial3D
var _sample_left := 0.0
var _shown_drift := -1

## Seconds from the bob to its nearest pass through the lowest point (0 = right at the bottom).
## The bob is at the bottom when sin(phase) = 0, i.e. twice per period.
func seconds_from_bottom() -> float:
	var half := fposmod(_phase, PI)
	return minf(half, PI - half) * _period / TAU

## Signed offset to the nearest bottom pass: < 0 the bob is still approaching it (a press now is
## early), > 0 it has just passed (a press now is late).
func signed_seconds_from_bottom() -> float:
	var half := fposmod(_phase, PI)
	return (half if half < PI * 0.5 else half - PI) * _period / TAU

## 0 right after a bottom pass, rising to 1 at the next one (the timing ring's charge).
func bottom_progress() -> float:
	return fposmod(_phase, PI) / PI

func get_pendulum_period_sec() -> float:
	_read_field()
	return snappedf(_period, 0.1)

## Sample g_eff at the dial (instrument reading, axiom I).
func _read_field() -> void:
	if not is_inside_tree():
		return
	var sys := EnvSystem.of(self)
	if sys == null:
		return
	if sys.graph.rooms.is_empty() and sys.sources().is_empty():
		sys.refresh()
	var s: EnvSample = sys.sample(global_position + Vector3(0, 0.5, 0))
	_period = s.pendulum_period(pendulum_length)
	_g_horizontal = s.g_horizontal()
	_metric_doppler = s.metric_doppler
	var d := 1 if drifting else 0
	if d != _shown_drift:
		_shown_drift = d
		_apply_drift()

func _build() -> void:
	var half := well_cells / 2
	MeridianWell.install(self, Rect2i(-half, -half, well_cells, well_cells), flush_dial)
	var ceiling_y := ceiling_height
	var cap := MeshInstance3D.new()
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 0.28; cap_mesh.bottom_radius = 0.18; cap_mesh.height = 0.22
	cap.mesh = cap_mesh
	cap.position = Vector3(0.0, ceiling_y, 0.0)
	cap.material_override = mat("brass")
	add_child(cap)
	pendulum_pivot = Node3D.new()
	pendulum_pivot.name = "PendulumPivot"
	pendulum_pivot.position = Vector3(0.0, ceiling_y - 0.08, 0.0)
	add_child(pendulum_pivot)
	var cable_len := ceiling_y - 0.38
	var cable := MeshInstance3D.new()
	var cable_mesh := CylinderMesh.new()
	cable_mesh.top_radius = 0.008; cable_mesh.bottom_radius = 0.008; cable_mesh.height = cable_len
	cable.mesh = cable_mesh
	cable.position = Vector3(0.0, -cable_len * 0.5, 0.0)
	cable.material_override = mat("lead")
	pendulum_pivot.add_child(cable)
	pendulum_bob = Node3D.new()
	pendulum_bob.name = "PendulumBob"
	pendulum_bob.position = Vector3(0.0, -cable_len, 0.0)
	pendulum_bob.scale = Vector3.ONE * 1.18
	pendulum_pivot.add_child(pendulum_bob)
	var sphere := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.20; sm.height = 0.40
	sphere.mesh = sm
	sphere.material_override = mat("brass")
	pendulum_bob.add_child(sphere)
	var equator := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.20; tm.outer_radius = 0.245
	equator.mesh = tm
	_doppler_mat = StandardMaterial3D.new()
	_doppler_mat.albedo_color = Color(0.76, 0.58, 0.28)
	_doppler_mat.metallic = 0.85
	_doppler_mat.roughness = 0.28
	_doppler_mat.emission_enabled = true
	_doppler_mat.emission = Color.BLACK
	_doppler_mat.emission_energy_multiplier = 0.0
	equator.material_override = _doppler_mat
	pendulum_bob.add_child(equator)
	var needle := MeshInstance3D.new()
	var nm := CylinderMesh.new()
	nm.top_radius = 0.04; nm.bottom_radius = 0.004; nm.height = 0.28
	needle.mesh = nm
	needle.position = Vector3(0.0, -0.30, 0.0)
	needle.material_override = mat("brass")
	pendulum_bob.add_child(needle)
	var well_r := minf(1.60, float(well_cells) * 0.40)
	drift_bezel = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = well_r - 0.028
	ring_mesh.outer_radius = well_r
	drift_bezel.mesh = ring_mesh
	drift_bezel.position = Vector3(0.0, 0.022, 0.0)
	drift_bezel.material_override = RenderProfile.make_hall_finish(Color("4d8f75"), 0.35, 0.045, false, false, 0.0, 0.0, 0.22)
	add_child(drift_bezel)
	var rail_r := well_r + 0.10
	var rail_h := 0.74
	var rail_ring := MeshInstance3D.new()
	var rail_torus := TorusMesh.new()
	rail_torus.inner_radius = rail_r - 0.018
	rail_torus.outer_radius = rail_r + 0.018
	rail_ring.mesh = rail_torus
	rail_ring.position = Vector3(0.0, rail_h, 0.0)
	rail_ring.material_override = mat("brass")
	add_child(rail_ring)
	# The rail is solid: nobody walks into the bob's sweep. Radius = the rail itself; the 0.25 m
	# walk grid (player capsule, pilot planner, AI routes) keeps its own clearance outside it.
	var guard := StaticBody3D.new()
	guard.name = "SweepGuard"
	var guard_shape := CylinderShape3D.new()
	guard_shape.radius = rail_r + 0.02
	guard_shape.height = rail_h + 0.1
	var guard_col := CollisionShape3D.new()
	guard_col.shape = guard_shape
	guard_col.position = Vector3(0.0, (rail_h + 0.1) * 0.5, 0.0)
	guard.add_child(guard_col)
	if solid_rail:
		add_child(guard)
	else:
		guard.free()
	for k in 8:
		var ang := TAU * float(k) / 8.0
		var post := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.022; pm.bottom_radius = 0.032; pm.height = rail_h
		post.mesh = pm
		post.position = Vector3(cos(ang) * rail_r, rail_h * 0.5, sin(ang) * rail_r)
		post.material_override = mat("brass")
		add_child(post)
	essence_light = OmniLight3D.new()
	essence_light.position = Vector3(0.0, 0.52, 0.0)
	essence_light.omni_range = 4.2
	essence_light.shadow_enabled = false
	add_child(essence_light)
	_apply_drift()

var _hall_metric_zones: Array[Node3D] = []

func _get_hall_metric_zones() -> Array[Node3D]:
	var valid: Array[Node3D] = []
	for z in _hall_metric_zones:
		if is_instance_valid(z) and z.is_inside_tree():
			valid.append(z)
	if not valid.is_empty():
		_hall_metric_zones = valid
		return _hall_metric_zones
	var root := EnvSystem.scene_root_of(self)
	if root != null:
		for z in root.find_children("*", "Node3D", true, false):
			if "anchor_tag" in z and str(z.get("anchor_tag")) == "hall":
				valid.append(z as Node3D)
	_hall_metric_zones = valid
	return _hall_metric_zones

## The hall's anchor drift is a field zone (EnvMetricZone3D, anchor_tag "hall"): switch it.
func set_drift_state(is_drifting: bool) -> void:
	if not is_inside_tree():
		return
	for z in _get_hall_metric_zones():
		z.enabled = is_drifting
	var sys := EnvSystem.of(self)
	if sys != null:
		sys.refresh()
	_read_field()

func _apply_drift() -> void:
	if is_instance_valid(drift_bezel) and drift_bezel.material_override is ShaderMaterial:
		var rm := drift_bezel.material_override as ShaderMaterial
		rm.set_shader_parameter("pigment", Color("9e3a2b") if drifting else Color("4d8f75"))
		rm.set_shader_parameter("emission_gain", 0.45 if drifting else 0.22)
	if is_instance_valid(essence_light):
		essence_light.light_color = Color("f08a62") if drifting else Color("ffe0a3")
		essence_light.light_energy = 1.25 if drifting else 0.90

func _process(delta: float) -> void:
	if not is_instance_valid(pendulum_pivot) or (Engine.is_editor_hint() and not preview_swing):
		return
	_time += delta
	_sample_left -= delta
	if _sample_left <= 0.0:
		_sample_left = 0.33
		_read_field()
	var period := _period
	_phase = fposmod(_phase + delta * TAU / period, TAU)
	if drifting:
		var swing := 0.095 * sin(_phase)
		var lateral_off := clampf(_g_horizontal.length() * 0.04, 0.0, 0.08) * cos(_phase)
		pendulum_pivot.rotation = Vector3(lateral_off, _drift_angle, swing)
		if is_instance_valid(essence_light):
			essence_light.light_energy = 1.25 + 0.12 * sin(_phase)
	else:
		var swing := 0.092 * sin(_phase)
		var slow_precession := fmod(_time * 0.015, TAU)
		pendulum_pivot.rotation = Vector3(0.0, slow_precession, swing)
		if is_instance_valid(essence_light):
			essence_light.light_energy = 0.90 + 0.06 * sin(_time * 1.2)
	if _doppler_mat != null:
		# Restrained red/blue metric Doppler rim tint at lowest-point peak velocity (cos(_phase)).
		var vel := cos(_phase)
		var shift := clampf(_metric_doppler * absf(vel), 0.0, 1.0)
		_doppler_mat.emission = Color(0.28, 0.52, 0.95) if vel >= 0.0 else Color(0.95, 0.34, 0.24)
		_doppler_mat.emission_energy_multiplier = shift * 1.15
