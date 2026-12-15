extends SceneTree
## Offscreen orthographic proofs via the actual game loader.
const Cast = preload("res://gameplay/crossing/ProductionCast.gd")


func _initialize() -> void:
	capture.call_deferred()


func capture() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 800)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.98
	camera.position = Vector3(0, 0.89, 5)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("fae6c7")
	viewport.add_child(camera)
	var people: Array[Node3D] = []
	for i in 4:
		var person := Node3D.new()
		viewport.add_child(person)
		person.position.x = (i - 1.5) * 0.99
		if not Cast.attach_hero(person, "whitebox"):
			quit(1)
			return
		people.append(person)
		person.process_mode = Node.PROCESS_MODE_DISABLED
	var samples := [
		["layers", [2, 1, 0, 2], ["idle","idle","idle","idle"], [0,0,0,180]],
		["actions", [2,2,2,2], ["walk","run","interact","crouch_idle"], [-20,-55,-50,-64]],
		["heads", [2,2,2,2], ["idle","idle","idle","idle"], [0,-32,-90,-145]]
	]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/design/character_fit/evidence"))
	for sample in samples:
		if sample[0] == "heads":
			camera.size = 0.65
			camera.position.y = 1.525
		for i in 4:
			var person := people[i]
			person.rotation.y = deg_to_rad(sample[3][i])
			person.position.x = (i - 1.5) * camera.size * 0.5
			Cast.set_outfit(person, sample[1][i])
			var animator: AnimationPlayer = person.get_meta("animation_player")
			animator.play(sample[2][i], 0)
			animator.seek(animator.current_animation_length * 0.31, true)
		for j in 3:
			await RenderingServer.frame_post_draw
		var path := "res://docs/design/character_fit/evidence/player-%s.png" % sample[0]
		var error := viewport.get_texture().get_image().save_png(path)
		if error != OK:
			quit(1)
			return
		print("Saved ", path)
	viewport.free()
	quit()
