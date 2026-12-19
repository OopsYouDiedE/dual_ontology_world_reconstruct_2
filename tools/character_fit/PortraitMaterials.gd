extends RefCounted
## Shared materials for the orthographic plates and the street inspection scene.
const DIR := "res://docs/design/character_fit/models/"
const CAST := preload("res://framework/rendering/actors/PortraitToon.gdshader")
const EDGE := preload("res://framework/rendering/actors/CastInkEdge.gdshader")


var projected: ImageTexture
var direct: ShaderMaterial
var body_sheet: ImageTexture
var body_materials: Array[ShaderMaterial] = []
var _lit := {}


# Keep the offline plate shaders unchanged. The street variants use the
# same pigment functions, with the project's light pass and shadow maps.
func surface_shader(source: Shader) -> Shader:
	if not body_sheet:
		return source
	if not _lit.has(source):
		var lit := Shader.new()
		var code := source.code.replace("unshaded, ", "")
		code = code.replace("shadows_disabled, ", "")
		lit.code = code + '\n#include "res://framework/rendering/actors/StreetLight.gdshaderinc"\n'
		_lit[source] = lit
	return _lit[source]


func direct_material(actor: String) -> ShaderMaterial:
	var art := "res://docs/rendering/stepped_alley/" + actor + "_head_base.png"
	var image := Image.load_from_file(art)
	if image == null:
		push_error("PortraitMaterials: failed to load %s" % art)
		return null
	image.generate_mipmaps()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + actor + "_direct.json"))
	if not (parsed is Dictionary):
		push_error("PortraitMaterials: invalid JSON for %s" % actor)
		return null
	var data: Dictionary = parsed
	var mat := ShaderMaterial.new()
	mat.shader = surface_shader(preload("res://framework/rendering/actors/DirectPortrait.gdshader"))
	mat.set_shader_parameter("drawing", ImageTexture.create_from_image(image))
	mat.set_shader_parameter("top", 3340.0 if actor == "quer" else 3520.0)
	for key in ["centre","origin"]:
		mat.set_shader_parameter(key,Vector2(data[key][0],data[key][1]))
	for i in 2:
		mat.set_shader_parameter("axis_x" if i == 0 else "axis_y", Vector2(data.axes[i][0],data.axes[i][1]))
	var controls := PackedVector4Array()
	for row in data.controls:
		controls.append(Vector4(row[0],row[1],row[2],row[3]))
	assert(controls.size() <= 64)
	mat.set_shader_parameter("count", controls.size())
	controls.resize(64)
	mat.set_shader_parameter("controls", controls)
	return mat


func shade(model: Node, strength: float) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			var stock := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not stock:
				continue
			var tag := stock.resource_name
			var ink := ShaderMaterial.new()
			ink.shader = EDGE
			ink.set_shader_parameter("edge_px", 1.45)
			ink.set_shader_parameter("edge_color", Color("352727"))
			var figure := part.get_parent() as Node3D
			while figure.get_parent() != model:
				figure = figure.get_parent() as Node3D
			var local := figure.global_transform.affine_inverse() * part.global_transform
			if body_sheet and "body_atlas" in tag:
				var skin := ShaderMaterial.new()
				skin.shader = preload("res://framework/rendering/actors/StreetBody.gdshader")
				skin.set_shader_parameter("atlas", stock.albedo_texture)
				skin.set_shader_parameter("relief", stock.normal_texture)
				skin.set_shader_parameter("sheet", body_sheet)
				skin.set_shader_parameter("female", "quer" in tag)
				skin.set_shader_parameter("to_actor", local)
				skin.next_pass = ink
				body_materials.append(skin)
				part.set_surface_override_material(i, skin)
				continue
			if "portrait" in tag:
				ink.set_shader_parameter("painted_lids", direct != null)
				ink.set_shader_parameter("to_actor", local)
				ink.set_shader_parameter("chin_height", 1.443 if "quer" in tag else 1.529)
				ink.set_shader_parameter("edge_px", 2.15)
				ink.set_shader_parameter("edge_color", Color("69382b"))
			if direct and ("portrait" in tag or "helix" in tag or "ocular" in tag or "35211c" in tag or "935c45" in tag):
				var face := direct.duplicate() as ShaderMaterial
				face.set_shader_parameter("ear", "helix" in tag)
				face.set_shader_parameter("to_actor", local)
				if "portrait" in tag or "helix" in tag:
					face.next_pass = ink
				part.set_surface_override_material(i, face)
				continue
			# GLTFDocument maps the base texture's active texcoord to UV at import.
			var mat := ShaderMaterial.new()
			mat.shader = surface_shader(CAST)
			mat.set_shader_parameter("base_color", stock.albedo_color)
			if "portrait" in tag:
				mat.set_shader_parameter("to_actor", local)
				mat.set_shader_parameter("chin_height", ink.get_shader_parameter("chin_height"))
			if stock.albedo_texture:
				mat.set_shader_parameter("base_texture", stock.albedo_texture)
			if projected and "portrait" in tag:
				mat.set_shader_parameter("base_texture", projected)
			if direct and ("body_atlas" in tag or "throat" in tag):
				mat.set_shader_parameter("portrait_neck", true)
				mat.set_shader_parameter("to_actor", local)
				mat.set_shader_parameter("chin_height", 1.443 if "quer" in tag else 1.529)
			if "body_atlas" in tag:
				assert(stock.normal_enabled and stock.normal_texture != null)
				mat.set_shader_parameter("relief_texture", stock.normal_texture)
				mat.set_shader_parameter("relief_strength", strength)
				print(tag, " normal ", stock.normal_texture.get_size(), " strength ", strength)
			var is_hair := "crown" in tag or tag.begins_with("Ink")
			var pigment := "ocular" in tag or "line" in tag
			mat.set_shader_parameter("portrait", "portrait" in tag or "helix" in tag)
			mat.set_shader_parameter("pigment", pigment)
			mat.set_shader_parameter("iris", "5b4534" in tag or "663f30" in tag)
			mat.set_shader_parameter("hair", is_hair)
			if not pigment and not is_hair:
				mat.next_pass = ink
			part.set_surface_override_material(i, mat)


func hide_legacy(trio: Node3D) -> void:
	for part in trio.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.mesh.get_surface_count() == 0:
			continue
		var mat0: Material = part.mesh.surface_get_material(0)
		var tag: String = mat0.resource_name if mat0 != null else ""
		part.visible = part.mesh.get_surface_count() > 1 or "portrait" in tag or "ocular" in tag or "line" in tag


func paint_locks(hair: Node3D, actor: String) -> void:
	var walnut := ShaderMaterial.new()
	walnut.shader = surface_shader(preload("res://framework/rendering/actors/DetectiveLocks.gdshader"))
	for mesh in hair.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			if "Vermilion" in mesh.mesh.surface_get_material(i).resource_name:
				var ribbon := walnut.duplicate() as ShaderMaterial
				ribbon.set_shader_parameter("ribbon", true)
				mesh.set_surface_override_material(i, ribbon)
			else:
				var stock := mesh.mesh.surface_get_material(i) as StandardMaterial3D
				var painted := walnut.duplicate() as ShaderMaterial
				if "HairSilk" in stock.resource_name:
					painted.shader = surface_shader(preload("res://framework/rendering/actors/HairSilk.gdshader"))
				elif "HairCore" in stock.resource_name:
					var edge := ShaderMaterial.new()
					edge.shader = EDGE
					edge.set_shader_parameter("edge_px", 1.0)
					edge.set_shader_parameter("edge_color", Color("281715"))
					painted.next_pass = edge
				var texture := stock.albedo_texture if stock != null else null
				if texture != null:
					var atlas := texture.get_image()
					if atlas != null and not atlas.is_compressed() and not atlas.has_mipmaps():
						atlas.generate_mipmaps()
						texture = ImageTexture.create_from_image(atlas)
					painted.set_shader_parameter("paint", texture)
				if actor == "quer":
					painted.set_shader_parameter("back_dir", Vector3(-0.78, 0.82, -0.58))
				if "--no-hair-paint" in OS.get_cmdline_user_args():
					painted.set_shader_parameter("transfer", 0.0)
				mesh.set_surface_override_material(i, painted)
