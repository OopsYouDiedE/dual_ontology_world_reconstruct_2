extends SceneTree
## Actual prologue scene checks for each rig, not a substitute for rendered inspection.
const LEVEL := preload("res://levels/prologue_imperial_tower/PrologueImperialTower.tscn")
const SHADER := preload("res://framework/rendering/actors/Detective.gdshader")
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func _run() -> void:
	var level := LEVEL.instantiate()
	root.add_child(level)
	await process_frame
	for hero in ["DetectiveRig", "QuerRig"]:
		var actor := level.get_node_or_null("Characters/" + hero) as Node3D
		check(actor != null, hero + ": loaded")
		if actor == null:
			continue
		var skeleton := actor.find_children("*", "Skeleton3D", true, false)
		check(skeleton.size() == 1, hero + ": keeps the imported skeleton")
		for key in [&"DetectiveCommon", &"DetectiveTraining", &"DetectiveShirt", &"DetectiveCoat"]:
			var part := actor.find_child(key, true, false) as MeshInstance3D
			check(part != null and part.skin != null and part.mesh != null, "%s: valid %s" % [hero, key])
			if part == null or part.mesh == null:
				continue
			check(part.is_visible_in_tree() == (key in [&"DetectiveCommon", &"DetectiveCoat"]), "%s: visibility of %s" % [hero, key])
			for i in part.mesh.get_surface_count():
				if part.mesh.surface_get_material(i) is StandardMaterial3D:
					var finish := part.get_surface_override_material(i) as ShaderMaterial
					check(finish != null and finish.shader == SHADER, "%s: cast finish of %s surface %d" % [hero, key, i])
					if finish != null:
						var should_tint: bool = key != &"DetectiveCommon" and finish.get_shader_parameter("panel") == 3
						check((finish.get_shader_parameter("fabric_tint_highlights") == true) == should_tint, "%s: fabric tint scope on %s surface %d" % [hero, key, i])
						var is_lock_panel: bool = key == &"DetectiveCommon" and finish.get_shader_parameter("panel") == 3
						check((finish.get_shader_parameter("stage_lock_shade") == true) == is_lock_panel, "%s: lock shader scope on %s surface %d" % [hero, key, i])
					var stock_name: String = part.mesh.surface_get_material(i).resource_name
					var is_skin_detail: bool = stock_name.begins_with("DetectiveDetail")
					var balance: Variant = finish.get_shader_parameter("stage_skin_blend")
					check((balance != null and balance > 0.0) == is_skin_detail, "%s: skin palette scope on %s surface %d" % [hero,key,i])
	print("Prologue cast visual state: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
