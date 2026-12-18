extends RefCounted
## Per-level conversion; never edit shared imported materials or the project sky.
const PAINT := preload("res://framework/rendering/surfaces/CityGouache.gdshader")
const SKY := preload("res://framework/rendering/surfaces/ValleySky.gdshader")
const MIST := preload("res://framework/rendering/surfaces/ValleyMist.gdshader")
const INK := {
	"edge_radius": 1.22, "crease_weight": 0.65, "lit_ink_opacity": 0.72,
	"lit_ink_color": Color("261d39"), "dark_edge_color": Color("151b38"),
	"dark_edge_opacity": 0.60, "fade_start": 19.0, "fade_end": 46.0,
}
var cache := {}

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
	if "brick" in key or "terracotta" in key:
		finish = 1
	elif "cedar" in key or "timber" in key or "walnut" in key:
		finish = 2
	elif "foliage" in key:
		finish = 3
	elif "window" in key or "glass" in key or "lampglowwarm" in key:
		finish = 4
	elif "stone" in key or "ashlar" in key or "granite" in key or key.is_empty():
		finish = 5
	out.set_shader_parameter(&"finish", finish)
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


func apply(level: Node3D, environment: Environment) -> void:
	var sky_paint := ShaderMaterial.new()
	sky_paint.shader = SKY
	sky_paint.set_shader_parameter(&"horizon", Color("ecd5ac"))
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_paint
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("819fda")
	environment.ambient_light_sky_contribution = 0.15
	environment.adjustment_saturation = 1.30
	environment.adjustment_contrast = 1.12
	environment.tonemap_exposure = 1.28
	environment.fog_sky_affect = 0.04
	environment.volumetric_fog_density = 0.00085
	for layer: MeshInstance3D in level.get_node("MistLayers").get_children():
		var original := layer.material_override as StandardMaterial3D
		if original:
			var mist := ShaderMaterial.new()
			mist.shader = MIST
			mist.set_shader_parameter(&"opacity", original.albedo_color.a)
			layer.material_override = mist
	for node: MeshInstance3D in level.get_node("Architecture").find_children("*", "MeshInstance3D", true, false):
		if not node.mesh:
			continue
		if node.material_override:
			node.material_override = material(node.material_override)
		else:
			for i in node.mesh.get_surface_count():
				node.set_surface_override_material(i, material(node.get_active_material(i)))
	for node: MultiMeshInstance3D in level.get_node("UrbanBotanicalProps").find_children("*", "MultiMeshInstance3D", false, false):
		var mesh := node.multimesh.mesh.duplicate() as Mesh
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, material(mesh.surface_get_material(i)))
		node.multimesh.mesh = mesh
