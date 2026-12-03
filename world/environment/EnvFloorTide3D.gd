@tool
class_name EnvFloorTide3D
extends "res://world/environment/EnvZonePiece3D.gd"
## The heavy floor layer of a room (axiom III, rule 01): its upper edge `tide_height` rises from
## the floor. Where the air is damp enough it condenses into visible white mist (drawn here at
## the tide line); in a dry room the same layer is invisible and only a lantern finds it.
## Vertical marks (6.5-head figure, ~1.75 m): 0.1 shoes · 0.8 hand-held flame · 1.0 crouched
## mouth · 1.55 standing mouth. `harmless_sea_fog` turns it into the decoy sea fog instead.

@export_range(0.0, 3.0, 0.01) var start_height := 0.04:
	set(v): start_height = v; mesh_changed(); _field_changed()
## Rise speed (m/s); 0 = steady. P5: 0.8 → 1.55 m takes no less than 15 s, so ≤ 0.05 m/s.
@export_range(0.0, 0.2, 0.001) var rise_rate := 0.0
@export_range(0.0, 60.0, 0.5) var rise_delay := 0.0
@export_range(0.1, 4.0, 0.01) var max_height := 1.8
@export_range(0.0, 4.0, 0.01) var tide_concentration := 1.0
## Added humidity over the zone (damp floor): decides whether the layer shows as mist.
@export_range(0.0, 0.6, 0.01) var humidity_bonus := 0.3
@export var harmless_sea_fog := false:
	set(v): harmless_sea_fog = v; mesh_changed()
## Scripted anomalies can require the mist sheets in a dry volume.
@export var force_mist_visible := false

var _rise_started := -1.0
var _extra_rate := 0.0
var _surge := -1.0
var _surge_tween: Tween
const MIST_SHADER := preload("res://world/environment/FloorMist.gdshader")
const MIST_SHEETS := 5

## The mist is a stack of sheets filling 0 … tide_height; this node holds them.
var _mist: Node3D
var _mist_left := 0.0

func env_kind() -> String:
	return "tide"

func env_color() -> Color:
	return Color(0.4, 0.85, 0.8) if not harmless_sea_fog else Color(0.75, 0.8, 0.85)

func plan_label() -> String:
	return ("海雾" if harmless_sea_fog else "地潮") + " %.2f m" % start_height

func env_tide_contains(p: Vector3) -> bool:
	return contains_world(p)

func env_tide_height(t: float) -> float:
	var h := start_height + maxf(0.0, t - rise_delay) * rise_rate
	if _rise_started >= 0.0:
		h += maxf(0.0, t - _rise_started) * _extra_rate
	h = clampf(h, 0.0, max_height)
	return maxf(h, _surge) if _surge >= 0.0 else h

## Start (or speed up) the rise from now on (anomaly director, testbed).
func begin_rise(rate: float) -> void:
	var sys := EnvSystem.of(self)
	_rise_started = sys.elapsed if sys != null else 0.0
	_extra_rate = rate

## Violation consequence (rule 01 inhalation): the layer climbs from where it is to `to_height`
## (above the head, beyond `max_height`) within `seconds`. `clear_surge` puts it back.
func surge(to_height: float, seconds: float) -> void:
	var sys := EnvSystem.of(self)
	var from := env_tide_height(sys.elapsed if sys != null else 0.0)
	if _surge_tween != null:
		_surge_tween.kill()
	_surge = from
	_surge_tween = create_tween()
	_surge_tween.tween_method(func(h: float): _surge = h, from, to_height, maxf(0.05, seconds))

func clear_surge() -> void:
	if _surge_tween != null:
		_surge_tween.kill()
	_surge = -1.0

func env_tick(sys, dt: float) -> void:
	_mist_left -= dt if dt > 0.0 else 0.1
	if _mist_left > 0.0 or not is_instance_valid(_mist):
		return
	_mist_left = 0.3
	var h := env_tide_height(sys.elapsed)
	var dew := float(sys.climate().get("mist_dew_humidity")) if sys.climate() != null else 0.75
	var c := Vector3.ZERO
	for p in polygon:
		c += Vector3(p.x, 0, p.y)
	c /= maxf(1.0, float(polygon.size()))
	var s = sys.sample(global_transform * (c + Vector3(0, 0.05, 0)))
	_mist.visible = force_mist_visible or s.humidity >= dew or harmless_sea_fog or Engine.is_editor_hint()
	_place_sheets(h)

func _place_sheets(h: float) -> void:
	var top := maxf(0.03, h)
	for i in _mist.get_child_count():
		_mist.get_child(i).position.y = top * float(i + 1) / float(MIST_SHEETS)

func rebuild() -> void:
	super.rebuild()
	_mist = null
	if polygon.size() < 3:
		return
	var tris := Geometry2D.triangulate_polygon(polygon)
	if tris.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in tris:
		st.add_vertex(Vector3(polygon[i].x, 0.0, polygon[i].y))
	st.generate_normals()
	var mesh := st.commit()
	_mist = Node3D.new()
	_mist.name = "MistLayer"
	_mist.set_meta(&"_editor_no_pick", true)
	for i in MIST_SHEETS:
		var mat := ShaderMaterial.new()
		mat.shader = MIST_SHADER
		mat.set_shader_parameter("density", (0.3 if not harmless_sea_fog else 0.2) * (1.0 - 0.15 * i))
		mat.set_shader_parameter("seed", float(i) * 1.7)
		var sheet := MeshInstance3D.new()
		sheet.mesh = mesh
		sheet.material_override = mat
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mist.add_child(sheet)
	_place_sheets(start_height)
	add_generated(_mist)
