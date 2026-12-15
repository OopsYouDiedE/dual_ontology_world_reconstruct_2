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
	var cast := "--cast" in OS.get_cmdline_user_args()
	var roles := ["detective","hale","quer","lucian"]
	var people: Array[Node3D] = []
	for i in 4:
		var person := Node3D.new()
		viewport.add_child(person)
		person.position.x = (i - 1.5) * 0.99
		if not Cast.attach_hero(person, roles[i] if cast else "whitebox"):
			quit(1)
			return
		people.append(person)
		person.process_mode = Node.PROCESS_MODE_DISABLED
	if "--cloth-movie" in OS.get_cmdline_user_args():
		await record(viewport, camera, people)
		viewport.free()
		quit()
		return
	var samples := [
		["layers", [2, 1, 0, 2], ["idle","idle","idle","idle"], [0,0,0,180]],
		["actions", [2,2,2,2], ["walk","run","interact","crouch_idle"], [-20,-55,-50,-64]],
		["heads", [2,2,2,2], ["idle","idle","idle","idle"], [0,-32,-90,-145]]
	]
	if cast:
		samples = [
			["cast", ["idle","idle","idle","idle"], 0],
			["reverse", ["idle","idle","idle","idle"], 180],
			["stride", ["walk","walk","walk","walk"], 37],
			["run", ["run","run","run","run"], -60],
		].map(func(v: Array) -> Array: return [v[0], [2,2,2,2], v[1], [v[2],v[2],v[2],v[2]]])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/design/character_fit/evidence"))
	for sample in samples:
		if sample[0] == "stride":
			camera.size = 2.30
		if sample[0] == "run":
			camera.size = 2.84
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
			if cast:
				var driver := person.find_child("GarmentMotion", true, false) as Cast.Motion
				driver.primed = false
				for frame in 20:
					animator.seek(animator.current_animation_length * (0.12 + frame * 0.01), true)
					driver._process(1.0 / 60.0)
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

func record(viewport: SubViewport, camera: Camera3D, people: Array[Node3D]) -> void:
	var folder := "res://artifacts/figure_fit/wardrobe_movie/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	camera.size = 2.48
	for i in 4:
		var animation: AnimationPlayer = people[i].get_meta("animation_player")
		animation.play("walk", 0.0)
		people[i].position.x = (i - 1.5) * 1.18
	for frame in range(144):
		var t := frame / 143.0
		var yaw := 0.5 * (1.0 - cos(t * TAU)) * PI
		for person in people:
			var animation: AnimationPlayer = person.get_meta("animation_player")
			var driver := person.find_child("GarmentMotion", true, false) as Cast.Motion
			person.rotation.y = yaw
			animation.seek(fposmod(frame / 24.0, animation.current_animation_length),true)
			driver._process(1.0 / 24.0)
		await RenderingServer.frame_post_draw
		var err := viewport.get_texture().get_image().save_png(folder+"%04d.png" % frame)
		if err != OK:
			push_error("Failed to capture frame %s" % frame)
			quit(1)
			return
	print("Captured 144 frames")
