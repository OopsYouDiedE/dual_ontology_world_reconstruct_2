extends SceneTree
## Render the baked GLB directly. No screen-space muscle overlay. Pass -- --no-mouse-capture.
const DIR := "res://docs/design/character_fit/models/"
var paints := preload("res://tools/character_fit/PortraitMaterials.gd").new()


func _initialize() -> void:
	capture.call_deferred()


func save_plate(viewport: SubViewport, filename: String) -> void:
	for frame in 4:
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	if image.get_width() == 5760:
		image.resize(2880, 720, Image.INTERPOLATE_LANCZOS)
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
	var target := "quer" if "--quer-locks" in OS.get_cmdline_user_args() else "detective"
	var locks := target == "quer" or "--locks" in OS.get_cmdline_user_args()
	for actor in ["detective", "quer"]:
		if locks and actor != target:
			continue
		viewport.size = Vector2i(2520, 1910)
		camera.near = 3.5
		camera.far = 14.0
		camera.size = 1.91
		camera.position.y = 0.89
		if locks or "--direct" in OS.get_cmdline_user_args():
			paints.direct = paints.direct_material(actor)
		elif "--project-face" in OS.get_cmdline_user_args():
			var face := Image.load_from_file(DIR + actor + "_projected.png")
			if not face or face.is_empty():
				quit(1)
				return
			face.generate_mipmaps()
			paints.projected = ImageTexture.create_from_image(face)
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
			if paints.projected or paints.direct:
				paints.shade(trio, 1.0)
				break
			paints.shade(trio, 0.0 if mode == "flat" else 1.0)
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
				head.rotate_x(PI/4 if locks else PI/6)
				if locks:
					# View direction in head space, unaffected by framing offsets.
					var view := head.basis.transposed() * Vector3.BACK
					assert(is_equal_approx(atan2(view.x,view.z), PI/4))
					assert(is_equal_approx(asin(view.y), PI/4))
					assert(is_zero_approx(head.basis.y.x))
					print(actor, " camera direction ", view)
			if locks and i == 1:
				for part: MeshInstance3D in head.find_children("*", "MeshInstance3D", true, false):
					part.set_instance_shader_parameter("eye_study", float(i))
			var shift: float = [0.0, -0.074, 0.0, -0.072][i] if actor == "quer" else 0.0
			head.position = Vector3((i-1.5)*0.46 + shift, pivot, 0) - head.basis.y*pivot
		var cards: Node3D
		if paints.direct:
			# Keep the sculpt and wire spectacles. No legacy hair or ribbon.
			paints.hide_legacy(trio)
			if locks:
				var hair_state := GLTFState.new()
				if doc.append_from_file(DIR + actor + "_locks.glb", hair_state) != OK:
					quit(1)
					return
				var hair := doc.generate_scene(hair_state) as Node3D
				paints.paint_locks(hair, actor)
				for head in trio.get_children():
					head.add_child(hair.duplicate())
				hair.free()
			else:
				cards = preload("res://tools/character_fit/reference_hair.gd").build(actor, pivot)
				viewport.add_child(cards)
		for mode in ["hair", "base", "eyes"]:
			# Supersample the jaw and wire frames without changing the framing.
			viewport.size = Vector2i(5760, 1440) if mode != "eyes" else Vector2i(2880, 720)
			if mode == "base":
				if cards:
					cards.free()
				for part in trio.find_children("*", "MeshInstance3D", true, false):
					var tag: String = part.mesh.surface_get_material(0).resource_name
					part.visible = "portrait" in tag or "ocular" in tag or "35211c" in tag or "935c45" in tag or part.mesh.get_surface_count() > 1
			if mode == "eyes":
				viewport.size = Vector2i(1600, 600)
				camera.position.x = -0.69
				camera.size = 0.06
			var prefix := "_projected_" if paints.projected else "_toon_"
			if paints.direct:
				prefix = "_direct_"
			if locks:
				var suffix := "_locks_plain.png" if "--no-hair-paint" in OS.get_cmdline_user_args() else "_locks_hair.png"
				await save_plate(viewport, actor + suffix)
				# Keep the calibrated study separate from the 45/45 check.
				var source := FileAccess.get_file_as_string(DIR + "portrait_views.js")
				var fits: Dictionary = JSON.parse_string(source.trim_prefix("const portraitViews="))
				var poses := ["fit"]
				if suffix == "_locks_hair.png":
					poses.append("joint")
					if "--refresh-trial" in OS.get_cmdline_user_args():
						poses.append("first" if fits[actor].accepted else "trial")
				for pose in poses:
					var angles: Array = fits[actor].joint.pose.angles if pose == "joint" else fits[actor][pose].angles
					var study := trio.get_child(3) as Node3D
					var center := study.position + study.basis.y*pivot
					study.rotation = Vector3.ZERO
					study.rotate_y(-deg_to_rad(angles[0]))
					study.rotate_x(deg_to_rad(angles[1]))
					study.rotate_z(deg_to_rad(angles[2]))
					study.position = center - study.basis.y*pivot
					var sight := study.basis.transposed() * Vector3.BACK
					assert(is_equal_approx(atan2(sight.x,sight.z),deg_to_rad(angles[0])))
					assert(is_equal_approx(asin(sight.y),deg_to_rad(angles[1])))
					print(actor, " study yaw, elevation, roll ", angles)
					for frame in 4:
						await RenderingServer.frame_post_draw
					var tile := viewport.get_texture().get_image().get_region(Rect2i(4320,0,1440,1440))
					tile.resize(720,720,Image.INTERPOLATE_LANCZOS)
					if tile.save_png(DIR + actor + ("_joint" if pose=="joint" else ("_study" if pose=="fit" else "_alternate")) + suffix) != OK:
						quit(1)
						return
				break
			await save_plate(viewport, actor + prefix + mode + ".png")
		camera.position.x = 0
		trio.free()
	viewport.free()
	quit()
