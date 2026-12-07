@tool
extends Node3D
class_name RelayMirror3D
## A mirror as the observation-hold mechanic sees it: a passive relay. It holds nothing by
## itself; it only folds a line of sight or a lamp's light once (ObservationOptics.fold_point),
## so a watcher can keep a thing still while facing away from it, and a lamp can reach round a
## corner. Fogged, it relays nothing.
## The pane is the `Swivel` child's local XY plane, centred on it and facing its +Z; turning the
## mirror turns `Swivel`. `Swivel/Glass` (a QuadMesh) shows a planar reflection while the game runs.

signal turned(turn_deg: float)

const Optics := preload("ObservationOptics.gd")

## Render layers (1-based): the glass itself, and whatever stands behind the glass
## (`behind_paths`); the reflection camera draws neither.
const GLASS_LAYER := 16
const BEHIND_LAYER := 17

const SHADER_CODE := "
shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D reflection : source_color, filter_linear;
uniform vec3 tint : source_color = vec3(0.80, 0.86, 0.90);
uniform float fog = 0.0;
void fragment() {
	// The reflection camera's frustum is exactly the pane: read it by the pane's own UV, mirrored.
	vec3 seen = texture(reflection, vec2(1.0 - UV.x, UV.y)).rgb * tint;
	ALBEDO = mix(seen, vec3(0.55, 0.58, 0.60), fog);
}
"

@export var mirror_id := ""
## Pane width × height (metres).
@export var size := Vector2(0.6, 1.5)
@export var fogged := false:
	set(v):
		fogged = v
		if _material != null:
			_material.set_shader_parameter("fog", 0.85 if fogged else 0.0)
@export var turn_step_deg := 15.0
@export var turn_limit_deg := 60.0
@export var turn_deg := 0.0:
	set(v):
		turn_deg = clampf(v, -turn_limit_deg, turn_limit_deg)
		_apply_turn()
		turned.emit(turn_deg)
@export var swivel_path := NodePath("Swivel")
@export var glass_path := NodePath("Swivel/Glass")
## Draw the live reflection (off: a plain dull pane).
@export var reflect := true
## Nodes that stand behind the glass (the wall it leans on): left out of the reflection.
@export var behind_paths: Array[NodePath] = []

static var _shader: Shader

var _viewport: SubViewport
var _camera: Camera3D
var _material: ShaderMaterial

func observation_kind() -> String:
	return "mirror"

func resolved_id() -> String:
	return mirror_id if mirror_id != "" else str(name)

func relays() -> bool:
	return not fogged and is_inside_tree()

func turn(steps: int) -> void:
	turn_deg = turn_deg + turn_step_deg * steps

## The pane: origin at its centre, +Z out of the glass.
func glass_transform() -> Transform3D:
	var swivel := get_node_or_null(swivel_path) as Node3D
	return (swivel.global_transform if swivel != null else global_transform).orthonormalized()

func _ready() -> void:
	_apply_turn()
	if Engine.is_editor_hint() or not reflect or DisplayServer.get_name() == "headless":
		return
	_build_reflection.call_deferred()

func _apply_turn() -> void:
	var swivel := get_node_or_null(swivel_path) as Node3D
	if swivel != null:
		swivel.rotation.y = deg_to_rad(turn_deg)

func _build_reflection() -> void:
	var glass := get_node_or_null(glass_path) as MeshInstance3D
	if glass == null:
		return
	# Half the screen's height over the pane's aspect (the camera frames the pane exactly).
	var tall := maxi(128, int(get_viewport().get_visible_rect().size.y * 0.5))
	_viewport = SubViewport.new()
	_viewport.name = "ReflectionViewport"
	_viewport.size = Vector2i(maxi(64, int(tall * size.x / maxf(size.y, 0.01))), tall)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.cull_mask = 0xFFFFF & ~(1 << (GLASS_LAYER - 1)) & ~(1 << (BEHIND_LAYER - 1)) & ~(1 << 19)
	_viewport.add_child(_camera)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.set_shader_parameter("reflection", _viewport.get_texture())
	_material.set_shader_parameter("fog", 0.85 if fogged else 0.0)
	glass.material_override = _material
	glass.layers = 1 << (GLASS_LAYER - 1)
	for path in behind_paths:
		var behind := get_node_or_null(path)
		if behind == null:
			continue
		for mi in behind.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 1 << (BEHIND_LAYER - 1)

func _process(_delta: float) -> void:
	if _camera == null:
		return
	var view := get_viewport().get_camera_3d()
	if view == null:
		return
	var glass := glass_transform()
	var n := glass.basis.z
	var eye := view.global_position
	var in_front := (eye - glass.origin).dot(n) > 0.02 and eye.distance_to(glass.origin) < 16.0
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if in_front else SubViewport.UPDATE_DISABLED
	if not in_front:
		return
	# Off-axis portal camera: at the eye mirrored through the pane, looking square into the
	# glass, its frustum cut to the pane and its near plane on it (nothing behind the glass shows).
	var mirrored := Optics.mirror_point(eye, glass.origin, n)
	var gx := glass.basis.x.normalized()
	var gy := glass.basis.y.normalized()
	var portal := Basis(-gx, gy, -n)
	var rel := glass.origin - mirrored
	var depth := rel.dot(n)
	if depth < 0.02:
		return
	_camera.global_transform = Transform3D(portal, mirrored)
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.set_frustum(size.y, Vector2(rel.dot(-gx), rel.dot(gy)), depth * 0.999, maxf(view.far, depth + 1.0))
