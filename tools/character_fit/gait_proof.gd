extends SceneTree
## Reproducible preview using the player's actual BlendSpace and cloth driver.
const Cast = preload("res://gameplay/crossing/ProductionCast.gd")
const FPS := 30
const OUT := "res://artifacts/figure_fit/gait/"
const STEPS := [0.0, 1.12, 1.85, 2.5, 3.4]


func _initialize() -> void:
	capture.call_deferred()


func pace(t: float) -> float:
	var speed := 0.0
	for i in range(1, STEPS.size()):
		speed = lerpf(speed, STEPS[i], smoothstep(i*1.65-0.95,i*1.65-0.52,t))
	return lerpf(speed, 0.0, smoothstep(7.8,8.55,t))


func capture() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1440, 720)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.12
	camera.position = Vector3(0, 0.92, 5)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("f5e7cf")
	viewport.add_child(camera)
	var floor_line := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(4.24,0.004,0.01)
	floor_line.mesh = bar
	floor_line.position.z = -1
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("bcae97")
	floor_line.material_override = ink
	viewport.add_child(floor_line)
	var people: Array[Node3D] = []
	var movie := "--movie" in OS.get_cmdline_user_args()
	var views := [18, 90, 151] if movie else [0, 45, 90, 135, 180]
	for i in views.size():
		var person := Node3D.new()
		viewport.add_child(person)
		person.position.x = (i-(views.size()-1)*0.5)*(1.37 if movie else 0.81)
		person.rotation.y = deg_to_rad(views[i])
		if not Cast.attach_hero(person, "detective"):
			quit(1)
			return
		var ctrl: CharacterAnimator = person.get_meta("character_animator")
		ctrl._tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		person.process_mode = Node.PROCESS_MODE_DISABLED
		people.append(person)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for frame in (285 if movie else 5):
		for i in people.size():
			var person := people[i]
			var ctrl: CharacterAnimator = person.get_meta("character_animator")
			var cloth := person.find_child("GarmentMotion",true,false) as Cast.Motion
			if movie:
				ctrl.drive_locomotion(pace(float(frame)/FPS),1.0/FPS)
				ctrl._tree.advance(1.0/FPS)
				ctrl._skeleton.force_update_all_bone_transforms()
				cloth._process(1.0/FPS)
			else:
				var anim := ctrl._anim
				anim.play(["idle","walk_formal","walk","run","sprint"][frame],0)
				anim.seek(anim.current_animation_length * i/5.0,true)
				ctrl._skeleton.force_update_all_bone_transforms()
		await RenderingServer.frame_post_draw
		var path := OUT + ("%04d.png" % frame if movie else "pose%d.png" % frame)
		if viewport.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
	viewport.free()
	quit()
