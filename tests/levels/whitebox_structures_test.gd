extends SceneTree
## End-to-end structural & AcademyLevelBase pipeline verification for:
##   - res://levels/leyndell/leyndell.tscn (10 zones, 14 Graces, 11 Portals, 9 Shortcuts)
##   - res://levels/stormveil/stormveil.tscn (10 zones, 10 Graces, 19 Portals, 6 Shortcuts)

var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _verify_level(scene_path: String, exp_graces: int, exp_portals: int, exp_shortcuts: int) -> void:
	var packed := load(scene_path) as PackedScene
	check(packed != null, "Loaded level scene %s" % scene_path)
	if packed == null:
		return

	var lvl: Node3D = packed.instantiate()
	check(lvl.get_script() != null, "%s root node has valid script attached" % scene_path.get_file())
	if lvl.get_script() == null:
		return
	get_root().add_child(lvl)
	await _frames(4)

	check(bool(lvl.audit_report.get("ok", false)), "%s passes AcademyLevelAudit" % scene_path.get_file())
	check(is_instance_valid(lvl.runtime) and is_instance_valid(lvl.dual_ui) and is_instance_valid(lvl.dialogue_presenter),
		"%s auto-mounts AcademyLevelRuntime + DualModeInteractionHud + UnifiedDialoguePresenter" % scene_path.get_file())

	var loader: Node3D = lvl.loader
	check(loader != null and loader.loaded_piece_count > 1000 and loader.loaded_mesh_count > 1000,
		"%s loaded %d ArchBuilder StructurePiece3D pieces / %d meshes (%d solid colliders, %d passable fog/grace)" % [
			scene_path.get_file(),
			loader.loaded_piece_count if loader else 0,
			loader.loaded_mesh_count if loader else 0,
			loader.loaded_collider_count if loader else 0,
			loader.fog_passable_count if loader else 0,
		])
	var struct_roots := 0
	var piece_plan_ok := 0
	var piece_checked := 0
	if loader != null and is_instance_valid(loader.zones_root):
		for ch in loader.zones_root.get_children():
			if ch is LevelStructure3D:
				struct_roots += 1
				if ch.floors().size() > 0 or ch.walls().size() > 0:
					for p in ch.find_children("*", "", true, false):
						if p is StructurePiece3D:
							piece_checked += 1
							var outline: PackedVector2Array = p.plan_outline()
							var handles: Array = p.plan_handles()
							var kind: String = p.plan_kind()
							if outline.size() >= 3 and not kind.is_empty() and (handles is Array):
								piece_plan_ok += 1
	check(struct_roots == 10, "%s mounts 10 editable LevelStructure3D zone roots (got %d)" % [scene_path.get_file(), struct_roots])
	check(piece_checked > 1000 and piece_plan_ok == piece_checked,
		"%s all %d StructurePiece3D nodes expose valid ArchBuilder 2D plan geometry (%d/%d)" % [
			scene_path.get_file(), piece_checked, piece_plan_ok, piece_checked
		])
	check(loader.fog_passable_count > 0, "%s keeps fog/grace meshes non-solid (%d)" % [scene_path.get_file(), loader.fog_passable_count])
	check(loader.graces.size() == exp_graces, "%s grace count == %d (got %d)" % [scene_path.get_file(), exp_graces, loader.graces.size()])
	check(loader.portals.size() == exp_portals, "%s portal count == %d (got %d)" % [scene_path.get_file(), exp_portals, loader.portals.size()])

	var space := lvl.get_world_3d().direct_space_state
	var player_ex := [lvl.player.get_rid()] if is_instance_valid(lvl.player) else []

	# 1. Grace grounding + headroom check
	var grace_ok := 0
	for g in loader.graces:
		var p: Vector3 = g["pos"]
		var q_dn := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -1.5, 0))
		q_dn.exclude = player_ex
		var hit := space.intersect_ray(q_dn)
		var q_up := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.35, 0), p + Vector3(0, 2.0, 0))
		q_up.exclude = player_ex
		var head := space.intersect_ray(q_up)
		if not hit.is_empty() and absf(hit.position.y - p.y) <= 0.15 and head.is_empty():
			grace_ok += 1
		else:
			print("  [GRACE FAIL] %s @ %s -> hit=%s head=%s" % [g["id"], str(p), str(hit.get("position", "NONE")), str(head.get("position", "CLEAR"))])
	check(grace_ok == exp_graces, "%s all %d Graces grounded with clear headroom (%d/%d)" % [scene_path.get_file(), exp_graces, grace_ok, exp_graces])

	# 2. Portal grounding in BOTH adjoining zones + clear doorway headroom
	var portal_ok := 0
	for pt in loader.portals:
		var p: Vector3 = pt["pos"]
		var between: Array = pt["between"]
		var ex := player_ex.duplicate()
		var seen_zones := {}
		for _t in range(10):
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 2.2, 0), p + Vector3(0, -2.5, 0))
			q.exclude = ex
			var h := space.intersect_ray(q)
			if h.is_empty():
				break
			ex.append(h.collider.get_rid())
			var zid := str(h.collider.get_meta(&"zone_id", ""))
			if absf(h.position.y - p.y) <= 0.35 and not seen_zones.has(zid):
				seen_zones[zid] = h.position.y
		var q_ph := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.35, 0), p + Vector3(0, 2.1, 0))
		q_ph.exclude = player_ex
		var head := space.intersect_ray(q_ph)
		var both := true
		for bz in between:
			if not seen_zones.has(str(bz)):
				both = false
		if both and head.is_empty():
			portal_ok += 1
		else:
			print("  [PORTAL FAIL] %s between=%s seen=%s head=%s" % [pt["id"], str(between), str(seen_zones), str(head.get("position", "CLEAR"))])
	check(portal_ok == exp_portals, "%s all %d Portals flush in both zones & unobstructed (%d/%d)" % [scene_path.get_file(), exp_portals, portal_ok, exp_portals])

	# 3. Shortcut endpoints grounding & headroom check
	var cfg: Dictionary = lvl._whitebox_config()
	var scs: Array = cfg.get("shortcuts", [])
	check(scs.size() == exp_shortcuts, "%s shortcut count == %d (got %d)" % [scene_path.get_file(), exp_shortcuts, scs.size()])
	var sc_ok := 0
	for sc in scs:
		var ok_both := true
		for k in ["a", "b"]:
			var p: Vector3 = sc[k]
			var q_sd := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -1.8, 0))
			q_sd.exclude = player_ex
			var h := space.intersect_ray(q_sd)
			var q_su := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.4, 0), p + Vector3(0, 2.0, 0))
			q_su.exclude = player_ex
			var head := space.intersect_ray(q_su)
			if h.is_empty() or absf(h.position.y - p.y) > 0.65 or not head.is_empty():
				ok_both = false
				print("  [SHORTCUT FAIL] %s.%s @ %s -> floor=%s head=%s" % [sc["id"], k, str(p), str(h.get("position", "NONE")), str(head.get("position", "CLEAR"))])
		if ok_both:
			sc_ok += 1
	check(sc_ok == exp_shortcuts, "%s all %d Shortcut endpoints grounded & clear (%d/%d)" % [scene_path.get_file(), exp_shortcuts, sc_ok, exp_shortcuts])

	lvl.queue_free()
	await _frames(2)

func _run() -> void:
	await _verify_level("res://levels/leyndell/leyndell.tscn", 14, 11, 9)
	await _verify_level("res://levels/stormveil/stormveil.tscn", 10, 19, 6)
	print("WHITEBOX_STRUCTURES_SUMMARY failed=%d" % failed)
	quit(0 if failed == 0 else 1)
