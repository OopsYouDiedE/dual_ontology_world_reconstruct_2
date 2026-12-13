extends RefCounted
## Local to the developed nodes. The original material may be shared with the
## source exhibit, so never edit it or apply a screen-wide colour filter.
const SILVER := preload("PhotoSilver.gdshader")


static func develop(room: Node3D) -> void:
	room.set_meta(&"whitebox_preserve", true)
	for part in room.get_children():
		part.set_meta(&"whitebox_preserve", true)
		if part is SmartFloorZone3D:
			part.floor_zone_rebuilt.connect(_finish.bind(part))
		elif part is SmartWall3D:
			part.wall_rebuilt.connect(_finish.bind(part))
		elif part is DeskLamp:
			part.light_color = Color.WHITE
			part.lamp_toggled.connect(_lamp_changed.bind(part))
		_finish(part)
	for light: Light3D in room.find_children("*", "Light3D", true, false):
		light.light_color = Color.WHITE


static func _lamp_changed(_enabled: bool, lamp: DeskLamp) -> void:
	_finish(lamp)


static func _finish(part: Node3D) -> void:
	var converted := {}
	for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh or mesh.mesh.get_surface_count() == 0:
			continue
		var source := mesh.get_meta(&"photo_original", null) as Material if mesh.has_meta(&"photo_original") else mesh.get_active_material(0)
		if source is ShaderMaterial and source.shader == SILVER:
			continue
		if part is DeskLamp and source:
			# The lamp animates its own bulb and shade materials when switched.
			mesh.set_meta(&"photo_original", source)
		if not converted.has(source):
			converted[source] = _material(source)
		mesh.material_override = converted[source]
		mesh.set_meta(&"whitebox_preserve", true)


static func _material(source: Material) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SILVER
	var ink := Color("cccaca")
	if source is BaseMaterial3D:
		ink = source.albedo_color
		if source.albedo_texture:
			result.set_shader_parameter("detail", source.albedo_texture)
		if source.emission_enabled:
			result.set_shader_parameter("glow", source.emission.srgb_to_linear().get_luminance() * source.emission_energy_multiplier)
		result.set_shader_parameter("shine", 0.08 + 0.55 * source.metallic)
	elif source is ShaderMaterial:
		var tint: Variant = source.get_shader_parameter("albedo_color")
		if tint is Color:
			ink = tint
	result.set_shader_parameter("tone", clampf(ink.srgb_to_linear().get_luminance(), 0.025, 0.88))
	return result
