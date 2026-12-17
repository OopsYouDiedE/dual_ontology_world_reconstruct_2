extends SceneTree
## Render the baked GLB directly. No screen-space muscle overlay. Pass -- --no-mouse-capture.
const DIR := "res://docs/design/character_fit/models/"
const CAST := preload("res://framework/rendering/actors/CastDielectric.gdshader")
const EDGE := preload("res://framework/rendering/actors/CastInkEdge.gdshader")


func _initialize() -> void:
	capture.call_deferred()


func shade(model: Node, strength: float) -> void:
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
			mat.shader = CAST
			mat.set_shader_parameter("base_color", stock.albedo_color)
			if stock.albedo_texture:
				mat.set_shader_parameter("base_texture", stock.albedo_texture)
			if "body_atlas" in tag:
				assert(stock.normal_enabled and stock.normal_texture != null)
				mat.set_shader_parameter("relief_texture", stock.normal_texture)
				mat.set_shader_parameter("relief_strength", strength)
				print(tag, " normal ", stock.normal_texture.get_size(), " strength ", strength)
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
		for mode in ["flat", "baked", "turn"]:
			shade(trio, 0.0 if mode == "flat" else 1.0)
			var angle := -PI/4 if mode == "turn" else 0.0
			for figure in trio.get_children():
				figure.rotation.y += angle
			for frame in 4:
				await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			var filename: String = actor + "_" + mode + ".png"
			if image.save_png(DIR + filename) != OK:
				quit(1)
				return
			print("Wrote ", filename)
		trio.free()
	viewport.free()
	quit()
