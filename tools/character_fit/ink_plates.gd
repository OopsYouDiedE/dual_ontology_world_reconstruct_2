extends SceneTree
## Offscreen Godot proof. Run muscle_lines.cjs first, then launch with -- --no-mouse-capture.
const DIR := "res://docs/design/character_fit/models/"
const CAST := preload("res://framework/rendering/actors/CastDielectric.gdshader")
const EDGE := preload("res://framework/rendering/actors/CastInkEdge.gdshader")


func _initialize() -> void:
	capture.call_deferred()


func shade(model: Node, paper: bool, study: Shader) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var stock := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not stock:
				continue
			var tag := stock.resource_name
			var ink := ShaderMaterial.new()
			ink.shader = EDGE
			ink.set_shader_parameter("edge_px", 0.95)
			ink.set_shader_parameter("edge_color", Color("352727"))
			# GLTFDocument maps the base texture's active texcoord to UV at import.
			var mat := ShaderMaterial.new()
			mat.shader = study if paper else CAST
			mat.set_shader_parameter("base_color", stock.albedo_color)
			if stock.albedo_texture:
				mat.set_shader_parameter("base_texture", stock.albedo_texture)
			if not paper:
				mat.set_shader_parameter("rim_strength", 0.065)
				mat.set_shader_parameter("surface_roughness", 0.92)
				mat.set_shader_parameter("double_sided", true)
			if not ("ocular" in tag or "line" in tag):
				mat.next_pass = ink
			part.set_surface_override_material(i, mat)


func capture() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2520, 1910)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.91
	camera.position = Vector3(0, 0.89, 5)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("fff6e8")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("fffbff")
	camera.environment.ambient_light_energy = 0.53
	viewport.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -32, 0)
	sun.light_energy = 0.66
	sun.light_color = Color("fff9ef")
	viewport.add_child(sun)
	var study := Shader.new()
	study.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 base_color : source_color = vec4(1.0);
uniform sampler2D base_texture : source_color, hint_default_white;
void fragment() {
	vec3 pigment = base_color.rgb * texture(base_texture, UV).rgb;
	float value = dot(pigment, vec3(0.33, 0.53, 0.14));
	float tone = smoothstep(0.012, 0.36, value);
	ALBEDO = mix(vec3(0.13,0.09,0.075),vec3(1.0,0.92,0.81),sqrt(tone));
}
"""
	for actor in ["detective", "quer"]:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(DIR + actor + "_sculpt.glb", state) != OK:
			quit(1)
			return
		var trio := Node3D.new()
		viewport.add_child(trio)
		var body := doc.generate_scene(state) as Node3D
		for i in 3:
			var figure := body if i == 0 else body.duplicate() as Node3D
			trio.add_child(figure)
			figure.position.x = (i-1)*0.84
			figure.rotation.y = [0.0, -PI/2, PI][i]
		var lines := Image.new()
		if lines.load_svg_from_string(FileAccess.get_file_as_string(DIR + actor + "_muscle.svg")) != OK:
			quit(1)
			return
		for paper in [true, false]:
			shade(trio, paper, study)
			for frame in 4:
				await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			if not paper:
				image.save_png(DIR + actor + "_cast.png")
			image.blend_rect(lines, Rect2i(Vector2i.ZERO, lines.get_size()), Vector2i.ZERO)
			var filename: String = actor + ("_study.png" if paper else "_ink.png")
			if image.save_png(DIR + filename) != OK:
				quit(1)
				return
			print("Wrote ", filename)
		trio.free()
	viewport.free()
	quit()
