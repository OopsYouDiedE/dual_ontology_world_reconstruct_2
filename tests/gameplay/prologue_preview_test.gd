extends SceneTree
## Exercise the real controller and separate the staged/audit entry from player mode.
const Preview := preload("res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn")
const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	var previews := ["", "detective", "quer"]
	for hero: String in previews:
		await _check_preview(hero)
	change_scene_to_packed(Preview)
	await scene_changed
	var player := current_scene.get_node_or_null("Prologue/Player") as ShoulderPlayer3D
	_check(player != null and player.hero_id == "quer" and root.get_camera_3d() == player.camera, "F6 defaults to playable Quer")
	print("Prologue player preview: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_preview(hero: String) -> void:
	var preview := Preview.instantiate() as Node3D
	root.add_child(preview)
	var stage := preview.get_node("Prologue")
	var cast := stage.get_node("Characters")
	var camera := root.get_camera_3d()
	_check(camera != null and camera.name == &"Cam1AlleyAirship", "Audit camera without player override")
	_check(cast.get_node("DetectiveRig").visible and cast.get_node("QuerRig").visible, "Both audit leads visible")
	if hero.is_empty():
		_check(not stage.has_node("Player"), "No implicit player in the audit scene")
		preview.queue_free()
		await process_frame
		return
	var actor: ShoulderPlayer3D = preview._start_player(hero)
	_check(actor != null, hero + ": actual controller")
	if actor == null:
		preview.queue_free()
		await process_frame
		return
	await physics_frame
	var skirt := actor.get_node_or_null("SkirtClearance")
	_check((skirt != null) == (hero == "quer"), hero + ": grounded skirt correction is scoped to Quer")
	var own_tag := &"DetectiveRig" if hero == "detective" else &"QuerRig"
	var other_tag := &"QuerRig" if hero == "detective" else &"DetectiveRig"
	_check(not cast.get_node(NodePath(String(own_tag))).visible and cast.get_node(NodePath(String(other_tag))).visible, hero + ": only the player's staged duplicate is hidden")
	var donor := (load(Cast.SKINS[hero]) as PackedScene).instantiate()
	var exact := donor.find_child("DetectiveCommon", true, false) as MeshInstance3D
	var live := actor.visual.find_child("DetectiveCommon", true, false) as MeshInstance3D
	_check(live != null and exact != null and live.mesh == exact.mesh, hero + ": correct imported mesh")
	actor.handle_player_key(KEY_F7)
	_check(not actor.allow_actor_cycle and actor.hero_id == hero and live.mesh == exact.mesh, hero + ": debug gallery swap cannot replace the selected lead")
	donor.free()
	_check(root.get_camera_3d() == actor.camera, hero + ": gameplay camera is active")
	var modifier_count := 0
	for part: MeshInstance3D in actor.visual.get_meta("scholar_layers"):
		for s in part.mesh.get_surface_count():
			var m := part.get_surface_override_material(s) as ShaderMaterial
			if m != null and m.get_shader_parameter("panel") == 3:
				var is_common := part.name == &"DetectiveCommon"
				_check((m.get_shader_parameter("stage_lock_shade") == true) == is_common, hero + ": lock modifier scope")
				_check((m.get_shader_parameter("fabric_tint_highlights") == true) != is_common, hero + ": garment modifier scope")
				modifier_count += 1
	_check(modifier_count == 4, hero + ": four pigment panels")
	var active_layers: Array = actor.visual.get_meta("scholar_layers")
	var hem_shader := (active_layers[3] as MeshInstance3D).get_surface_override_material(1) as ShaderMaterial
	_check(hem_shader != null and hem_shader.shader.get_code().contains("trim_trouser_clipping"), hero + ": coat uses shared trouser relief shader")

	var from := actor.global_position.z
	Input.action_press("move_up")
	for _tick in range(70):
		await physics_frame
	Input.action_release("move_up")
	_check(from - actor.global_position.z > 1.0 and actor.is_on_floor(), hero + ": real grounded movement input")
	var original_skeleton: Skeleton3D = actor.visual.get_meta("skeleton")
	actor.handle_player_key(KEY_O)
	_check(actor.outfit == 0 and actor.visual.get_meta("outfit") == 0, hero + ": O equips training outfit")
	actor.handle_player_key(KEY_O)
	_check(actor.outfit == 1 and actor.visual.get_meta("outfit") == 1, hero + ": O equips shirt")
	actor.handle_player_key(KEY_O)
	_check(actor.outfit == 2 and actor.visual.get_meta("outfit") == 2, hero + ": O restores featured outfit")
	_check(actor.visual.get_meta("skeleton") == original_skeleton and root.get_camera_3d() == actor.camera, hero + ": changing outfits preserves character and camera")
	actor.handle_player_key(KEY_C)
	for _tick in range(25):
		await physics_frame
	_check(actor.crouching and actor.is_on_floor(), hero + ": crouch remains grounded")
	if skirt != null:
		_check(skirt.get("blend") >= 0.99, hero + ": grounded skirt lift eases in")
	actor.handle_player_key(KEY_C)
	for _tick in range(25):
		await physics_frame
	_check(not actor.crouching and actor.is_on_floor(), hero + ": stable recovery from crouch")
	if skirt != null:
		_check(skirt.get("blend") <= 0.01, hero + ": skirt lift eases out on standing")
	var animation := actor.visual.get_meta("character_animator") as CharacterAnimator
	for action: StringName in [&"interact", &"pickup"]:
		var triggered := actor.trigger_controller_action(action)
		_check(triggered and animation.current_pose() == action, hero + ": " + str(action) + " uses the real gesture")
		for _tick in range(60):
			await physics_frame
	var talk_started := actor.trigger_controller_action(&"talk")
	_check(talk_started and animation.current_pose() == &"talk", hero + ": talk uses the real loop rather than a prop/quest shortcut")
	actor.trigger_controller_action(&"talk")
	# Godot's dummy renderer can emit a null material during teardown of an
	# imported skinned mesh. Detach these test meshes without affecting gameplay.
	if DisplayServer.get_name() == "headless":
		for part: MeshInstance3D in actor.visual.find_children("*", "MeshInstance3D", true, false):
			part.mesh = null
	preview.queue_free()
	await process_frame
