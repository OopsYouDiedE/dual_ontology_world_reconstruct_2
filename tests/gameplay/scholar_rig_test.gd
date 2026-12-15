extends SceneTree
## Run with --headless -s res://tests/gameplay/scholar_rig_test.gd -- --no-mouse-capture
const Player = preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Cast = preload("res://gameplay/crossing/ProductionCast.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func run() -> void:
	var player := Player.new()
	root.add_child(player)
	var visual: Node3D = player.visual
	var skeleton := visual.get_meta("skeleton") as Skeleton3D
	var animator := visual.get_meta("animation_player") as AnimationPlayer
	var layers: Array = visual.get_meta("scholar_layers", [])
	check(layers.size() == 4, "Missing scholar pieces")
	check(visual.find_child("WhiteboxMannequin", true, false) == null, "Still wearing placeholder")
	check(skeleton.get_bone_count() == 52, "Unexpected skeleton")
	check(player.get_bound_controller_clips().size() == 31, "Missing clips")
	check(player.outfit == 2, "Default should be the long coat")
	var binds := {}
	var painted := {}
	for part: MeshInstance3D in layers:
		check(part.get_node(part.skeleton) == skeleton, "Detached skin " + part.name)
		check(part.get_meta("whitebox_preserve", false), "Lost finish " + part.name)
		for i in part.mesh.get_surface_count():
			var finish := part.get_active_material(i) as ShaderMaterial
			check(finish != null, "Missing detective shader")
			if finish:
				var panel := int(finish.get_shader_parameter("panel"))
				if panel in [1, 2, 3]:
					var tex := finish.get_shader_parameter("pen" if panel == 3 else "illustration") as Texture2D
					check(tex != null, "Missing texture on panel %s" % panel)
					painted[panel] = true
		for i in part.skin.get_bind_count():
			var id := skeleton.find_bone(part.skin.get_bind_name(i))
			check(id >= 0, "Missing bone in " + part.name)
			if id >= 0:
				binds[id] = part.skin.get_bind_pose(i)
	check(painted.size() == 3, "Face, hair and cloth textures must all be bound")
	check(binds.size() == 52, "Not all skin binds resolve")
	var samples := 0
	var export_poses := "--scholar-poses" in OS.get_cmdline_user_args()
	var poses := {}
	for layer in [2, 0, 1]:
		check(player.outfit == layer, "Layer switch failed")
		for part: MeshInstance3D in layers:
			var expected: bool = part.name == &"DetectiveCommon" or part.name == Cast.COATS[layer]
			check(part.visible == expected, "Visibility mismatch " + part.name)
		for clip in Player.CONTROLLER_ALL_CLIPS:
			if not animator.has_animation(clip):
				check(false, "Missing " + clip)
				continue
			var duration := animator.get_animation(clip).length
			check(duration > 0.0, "Zero duration " + clip)
			animator.play(clip, 0.0)
			for t in [0.0, 0.25, 0.5, 0.75, 0.999]:
				animator.seek(duration * t, true)
				var transforms := {}
				for id: int in binds:
					var m: Transform3D = skeleton.get_bone_global_pose(id) * binds[id]
					check(m.is_finite() and absf(m.basis.determinant()) > 0.01, "Broken " + clip)
					if export_poses and t == 0.5 and layer == 1:
						var key := String(skeleton.get_bone_name(id)).get_slice("_", 1)
						transforms[key] = [m.basis.x.x,m.basis.y.x,m.basis.z.x,m.origin.x,
							m.basis.x.y,m.basis.y.y,m.basis.z.y,m.origin.y,
							m.basis.x.z,m.basis.y.z,m.basis.z.z,m.origin.z]
				if not transforms.is_empty():
					poses[clip] = transforms
				samples += 1
		var prev := animator.current_animation
		player.handle_player_key(KEY_O)
		check(animator.current_animation == prev, "Switch interrupted playback")
	check(samples == 465 and player.outfit == 2, "Incomplete sample sweep")
	if export_poses:
		var file := FileAccess.open("res://artifacts/scholar_poses.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(poses))
		file.close()
	print("Scholar layers=", layers.size(), " binds=", binds.size(), " clips=", player.get_bound_controller_clips().size(), " samples=", samples, " failures=", failures)
	player.free()
	quit(1 if failures else 0)
