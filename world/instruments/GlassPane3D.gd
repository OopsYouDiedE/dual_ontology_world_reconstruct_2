@tool
class_name GlassPane3D
extends "res://world/instruments/EnvSensor3D.gd"
## A pane of indoor glass or a corridor window as an optical instrument (axiom IV/VI, rule 06).
## It reflects through its own planar-reflection camera, which also renders the glass-only
## layer (CustodianPresence3D.GLASS_LAYER) that player cameras never draw: that is where the
## person who is not in the room shows up, and where the reflection of the player — a double
## replaying the player's pose `glass_lag` seconds late — falls half a beat behind.
## The pane faces local +Z; `size` is width × height (metres), centred on the node.

const GLASS_LAYER := 20

@export var size := Vector2(1.2, 1.6):
	set(v): size = v; _build()
## Render the live reflection (off for distant panes).
@export var reflect := true:
	set(v): reflect = v; _build()
@export_range(64, 1024, 32) var resolution := 384
## Treat as an outside window (H2 looks out through it).
@export var exterior := false

var lag := 0.0
var lagging := false
var foreign_figure := false
var _vp: SubViewport
var _cam: Camera3D
var _double: MeshInstance3D
var _history: Array = []   # [t, Transform3D] of the reflected body
var _lunge := 0.0
var _lunge_tween: Tween

func _ready() -> void:
	super._ready()
	_build()

func _build() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta(&"_structure_generated"):
			remove_child(c)
			c.queue_free()
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.62, 0.7, 0.28)
	mat.metallic = 0.2
	mat.roughness = 0.05
	var pane := MeshInstance3D.new()
	pane.name = "Pane"
	pane.mesh = quad
	pane.material_override = mat
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	generated(pane)
	if Engine.is_editor_hint() or not reflect:
		return
	_vp = SubViewport.new()
	_vp.name = "ReflectionViewport"
	_vp.size = Vector2i(resolution, int(resolution * size.y / maxf(size.x, 0.01)))
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.world_3d = get_viewport().world_3d
	generated(_vp)
	_cam = Camera3D.new()
	_cam.cull_mask = 0xFFFFF
	_vp.add_child(_cam)
	var refl := StandardMaterial3D.new()
	refl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	refl.albedo_texture = _vp.get_texture()
	refl.albedo_color = Color(1, 1, 1, 0.55)
	refl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	refl.uv1_scale = Vector3(-1, 1, 1)
	refl.uv1_offset = Vector3(1, 0, 0)
	pane.material_override = refl
	var body := CapsuleMesh.new()
	body.radius = 0.24
	body.height = 1.75
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color(0.22, 0.2, 0.18)
	_double = MeshInstance3D.new()
	_double.name = "ReflectedDouble"
	_double.mesh = body
	_double.material_override = coat
	_double.layers = 1 << (GLASS_LAYER - 1)
	_double.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_double.top_level = true
	generated(_double)

func _on_env(s: EnvSample) -> void:
	lag = s.glass_lag
	lagging = lag >= 0.2
	foreign_figure = s.presence >= 0.3

## Sample in front of the glass, where the reflection forms.
func env_sample_point() -> Vector3:
	return global_transform * Vector3(0, 0, 0.6)

func _process(_dt: float) -> void:
	if Engine.is_editor_hint() or _cam == null:
		return
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	# Player cameras never draw the glass-only layer.
	view.set_cull_mask_value(GLASS_LAYER, false)
	var n := global_basis.z.normalized()
	var o := global_position
	var p := view.global_position
	var mirrored := p - 2.0 * n * (p - o).dot(n)
	var fwd := -view.global_basis.z
	var fwd_m := fwd - 2.0 * n * fwd.dot(n)
	_cam.fov = view.fov
	_cam.global_transform = Transform3D(Basis(), mirrored).looking_at(mirrored + fwd_m, Vector3.UP)
	_track_double(view)

func _track_double(view: Camera3D) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var foot := view.global_position - Vector3(0, 1.6, 0)
	_history.append([t, foot])
	while _history.size() > 2 and float(_history[1][0]) <= t - lag:
		_history.pop_front()
	var at: Vector3 = _history[0][1] if lag > 0.01 else foot
	if _lunge > 0.0:
		# The lagging figure overtakes: it comes up to the glass, close and large.
		var n := global_basis.z.normalized()
		var off := (at - global_position).dot(n)
		at = at.lerp(at - n * (off - 0.35), _lunge)
	_double.scale = Vector3.ONE * (1.0 + 0.4 * _lunge)
	_double.global_position = at + Vector3(0, 0.875, 0)

## Violation consequence (rule 06): the figure in the glass catches up with the one in the room.
func lunge(seconds: float) -> void:
	if _lunge_tween != null:
		_lunge_tween.kill()
	_lunge_tween = create_tween()
	_lunge_tween.tween_method(func(k: float): _lunge = k, _lunge, 1.0, maxf(0.05, seconds)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func reset_lunge() -> void:
	if _lunge_tween != null:
		_lunge_tween.kill()
	_lunge = 0.0

func lunge_amount() -> float:
	return _lunge

## Distance of the reflected figure from the glass plane (-1 without a reflection).
func double_gap() -> float:
	if not is_instance_valid(_double):
		return -1.0
	return absf((_double.global_position - global_position).dot(global_basis.z.normalized()))

## Distance-free check: is `eye` looking at this pane (view cone, axiom V/VI fair judging)?
func watched_by(eye: Vector3, forward: Vector3, half_angle_deg := 25.0) -> bool:
	var to := global_position - eye
	if to.length() > 12.0:
		return false
	return rad_to_deg(forward.normalized().angle_to(to.normalized())) <= half_angle_deg
