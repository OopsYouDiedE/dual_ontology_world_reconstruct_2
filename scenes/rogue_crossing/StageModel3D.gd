@tool
extends Node3D
## Holds a crossing fixture's authored Blender model and gives it the hall finish (toon
## HallFinish pigments) in the editor and in game alike, so the stage scene looks the same
## while editing as it does in play.

const HallFinish := preload("res://scenes/components/rendering/surfaces/HallFinish.gdshader")
const KIT_PIGMENTS := {"walnut": "53616b", "oxblood": "687884", "dark": "303940", "paper": "d9d5bd", "ivory": "d3d0bf", "ink": "30333a"}

func _ready() -> void:
	apply_hall_finish(self)

static func apply_hall_finish(root: Node3D) -> void:
	var paints := {}
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null: continue
		for i in part.mesh.get_surface_count():
			var source := part.get_active_material(i) as StandardMaterial3D
			if source == null or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			var key := source.resource_name if KIT_PIGMENTS.has(source.resource_name) else "__std_" + str(source.get_instance_id())
			if not paints.has(key):
				var mat := ShaderMaterial.new()
				mat.shader = HallFinish
				var color: Color = Color(KIT_PIGMENTS[key]) if KIT_PIGMENTS.has(key) else source.albedo_color
				mat.set_shader_parameter("pigment", color)
				mat.set_shader_parameter("surface_roughness", source.roughness)
				mat.set_shader_parameter("grain", 0.045 if source.metallic > 0.35 else 0.06)
				mat.set_shader_parameter("wood", 1.0 if key == "walnut" else 0.0)
				mat.set_shader_parameter("pale_wash", 0.08 if key in ["paper", "ivory"] else 0.0)
				mat.set_shader_parameter("toon_on", true)
				mat.set_shader_parameter("toon_strength", 0.86)
				paints[key] = mat
			part.set_surface_override_material(i, paints[key])
