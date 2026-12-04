@tool
class_name Level37Materials
extends RefCounted

## Shared procedural material library for Backrooms Level 37 (Sublimity / Poolrooms).
## Compatible with Godot 4.7.2 gl_compatibility renderer and usable both in-editor (@tool)
## and at runtime.

const DEFAULT_WATER_LEVEL: float = 0.34
const DEFAULT_TILE_SCALE: float = 0.85

static var _tile_textures_cache: Dictionary = {}
static var _ceramic_white_cache: StandardMaterial3D
static var _ceramic_submerged_cache: ShaderMaterial
static var _pool_water_cache: ShaderMaterial
static var _skylight_diffuser_cache: StandardMaterial3D
static var _stainless_steel_cache: StandardMaterial3D
static var _concrete_shell_cache: StandardMaterial3D


static func _get_tile_textures() -> Dictionary:
	if not _tile_textures_cache.is_empty():
		return _tile_textures_cache

	const SIZE := 64
	const TILES := 2
	const CELL := SIZE / TILES # 32 px per square tile
	const GROUT := 2

	var albedo_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var normal_img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

	var tile_white := Color(0.965, 0.980, 0.988, 1.0)
	var tile_bevel := Color(0.905, 0.935, 0.950, 1.0)
	var grout_col := Color(0.680, 0.745, 0.785, 1.0)

	for y in SIZE:
		var ly := y % CELL
		for x in SIZE:
			var lx := x % CELL
			var in_grout_x := lx < GROUT or lx >= CELL - 1
			var in_grout_y := ly < GROUT or ly >= CELL - 1
			if in_grout_x or in_grout_y:
				albedo_img.set_pixel(x, y, grout_col)
				normal_img.set_pixel(x, y, Color(0.5, 0.5, 1.0, 1.0))
			else:
				var dx_min := mini(lx - GROUT, (CELL - 2) - lx)
				var dy_min := mini(ly - GROUT, (CELL - 2) - ly)
				var edge_d := mini(dx_min, dy_min)
				var col := tile_white
				var nx := 0.0
				var ny := 0.0
				if edge_d < 2:
					var t := float(edge_d) / 2.0
					col = tile_bevel.lerp(tile_white, t)
					if lx - GROUT < 2:
						nx = -0.35 * (1.0 - t)
					elif (CELL - 2) - lx < 2:
						nx = 0.35 * (1.0 - t)
					if ly - GROUT < 2:
						ny = -0.35 * (1.0 - t)
					elif (CELL - 2) - ly < 2:
						ny = 0.35 * (1.0 - t)

				# Subtle per-tile tonal variation (< 1%) to keep pristine ceramic alive
				var tx := int(x / CELL)
				var ty := int(y / CELL)
				var micro := float(((tx * 7 + ty * 13) % 5) - 2) * 0.004
				col = Color(
					clampf(col.r + micro, 0.0, 1.0),
					clampf(col.g + micro, 0.0, 1.0),
					clampf(col.b + micro * 0.5, 0.0, 1.0),
					1.0
				)
				albedo_img.set_pixel(x, y, col)
				var n := Vector3(nx, ny, 1.0).normalized()
				normal_img.set_pixel(
					x,
					y,
					Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0)
				)

	albedo_img.generate_mipmaps()
	normal_img.generate_mipmaps()
	_tile_textures_cache = {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(normal_img),
	}
	return _tile_textures_cache


## Pristine dry white square ceramic tile with world-space triplanar mapping.
static func ceramic_tile_white() -> StandardMaterial3D:
	if _ceramic_white_cache != null:
		return _ceramic_white_cache

	var tex := _get_tile_textures()
	var mat := StandardMaterial3D.new()
	mat.resource_name = "L37_CeramicTileWhite"
	mat.albedo_color = Color(0.98, 0.995, 1.0, 1.0)
	mat.albedo_texture = tex["albedo"]
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.normal_scale = 0.65
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(1.70, 1.70, 1.70) # 2x2 tiles -> ~3.4 tiles/m (~29 cm tile)
	mat.metallic = 0.02
	mat.roughness = 0.22
	mat.metallic_specular = 0.65
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.55
	mat.clearcoat_roughness = 0.14

	_ceramic_white_cache = mat
	return mat


## Submerged wet ceramic tile with procedural pool caustics and depth-based turquoise tint.
static func ceramic_tile_submerged(
	water_level: float = DEFAULT_WATER_LEVEL,
	tile_scale: float = 1.70
) -> ShaderMaterial:
	var use_default := is_equal_approx(water_level, DEFAULT_WATER_LEVEL) and is_equal_approx(tile_scale, 1.70)
	if use_default and _ceramic_submerged_cache != null:
		return _ceramic_submerged_cache

	var tex := _get_tile_textures()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D tile_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float water_level = 0.34;
uniform float tile_scale = 1.70;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float caustic_pattern(vec2 p, float t) {
	vec2 q1 = p * 1.45 + vec2(t * 0.22, -t * 0.17);
	vec2 q2 = p * 2.10 + vec2(-t * 0.19, t * 0.25);
	float w1 = sin(q1.x + sin(q1.y * 1.3 + t * 0.4)) * cos(q1.y + cos(q1.x * 1.1));
	float w2 = sin(q2.x - cos(q2.y * 1.2 - t * 0.3)) * cos(q2.y + sin(q2.x * 1.4));
	float c = abs(w1 + w2);
	return pow(clamp(1.0 - c * 0.78, 0.0, 1.0), 3.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(v_world_nrm);
	vec3 blend = pow(an, vec3(6.0));
	blend /= max(blend.x + blend.y + blend.z, 0.0001);

	vec3 cx = texture(tile_tex, v_world_pos.zy * tile_scale).rgb;
	vec3 cy = texture(tile_tex, v_world_pos.xz * tile_scale).rgb;
	vec3 cz = texture(tile_tex, v_world_pos.xy * tile_scale).rgb;
	vec3 tile_col = cx * blend.x + cy * blend.y + cz * blend.z;

	float depth = max(water_level - v_world_pos.y, 0.0);
	float depth_t = clamp(depth / 3.0, 0.0, 1.0);
	vec3 shallow_tint = vec3(0.66, 0.94, 0.94);
	vec3 deep_tint = vec3(0.10, 0.50, 0.58);
	vec3 water_tint = mix(shallow_tint, deep_tint, depth_t);

	float caust = caustic_pattern(v_world_pos.xz, TIME) * (1.0 - depth_t * 0.45);
	float under_mask = smoothstep(-0.04, 0.08, water_level - v_world_pos.y);

	vec3 final_col = mix(tile_col, tile_col * water_tint, under_mask);
	ALBEDO = final_col;
	EMISSION = vec3(0.24, 0.86, 0.88) * caust * under_mask * 0.32;
	ROUGHNESS = mix(0.22, 0.10, under_mask);
	SPECULAR = 0.72;
}
"""
	var mat := ShaderMaterial.new()
	mat.resource_name = "L37_CeramicTileSubmerged"
	mat.shader = shader
	mat.set_shader_parameter("tile_tex", tex["albedo"])
	mat.set_shader_parameter("water_level", water_level)
	mat.set_shader_parameter("tile_scale", tile_scale)

	if use_default:
		_ceramic_submerged_cache = mat
	return mat


## Translucent undulating turquoise pool water with analytic ripple normals and Fresnel sheen.
static func pool_water_turquoise() -> ShaderMaterial:
	if _pool_water_cache != null:
		return _pool_water_cache

	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.18, 0.76, 0.79);
uniform vec3 deep_color : source_color = vec3(0.05, 0.44, 0.53);
uniform vec3 reflection_color : source_color = vec3(0.84, 0.97, 0.98);
uniform float wave_amplitude = 0.010;

varying vec3 v_world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(wp.x * 1.35 + TIME * 1.1) * wave_amplitude
		+ cos(wp.z * 1.15 - TIME * 0.9) * wave_amplitude
		+ sin((wp.x + wp.z) * 2.1 + TIME * 1.4) * (wave_amplitude * 0.5);
	VERTEX.y += wave;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float t = TIME;

	float dx = cos(p.x * 2.2 + t * 1.2) * 0.045
		+ cos((p.x * 1.7 - p.y * 1.4) + t * 1.5) * 0.035
		+ cos(p.x * 4.8 - t * 2.1) * 0.018;
	float dz = -sin(p.y * 2.0 - t * 1.0) * 0.045
		- sin((p.x * 1.4 + p.y * 1.8) - t * 1.3) * 0.035
		+ cos(p.y * 4.5 + t * 1.9) * 0.018;

	vec3 n_world = normalize(vec3(-dx, 1.0, -dz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float shimmer = pow(clamp(0.5 + 0.5 * sin(p.x * 3.1 + p.y * 2.7 + t * 1.3), 0.0, 1.0), 4.0);

	vec3 base_col = mix(shallow_color, deep_color, 0.25);
	ALBEDO = mix(base_col, reflection_color, fresnel * 0.62);
	EMISSION = base_col * (0.14 + shimmer * 0.06);
	ROUGHNESS = 0.05;
	METALLIC = 0.02;
	SPECULAR = 0.92;
	ALPHA = clamp(mix(0.46, 0.74, fresnel), 0.42, 0.82);
}
"""
	var mat := ShaderMaterial.new()
	mat.resource_name = "L37_PoolWaterTurquoise"
	mat.shader = shader
	_pool_water_cache = mat
	return mat


## Frosted luminous skylight diffuser panel for Poolrooms daylight ceilings.
static func skylight_diffuser() -> StandardMaterial3D:
	if _skylight_diffuser_cache != null:
		return _skylight_diffuser_cache

	var mat := StandardMaterial3D.new()
	mat.resource_name = "L37_SkylightDiffuser"
	mat.albedo_color = Color(0.941, 0.980, 0.988, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.863, 0.965, 0.980, 1.0)
	mat.emission_energy_multiplier = 2.4
	mat.roughness = 0.15
	mat.metallic = 0.0
	_skylight_diffuser_cache = mat
	return mat


## Brushed/polished marine-grade stainless steel for pool ladders, grab bars, and drains.
static func stainless_steel() -> StandardMaterial3D:
	if _stainless_steel_cache != null:
		return _stainless_steel_cache

	var mat := StandardMaterial3D.new()
	mat.resource_name = "L37_StainlessSteel"
	mat.albedo_color = Color(0.85, 0.89, 0.92, 1.0)
	mat.metallic = 0.92
	mat.roughness = 0.18
	mat.metallic_specular = 0.85
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.35
	mat.clearcoat_roughness = 0.12
	_stainless_steel_cache = mat
	return mat
## Architectural poured concrete shell for exterior walls, pool basin plinths, and roof caps.
static func concrete_shell_plinth() -> StandardMaterial3D:
	if _concrete_shell_cache != null:
		return _concrete_shell_cache

	var mat := StandardMaterial3D.new()
	mat.resource_name = "L37_ConcreteShellPlinth"
	mat.albedo_color = Color(0.78, 0.84, 0.86, 1.0)
	mat.metallic = 0.0
	mat.roughness = 0.78
	mat.metallic_specular = 0.25
	_concrete_shell_cache = mat
	return mat
