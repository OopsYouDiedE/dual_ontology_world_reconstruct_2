extends SceneTree
## Automated Whitebox Stair Unification + Player Kinematics + Scene Integrity Audit.
## Run: Godot --headless --path . -s res://tools/audit/kinematics_and_stair_audit.gd

const LEVELS := [
	{"id": "1-1", "path": "res://levels/whitebox/1-1/1-1.tscn"},
	{"id": "1-2", "path": "res://levels/whitebox/1-2/1-2.tscn"},
	{"id": "1-3", "path": "res://levels/whitebox/1-3/1-3.tscn"},
]

const PIECED_PATTERNS := [
	"Step_", "StepRiser", "StepTread", "DescStep_", "AscStep_",
	"Nose_0", "Nose_1", "PerimE_Desc1_0", "PerimE_Desc2_0",
	"PerimW_Asc1_0", "PerimW_Asc2_0", "Crown_Asc_0", "Crown_Desc_0"
]

func _init() -> void:
	var out_dir := ProjectSettings.globalize_path("res://.runtime/level_audit")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var report := {
		"player_kinematics": {},
		"levels": {},
		"all_stairs_unified": true,
	}

	var first_kinematics_done := false
	for cfg in LEVELS:
		var lid: String = cfg["id"]
		var packed := load(cfg["path"]) as PackedScene
		if packed == null:
			report["levels"][lid] = {"error": "failed_to_load"}
			continue
		var inst := packed.instantiate()
		root.add_child(inst)

		if not first_kinematics_done:
			var player := inst.find_child("Player", true, false)
			if player != null:
				report["player_kinematics"] = {
					"walk_speed": _get_prop(player, "walk_speed", 1.8),
					"sprint_speed": _get_prop(player, "sprint_speed", 3.2),
					"crouch_speed": _get_prop(player, "crouch_speed", 1.2),
					"jump_velocity": _get_prop(player, "jump_velocity", 4.5),
					"stair_step_max_deg": 35.0,
				}
				first_kinematics_done = true

		var stats := {
			"total_nodes": 0,
			"mesh_instances": 0,
			"unified_stair_meshes": 0,
			"ramp_colliders": 0,
			"pieced_stair_nodes": [],
			"interactable_count": 0,
			"interactable_ids": [],
		}
		_walk_tree(inst, stats)
		if (stats["pieced_stair_nodes"] as Array).size() > 0:
			report["all_stairs_unified"] = false
		report["levels"][lid] = stats

		inst.queue_free()

	var json_path := out_dir.path_join("kinematics_and_stair_audit.json")
	var f := FileAccess.open(json_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "\t"))
	f.close()

	print("KINEMATICS_STAIR_AUDIT_OK all_stairs_unified=%s" % str(report["all_stairs_unified"]))
	for lid in report["levels"]:
		var st: Dictionary = report["levels"][lid]
		print("  [%s] nodes=%d meshes=%d unified_stairs=%d ramp_cols=%d pieced=%d interactables=%d" % [
			lid,
			int(st.get("total_nodes", 0)),
			int(st.get("mesh_instances", 0)),
			int(st.get("unified_stair_meshes", 0)),
			int(st.get("ramp_colliders", 0)),
			(st.get("pieced_stair_nodes", []) as Array).size(),
			int(st.get("interactable_count", 0)),
		])
	quit(0 if bool(report["all_stairs_unified"]) else 1)


func _get_prop(obj: Object, prop: String, fallback: float) -> float:
	var v = obj.get(prop)
	return float(v) if v != null else fallback


func _walk_tree(n: Node, stats: Dictionary) -> void:
	stats["total_nodes"] = int(stats["total_nodes"]) + 1
	var nm := n.name
	if n is MeshInstance3D:
		stats["mesh_instances"] = int(stats["mesh_instances"]) + 1
		if nm.ends_with("Stair_Mesh") or nm == "HalfStairFlightMesh":
			stats["unified_stair_meshes"] = int(stats["unified_stair_meshes"]) + 1
	if n is StaticBody3D and ("RampCol" in nm or "AscRamp" in nm or "DescRamp" in nm):
		stats["ramp_colliders"] = int(stats["ramp_colliders"]) + 1
	for pat in PIECED_PATTERNS:
		if pat in nm:
			(stats["pieced_stair_nodes"] as Array).append(nm)
			break
	if n.get("interactable_id") != null:
		stats["interactable_count"] = int(stats["interactable_count"]) + 1
		var iid := String(n.get("interactable_id"))
		if iid != "" and not (stats["interactable_ids"] as Array).has(iid):
			(stats["interactable_ids"] as Array).append(iid)
	for c in n.get_children():
		_walk_tree(c, stats)
