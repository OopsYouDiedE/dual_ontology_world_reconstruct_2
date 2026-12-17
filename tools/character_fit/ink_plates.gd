extends SceneTree
## Render the baked GLB directly. No screen-space muscle overlay. Pass -- --no-mouse-capture.
const DIR := "res://docs/design/character_fit/models/"
const CAST := preload("res://framework/rendering/actors/PortraitToon.gdshader")
const EDGE := preload("res://framework/rendering/actors/CastInkEdge.gdshader")


var projected: ImageTexture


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
			ink.set_shader_parameter("edge_px", 1.45)
			ink.set_shader_parameter("edge_color", Color("352727"))
			# GLTFDocument maps the base texture's active texcoord to UV at import.
			var mat := ShaderMaterial.new()
			mat.shader = CAST
			mat.set_shader_parameter("base_color", stock.albedo_color)
			if stock.albedo_texture:
				mat.set_shader_parameter("base_texture", stock.albedo_texture)
			if projected and "portrait" in tag:
				mat.set_shader_parameter("base_texture", projected)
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


func save_plate(viewport: SubViewport, filename: String) -> void:
	for frame in 4:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	if image.save_png(DIR + filename) != OK:
		quit(1)
		return
	print("Wrote ", filename)


func capture() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2520, 1910)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 0.89, 5)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("fff6e8")
	viewport.add_child(camera)
	for actor in ["detective", "quer"]:
		viewport.size = Vector2i(2520, 1910)
		camera.near = 3.5
		camera.far = 14.0
		camera.size = 1.91
		camera.position.y = 0.89
		if "--project-face" in OS.get_cmdline_user_args():
			var face := Image.load_from_file(DIR + actor + "_projected.png")
			if not face or face.is_empty():
				quit(1)
				return
			face.generate_mipmaps()
			projected = ImageTexture.create_from_image(face)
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
			if projected:
				shade(trio, 1.0)
				break
			shade(trio, 0.0 if mode == "flat" else 1.0)
			var angle := -PI/4 if mode == "turn" else 0.0
			for figure in trio.get_children():
				figure.rotation.y += angle
			await save_plate(viewport, actor + "_" + mode + ".png")
		var pivot := 1.524 if actor == "quer" else 1.625
		camera.position.y = pivot
		camera.size = 0.46
		viewport.size = Vector2i(2880, 720)
		trio.add_child(body.duplicate())
		for i in 4:
			var head := trio.get_child(i) as Node3D
			head.rotation = Vector3.ZERO
			head.rotate_y([0.0, -PI/2, PI, -PI/4][i])
			if i == 3:
				head.rotate_x(PI/6)
			var shift: float = [0.0, -0.074, 0.0, -0.072][i] if actor == "quer" else 0.0
			head.position = Vector3((i-1.5)*0.46 + shift, pivot, 0) - head.basis.y*pivot
		for mode in ["hair", "base", "eyes"]:
			if mode == "base":
				for part in trio.find_children("*", "MeshInstance3D", true, false):
					var tag: String = part.mesh.surface_get_material(0).resource_name
					part.visible = "portrait" in tag or "ocular" in tag or "35211c" in tag or "935c45" in tag or part.mesh.get_surface_count() > 1
			if mode == "eyes":
				viewport.size = Vector2i(1600, 600)
				camera.position.x = -0.69
				camera.size = 0.06
			var prefix := "_projected_" if projected else "_toon_"
			await save_plate(viewport, actor + prefix + mode + ".png")
		camera.position.x = 0
		trio.free()
	viewport.free()
	quit()
