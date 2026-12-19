extends SceneTree
## Run with -- --no-mouse-capture. Draw all designs at comparable screen size.
func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	if not "--no-mouse-capture" in OS.get_cmdline_user_args():
		quit(2)
		return
	var members := "--members" in OS.get_cmdline_user_args()
	var columns := 8 if members else 7
	var lines := 11 if members else 6
	var scene := "MemberLibrary" if members else "WorkshopLibrary"
	var output := "res://artifacts/hillside/" + ("members" if members else "workshop")
	var vp := SubViewport.new()
	vp.size = Vector2i(columns,lines)*360
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = 0.0
	root.add_child(vp)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = lines*2
	camera.position.z = 18
	vp.add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("18212f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e1edff")
	env.ambient_light_energy = .62
	camera.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42,-32,0)
	light.light_energy = 1.45
	vp.add_child(light)
	var library := (load("res://levels/prologue_imperial_tower/%s.tscn" % scene) as PackedScene).instantiate()
	vp.add_child(library)
	var index := 0
	for piece in library.get_children():
		var spin := Basis(Vector3.RIGHT,.36)*Basis(Vector3.UP,-.55)
		var bounds: AABB = Transform3D(spin,Vector3.ZERO)*piece._preview.mesh.get_aabb()
		var factor := 1.43/maxf(bounds.size.x,bounds.size.y)
		var cell := Vector3(index%columns*2-columns+1,lines-.94-floori(float(index)/columns)*2,0)
		piece.transform = Transform3D(spin.scaled(Vector3.ONE*factor),cell-bounds.get_center()*factor)
		var label := Label.new()
		label.text = piece.pattern
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(index%columns*360, floori(float(index)/columns)*360+303)
		label.size = Vector2(360,44)
		label.add_theme_font_size_override("font_size",25)
		label.modulate = Color("ffe2ae")
		vp.add_child(label)
		index += 1
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 5: await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts/hillside"))
	var img := vp.get_texture().get_image()
	var result := img.save_png(output+".png")
	img.resize(columns*180,lines*180,Image.INTERPOLATE_LANCZOS)
	img.save_png(output+"_small.png")
	quit(result)
