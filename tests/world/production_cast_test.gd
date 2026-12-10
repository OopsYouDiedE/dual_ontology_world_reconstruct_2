extends SceneTree
## Headless: verify the production loader. Forward+: also photograph the same surfaces.
const Cast := preload("res://gameplay/crossing/Roster.gd")
const Body := preload("res://gameplay/crossing/ProductionCast.gd")
const OUTFIT_HEROES := ["detective", "hale", "quer", "lucian"]
const OUTFIT_CLIPS := [&"idle", &"walk", &"run", &"interact", &"examine"]
func _initialize() -> void:
	run.call_deferred()

func _find_thigh_bone(skeleton: Skeleton3D) -> int:
	for name in ["thigh_l", "mixamorig_LeftUpLeg", "mixamorig:LeftUpLeg", "LeftUpLeg"]:
		var idx := skeleton.find_bone(name)
		if idx >= 0:
			return idx
	return -1

func _roster_works() -> bool:
	var hero_count := 0
	for id: String in Cast.NAMES:
		var is_hero := id.to_lower() in Cast.HERO_IDS
		var holder := Node3D.new()
		root.add_child(holder)
		var attached: bool = Cast.attach(holder, id)
		if not is_hero:
			# Residents have no body yet: no model, no children, no animator, no error.
			var bare := not attached and holder.get_child_count() == 0 and not holder.has_meta("model_source") and not holder.has_meta("character_animator")
			holder.queue_free()
			if not bare: return false
			continue
		hero_count += 1
		var ok: bool = attached and holder.get_meta("model_source", "") == (Body.HERO_DIR % id.to_lower())
		if not ok:
			holder.queue_free()
			return false
		var player := holder.get_meta("animation_player") as AnimationPlayer
		var skeleton := holder.get_meta("skeleton") as Skeleton3D
		var model := holder.get_child(0) as Node3D
		var torso := _find_thigh_bone(skeleton)
		ok = torso >= 0 and player.has_animation(&"idle") and player.has_animation(&"walk") and player.has_animation(&"interact")
		if ok:
			player.play(&"walk")
			player.advance(0.0)
			var neutral := skeleton.get_bone_pose_rotation(torso)
			player.advance(0.225)
			ok = not neutral.is_equal_approx(skeleton.get_bone_pose_rotation(torso))
		var toon_found := false
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var active := mesh.get_active_material(i) as ShaderMaterial
				if active != null and active.shader == Body.FINISH and active.get_shader_parameter("toon_on"):
					toon_found = true
		await process_frame
		holder.queue_free()
		await process_frame
		if not ok or not toon_found: return false
	return hero_count == 2  # Quer, Lucian are the roster names that are heroes

func _no_r05_references() -> bool:
	if FileAccess.file_exists("res://assets/characters/mpfb/r05_formal.glb"): return false
	return not _scan("res://", ["gd", "tscn", "tres", "cs"])

func _scan(dir_path: String, exts: Array) -> bool:
	for dir in DirAccess.get_directories_at(dir_path):
		if dir.begins_with(".") or dir in ["tools", "tests", "docs", "addons"]: continue
		if _scan(dir_path.path_join(dir), exts): return true
	for file in DirAccess.get_files_at(dir_path):
		if file.get_extension() not in exts: continue
		var text := FileAccess.get_file_as_string(dir_path.path_join(file)).to_lower()
		if text.contains("r05_formal") or text.contains("characters/mpfb"):
			printerr("R-05 reference remains: ", dir_path.path_join(file))
			return true
	return false

func _fitted_heroes_animate() -> bool:
	for id: String in OUTFIT_HEROES:
		var holder := Node3D.new()
		root.add_child(holder)
		if not Body.attach_hero(holder, id):
			return false
		var skeleton := holder.get_meta("skeleton") as Skeleton3D
		var player := holder.get_meta("animation_player") as AnimationPlayer
		var thigh := _find_thigh_bone(skeleton)
		var cloth := false
		for mesh: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count():
				var active := mesh.get_active_material(surface) as ShaderMaterial
				if active != null and active.shader == Body.CLOTH:
					cloth = cloth or (active.get_shader_parameter("toon_on") and active.get_shader_parameter("two_tone") and active.get_shader_parameter("base_texture") != null)
		var ok: bool = cloth and thigh >= 0 and skeleton.get_bone_count() == 52 and holder.get_meta("model_source") == (Body.HERO_DIR % id)
		for clip: StringName in OUTFIT_CLIPS:
			if not player.has_animation(clip):
				ok = false
				break
			player.play(clip)
			player.advance(0.0)
			player.seek(player.get_animation(clip).length * 0.4, true)
			ok = ok and skeleton.get_bone_global_pose(thigh).is_finite()
		holder.free()
		if not ok:
			printerr("Invalid fitted outfit rig or clip: ", id)
			return false
	return true

func run() -> void:
	if not _fitted_heroes_animate():
		quit(1); return
	if not await _roster_works():
		printerr("Heroes must load from HERO_DIR with Toon finish and animation; residents must have no body and no errors"); quit(1); return
	if not _no_r05_references():
		printerr("R-05 / MPFB assets must be gone from res://"); quit(1); return
	var model := Node3D.new()
	root.add_child(model)
	if not Cast.attach(model, "detective") or model.get_meta("model_source", "") != (Body.HERO_DIR % "detective"):
		printerr("Production detective must load the Tripo hero GLB"); quit(1); return
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.size() != 1 or (skeletons[0] as Skeleton3D).get_bone_count() != 52:
		printerr("Expected one 52-bone Mixamo skeleton on detective hero"); quit(1); return
	var count := 0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as ShaderMaterial
			if not mat or mat.shader not in [Body.FINISH, Body.CLOTH] or not mat.get_shader_parameter("toon_on"):
				printerr("Missing shared Toon finish: ", mesh.name, " surface ", i); quit(1); return
			count += 1
	if count == 0:
		printerr("No detective mesh surfaces"); quit(1); return
	print("Tripo detective: ", count, " Toon surfaces")
	if DisplayServer.get_name() != "headless":
		if RenderingServer.get_current_rendering_method() != "forward_plus":
			printerr("Character capture requires Forward+"); quit(1); return
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		root.size = Vector2i(1080,720)
		var world := WorldEnvironment.new()
		world.environment = Environment.new()
		world.environment.background_mode = Environment.BG_COLOR
		world.environment.background_color = Color("8e9998")
		world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world.environment.ambient_light_color = Color("dce6e9")
		world.environment.ambient_light_energy = 0.65
		root.add_child(world)
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.position = Vector3(-1.3,2.1,2.0)
		light.look_at(Vector3.ZERO)
		light.light_energy = 1.5
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 2.03
		root.add_child(camera)
		var copies := [model]
		for i in 2:
			var copy := Node3D.new()
			root.add_child(copy)
			Cast.attach(copy, "detective")
			copies.append(copy)
		for i in 3:
			copies[i].position.x = (i - 1) * 0.93
			copies[i].rotation.y = [0.0, 0.67, 2.85][i]
		camera.position = Vector3(0,0.91,3.5)
		camera.look_at(Vector3(0,0.91,0)); camera.make_current()
		for i in 12: await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := ProjectSettings.globalize_path("res://.runtime/toon-cast")
		DirAccess.make_dir_recursive_absolute(path)
		if image.get_size() != Vector2i(1080,720) or image.save_jpg(path+"/detective-toon.jpg",0.94) != OK:
			printerr("Expected a 1080x720 JPG capture"); quit(1); return
		# Also capture all 4 Tripo heroes side-by-side (detective, hale, quer, lucian)
		for c in copies: c.queue_free()
		await process_frame
		var xs := [-1.35, -0.45, 0.45, 1.35]
		var lineup := []
		for i in OUTFIT_HEROES.size():
			var h := Node3D.new()
			root.add_child(h)
			Cast.attach(h, OUTFIT_HEROES[i])
			h.position.x = xs[i]
			h.rotation.y = [0.15, -0.20, 0.25, -0.15][i]
			lineup.append(h)
		camera.size = 2.35
		camera.position = Vector3(0, 0.95, 3.8)
		camera.look_at(Vector3(0, 0.95, 0))
		for i in 12: await RenderingServer.frame_post_draw
		var lineup_img := root.get_texture().get_image()
		lineup_img.save_jpg(path + "/heroes-lineup.jpg", 0.94)
		for h in lineup: h.rotation.y = PI
		for i in 8: await RenderingServer.frame_post_draw
		var back_img := root.get_texture().get_image()
		back_img.save_jpg(path + "/heroes-back.jpg", 0.94)
		for clip: StringName in [&"walk", &"interact"]:
			for i in lineup.size():
				lineup[i].rotation.y = [-0.52, 0.35, -0.35, 0.52][i]
				var anim := lineup[i].get_meta("animation_player") as AnimationPlayer
				anim.play(clip)
				anim.advance(0.0)
				anim.seek(anim.get_animation(clip).length * 0.4, true)
				anim.pause()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(path + "/heroes-%s.jpg" % clip, 0.94)

	print("PASS: hero GLB Toon roster; residents have no body model")
	quit(0)
