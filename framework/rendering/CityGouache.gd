extends RefCounted
## Per-level conversion; never edit shared imported materials or the project sky.
## 1900 Early-Industrial Chongqing Lithograph / Ligne Claire Gouache Pipeline.
const PAINT := preload("res://framework/rendering/surfaces/CityGouache.gdshader")
const SKY := preload("res://framework/rendering/surfaces/ValleySky.gdshader")
const MIST := preload("res://framework/rendering/surfaces/ValleyMist.gdshader")
const INK := {
	"edge_radius": 1.18, "crease_weight": 0.68, "lit_ink_opacity": 0.56,
	"lit_ink_color": Color("231b16"), "dark_edge_color": Color("3a4659"),
	"dark_edge_opacity": 0.16, "fade_start": 40.0, "fade_end": 132.0,
}
var cache := {}
var night := false
const MAX_LAMPS := 40
var lamp_feet := PackedVector3Array()
var lamp_count := 0

func material(source: Material) -> Material:
	if not source is StandardMaterial3D:
		return source
	if cache.has(source):
		return cache[source]
	var m := source as StandardMaterial3D
	# Preserve authored alpha, normals, ORM maps and special passes verbatim.
	if (m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.normal_enabled
			or m.metallic_texture or m.roughness_texture or m.ao_enabled or m.emission_texture
			or m.next_pass or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):
		return source
	var out := ShaderMaterial.new()
	out.shader = PAINT
	out.resource_name = m.resource_name
	var key := m.resource_name.to_lower()
	var finish := 0
	if key == "streetalloys" or "iron" in key or "rivet" in key or "steel" in key or "brass" in key:
		finish = 6 if key == "streetalloys" else 8
	elif "tile" in key or "roof" in key or "kawara" in key or "slate" in key or "shingle" in key or "tealcopper" in key or "oxidizedcopper" in key:
		finish = 7
	elif "brick" in key or "terracotta" in key:
		finish = 1
	elif "cedar" in key or "timber" in key or "walnut" in key or "bamboo" in key or "wood" in key:
		finish = 2
	elif "foliage" in key or "leaf" in key or "ficus" in key:
		finish = 3
	elif "window" in key or "glass" in key or "lampglowwarm" in key or "lanternglow" in key:
		finish = 4
	elif "stone" in key or "ashlar" in key or "granite" in key or "plinth" in key or "baokan" in key:
		finish = 5
	out.set_shader_parameter(&"finish", finish)
	out.set_shader_parameter(&"night", night)
	if night:
		out.set_shader_parameter(&"lamp_feet", lamp_feet)
		out.set_shader_parameter(&"lamp_count", lamp_count)
	out.set_shader_parameter(&"pigment", m.albedo_color)
	out.set_shader_parameter(&"base_map", m.albedo_texture)
	out.set_shader_parameter(&"vertex_tint", m.vertex_color_use_as_albedo)
	out.set_shader_parameter(&"tooth", m.roughness)
	out.set_shader_parameter(&"metal", m.metallic)
	out.set_shader_parameter(&"reflectance", m.metallic_specular)
	if m.emission_enabled:
		out.set_shader_parameter(&"glow", m.emission)
		out.set_shader_parameter(&"power", m.emission_energy_multiplier)
	cache[source] = out
	return out


func apply(level: Node3D, environment: Environment, at_night := false, points := PackedVector3Array()) -> void:
	night = at_night
	var sky_paint := ShaderMaterial.new()
	sky_paint.shader = SKY
	sky_paint.set_shader_parameter(&"horizon", Color("4b506b") if night else Color("d6c29e"))
	sky_paint.set_shader_parameter(&"night", night)
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_paint
	# Preserve AgX tonemapper and sky ambient contribution in day mode (no cobalt clobber)
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_white = 5.2
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color("7b8e9a")
	environment.ambient_light_sky_contribution = 0.62
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.88
	environment.adjustment_contrast = 1.08
	environment.tonemap_exposure = 1.04
	environment.fog_sky_affect = 0.30
	environment.volumetric_fog_density = 0.0014
	if night:
		if not points.is_empty():
			if points.size() > MAX_LAMPS:
				push_warning("[CityGouache] %d lamp bounce points truncated to MAX_LAMPS=%d" % [points.size(), MAX_LAMPS])
			lamp_count = mini(points.size(), MAX_LAMPS)
			lamp_feet = points.duplicate()
			lamp_feet.resize(MAX_LAMPS)
		var moon := level.get_node("KeySun") as DirectionalLight3D
		moon.light_color = Color("6e85a8")
		moon.light_energy = 0.56
		moon.rotation_degrees = Vector3(-30, 62, 0)
		sky_paint.set_shader_parameter(&"moon_dir", moon.global_basis.z.normalized())
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color("35455f")
		environment.ambient_light_energy = 0.42
		environment.fog_light_color = Color("2a3346")
		environment.fog_density = 0.0042
		environment.fog_sun_scatter = 0.04
		environment.volumetric_fog_albedo = Color("4f5d78")
		environment.volumetric_fog_emission = Color("3a352c")
		environment.volumetric_fog_density = 0.0018
		environment.adjustment_saturation = 0.94
		environment.adjustment_contrast = 1.12
		environment.tonemap_exposure = 1.10
		environment.glow_enabled = true
		environment.glow_hdr_threshold = 1.10
		environment.glow_intensity = 0.54
		environment.glow_bloom = 0.05
		for pool: OmniLight3D in level.get_node("WarmLightPools").get_children():
			if not pool.has_meta(&"_base_energy"):
				pool.set_meta(&"_base_energy", pool.light_energy)
			pool.light_energy = float(pool.get_meta(&"_base_energy")) * 1.55
			pool.light_color = Color("ff9e42")
	var mist_cache := {}
	for layer: MeshInstance3D in level.get_node("MistLayers").get_children():
		var original := layer.material_override as StandardMaterial3D
		if original:
			var alpha_key := snappedi(int(round(original.albedo_color.a * 1000.0)), 1)
			if not mist_cache.has(alpha_key):
				var mist := ShaderMaterial.new()
				mist.shader = MIST
				mist.set_shader_parameter(&"night", night)
				mist.set_shader_parameter(&"opacity", original.albedo_color.a)
				mist_cache[alpha_key] = mist
			layer.material_override = mist_cache[alpha_key]
	for node: MeshInstance3D in level.get_node("Architecture").find_children("*", "MeshInstance3D", true, false):
		if not node.mesh:
			continue
		if node.material_override:
			node.material_override = material(node.material_override)
		else:
			for i in node.mesh.get_surface_count():
				var active := node.get_active_material(i)
				if active != null:
					node.set_surface_override_material(i, material(active))
	for node: MultiMeshInstance3D in level.get_node("UrbanBotanicalProps").find_children("*", "MultiMeshInstance3D", false, false):
		if node.multimesh == null or node.multimesh.mesh == null:
			continue
		var src_mesh := node.multimesh.mesh
		var changed := false
		var mapped: Array[Material] = []
		for i in src_mesh.get_surface_count():
			var orig := src_mesh.surface_get_material(i)
			var next := material(orig)
			mapped.append(next)
			if next != orig:
				changed = true
		if changed:
			var mesh := src_mesh.duplicate() as Mesh
			for i in mapped.size():
				mesh.surface_set_material(i, mapped[i])
			node.multimesh.mesh = mesh
