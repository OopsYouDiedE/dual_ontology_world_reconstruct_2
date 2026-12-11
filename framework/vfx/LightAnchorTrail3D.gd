@tool
class_name LightAnchorTrail3D
extends Trail3D
## Godot 4.8 native Trail3D ribbon for 1-1 Light Anchor flow trails & lantern energy wisps.
## Configures a cel-friendly additive unshaded ribbon with width tapering and amber-gold gradient.

@export var ribbon_color := Color(1.0, 0.78, 0.34, 0.92):
	set(v):
		ribbon_color = v
		_rebuild_visuals()

@export var tail_color := Color(0.95, 0.45, 0.12, 0.0):
	set(v):
		tail_color = v
		_rebuild_visuals()

@export_range(0.02, 1.5, 0.01) var ribbon_width := 0.16:
	set(v):
		ribbon_width = v
		width = v

@export_range(0.1, 4.0, 0.05) var ribbon_lifetime := 0.65:
	set(v):
		ribbon_lifetime = v
		lifetime = v


func _ready() -> void:
	width = ribbon_width
	lifetime = ribbon_lifetime
	min_section_length = 0.04
	emitting = true
	_rebuild_visuals()


func _rebuild_visuals() -> void:
	color = ribbon_color
	var grad := Gradient.new()
	grad.colors = PackedColorArray([ribbon_color, ribbon_color.lerp(tail_color, 0.5), tail_color])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	color_gradient = grad

	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 1.0))
	wc.add_point(Vector2(0.6, 0.62))
	wc.add_point(Vector2(1.0, 0.0))
	width_curve = wc

	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform float band_steps = 3.0;
void fragment() {
	float edge = 1.0 - abs(UV.y * 2.0 - 1.0);
	float cel_alpha = floor(clamp(edge * COLOR.a, 0.0, 1.0) * band_steps + 0.5) / band_steps;
	ALBEDO = COLOR.rgb;
	ALPHA = cel_alpha;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	material = mat


## Toggle emission and optionally clear lingering segments (e.g. on anchor teleport).
func set_flow_active(active: bool, clear_existing: bool = false) -> void:
	emitting = active
	if clear_existing:
		clear()
