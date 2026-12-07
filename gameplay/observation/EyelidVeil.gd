extends ColorRect
class_name EyelidVeil
## The player's eyelids (observation hold: hold B to close your eyes). `amount` 0 = open, 1 = shut.
## Shut is never flat black: a dim warm dark with slow phosphenes and the breath in it, so the
## screen still reads as "my eyes are closed", not "the game stopped".

const SHADER_CODE := "
shader_type canvas_item;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	// An almond opening that narrows to nothing: lids, not a fade.
	float x = UV.x * 2.0 - 1.0;
	float half_open = (1.0 - amount) * 0.92 * (1.0 - 0.38 * x * x) - 0.045 * amount;
	float lid = smoothstep(half_open - 0.035, half_open + 0.035, abs(UV.y - 0.5));
	float breath = 0.5 + 0.5 * sin(TIME * 1.15);
	float blobs = noise(UV * 3.0 + vec2(TIME * 0.035, -TIME * 0.02)) * noise(UV * 7.0 - vec2(TIME * 0.05, 0.0));
	vec3 dark = vec3(0.030, 0.019, 0.017) + vec3(0.075, 0.030, 0.045) * blobs * (0.55 + 0.45 * breath) * amount;
	COLOR = vec4(dark, lid);
}
"

static var _shader: Shader

var amount := 0.0:
	set(v):
		amount = clampf(v, 0.0, 1.0)
		visible = amount > 0.001
		if material != null:
			(material as ShaderMaterial).set_shader_parameter("amount", amount)

func _init() -> void:
	name = "EyelidVeil"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	material = mat
	visible = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
