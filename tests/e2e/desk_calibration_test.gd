extends SceneTree
## Desk calibration room end to end (levels/sandbox/test_desk_calibration/test_desk_calibration.tscn), headless, against the
## storyboard spec v2 (docs/design/desk-calibration-level.md §6, V-01…V-08 where a number can say it):
## manifest audit, true sizes of the desk kit, the shoulder cam constants, tight-hall and wall
## behaviour of the spring arm, the one-camera hand-overs into the desk view and the examine
## view, the story order (read the sheet first, then letter / lantern / watch), the lantern in the
## hand (tucks at walls, one shadowed point light), rule-04 pale flame and the look blends.
##   Godot --headless --path . -s res://tests/e2e/desk_calibration_test.gd

const SCENE := "res://levels/sandbox/test_desk_calibration/test_desk_calibration.tscn"

var failed := 0
var s: Node3D
var lv: DeskCalibrationLevel
var p: ShoulderPlayer3D

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func near(a: float, b: float, eps: float) -> bool:
	return absf(a - b) <= eps

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func groups() -> PackedStringArray:
	lv.runtime.refresh_interactions()
	var out := PackedStringArray()
	for g in lv.runtime.interactions.last_groups():
		out.append(str(g.get("id", "")))
	return out

func run() -> void:
	root.size = Vector2i(1600, 900)
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(0.8)
	lv = s.get_node("Level") as DeskCalibrationLevel
	p = s.get_node("Player") as ShoulderPlayer3D
	check(bool(lv.audit_report.get("ok", false)), "manifest audit passes")
	check(lv.level_capabilities.get("render_look", "") == DeskCalibrationLevel.LOOK_BASELINE, "level declares its own look through the pipeline")
	check(AcademyLookBlender.of(lv) != null, "stage mounted the look blender")

	# ── true sizes ──
	var note := lv.props.note as DeskNote3D
	var letter := lv.props.letter as DeskLetter3D
	var lantern := lv.props.lantern as DeskLantern3D
	var watch := lv.props.watch as PocketWatch3D
	check(note.true_size().is_equal_approx(Vector3(0.170, 0.0008, 0.240)), "note is one leaf 170 × 240 mm")
	check(note.turn_limit_deg == 30.0, "note drag limited to ±30°")
	check(letter.true_size().is_equal_approx(Vector3(0.220, 0.004, 0.110)), "letter is one sheet folded in three to 220 × 110 mm")
	check(note is DeskPaper3D and letter is DeskPaper3D and note.sheets.size() == 1, "both are real paper sheets (bend in the shader)")
	check(near(watch.true_size().x, 0.080, 0.0005), "watch hero-scale Ø 80 mm")
	var chain_len := 0.0
	var links := watch.chain.get_children(true)
	for i in range(1, links.size()):
		chain_len += (links[i] as Node3D).position.distance_to((links[i - 1] as Node3D).position)
	check(near(chain_len, 0.20, 0.02), "watch chain ≈ 20 cm coiled on the desk (%.3f m)" % chain_len)
	check(near(lantern.true_size().y, 0.32, 0.001) and near(lantern.true_size().x, 0.15, 0.001), "lantern 0.32 m tall, foot Ø 0.15 m")
	check(near(s.get_node("DeskStation").global_position.y, 0.77, 0.001), "desk top at 0.77 m")
	var desk_furn := s.get_node("Furniture/Desk")
	check(desk_furn.preset == "walnut_matte" and near(float(desk_furn.params.width), 1.5, 0.001) and near(float(desk_furn.params.depth), 0.8, 0.001), "walnut desk 1.50 × 0.80 m, matte catalog preset")
	var walnut := AcademyFurnitureCatalog.material("walnut_matte")
	check(near(walnut.roughness, 0.65, 0.001) and walnut.metallic == 0.0, "desk walnut roughness 0.65, metallic 0")
	# V-01: nothing of the lantern casts a shadow; it sits on a soft contact decal.
	var lantern_casts := 0
	for g in DeskProp3D._internal_visuals(lantern):
		if g is GeometryInstance3D and (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			lantern_casts += 1
	check(lantern_casts == 0, "V-01 no lantern part casts a shadow")
	check(lantern._contact != null and lantern._contact.visible and watch._contact != null, "lantern and watch sit on contact-shadow decals")
	var fl := lantern.light
	check(fl.light_color.is_equal_approx(Color("ffba66")) and near(fl.light_specular, 0.28, 0.001) and near(fl.shadow_bias, 0.04, 0.001) and near(fl.shadow_normal_bias, 1.8, 0.001) and near(fl.omni_range, 6.5, 0.01), "lantern light #FFBA66, specular 0.28, bias 0.04 / 1.8, range 6.5")
	# V-04: triangle (lantern back-left, letter + sheet front-centre, watch front-right).
	var lp := lantern.position
	var wp := watch.position
	check(lp.x < -0.3 and lp.z < 0.0 and wp.x > 0.3 and wp.z > 0.0 and absf(note.position.x) < 0.1 and note.position.z > 0.0 and letter.position.z > 0.0, "V-04 lantern back-left, paper front-centre, watch front-right")
	check(watch.reading() == "03:38", "watch reads 03:38 at the start")

	# ── explore: shoulder cam ──
	check(p.state == ShoulderPlayer3D.EXPLORE and p.view == ShoulderPlayer3D.VIEW_SHOULDER, "starts behind the shoulder")
	check(near(p.camera.fov, 66.0, 0.01) and near(p.camera.near, 0.03, 0.001), "Explore_OTS vFOV 66°, near 0.03")
	check(near(ShoulderPlayer3D.PIVOT_HEIGHT, 1.54, 0.001) and near(ShoulderPlayer3D.SHOULDER_X, 0.32, 0.001) and near(ShoulderPlayer3D.ARM_LENGTH, 1.35, 0.001), "Explore_OTS pivot 1.54, shoulder 0.32, arm 1.35")
	p.spawn_at(Vector3(3.6, 0, 1.6), 0.0)
	await wait(0.7)
	check(p.tight < 0.05, "study: arm not tightened")
	check(p.arm > 1.15 and p.arm <= ShoulderPlayer3D.ARM_LENGTH, "study: arm near 1.35 m (%.2f)" % p.arm)
	var gs := groups()
	var hud: Dictionary = lv.dual_ui.get_state_snapshot()
	check(hud.cplus_state == "none", "explore: no desk marker beyond 1.6 m (%s)" % hud.cplus_state)
	p.spawn_at(Vector3(2.3, 0, 2.0), 0.0)
	await wait(0.3)
	gs = groups()
	check("desk" in gs and not ("note" in gs), "explore: within 1.6 m only the desk is offered (%s)" % ", ".join(gs))
	# The soft lock is never drawn through the back of the head: with the hero right between the
	# camera and the desk's centre, the anchor slides along the edge to a point in sight.
	p.spawn_at(Vector3(1.82, 0, 2.3), 0.0)
	await wait(0.3)
	var home := lv.desk_interactable.get_parent_node_3d().global_position + lv._desk_anchor_home
	check(lv.hero_occludes(home), "explore: the hero hides the desk's centre from the camera")
	check("desk" in groups() and not lv.hero_occludes(lv.desk_interactable.anchor_world()), "and the soft lock slides along the edge, clear of the head")
	p.spawn_at(Vector3(2.4, 0, 7.4), 0.0)
	await wait(0.9)
	check(p.tight > 0.9, "1.2 m corridor tightens the shoulder cam")
	check(p.arm <= ShoulderPlayer3D.TIGHT_ARM + 0.01, "corridor arm ≤ 1.05 m (%.2f)" % p.arm)
	var cam_x := p.camera.global_position.x
	check(cam_x > 1.8 and cam_x < 3.0, "corridor camera stays between the walls (x %.2f)" % cam_x)
	# Back to a wall: the arm collapses, never through it, and the body dithers out.
	p.spawn_at(Vector3(1.0, 0, 3.75), 0.0)
	await wait(0.8)
	check(p.camera.global_position.z < 4.1, "against the south wall the camera stays inside (z %.2f)" % p.camera.global_position.z)
	check(p.arm < 0.65 and p.snapshot().fade < 1.0, "short arm dithers the body (arm %.2f fade %.2f)" % [p.arm, p.snapshot().fade])
	p.swap_shoulder()
	await wait(0.4)
	check(near(p.snapshot().shoulder, -1.0, 0.01), "Z swaps to the left shoulder in 0.25 s")
	p.swap_shoulder()
	p.toggle_view()
	await wait(0.45)
	check(near(p.camera.fov, ShoulderPlayer3D.FP_FOV, 0.1) and near(p.camera.global_position.y, 1.62, 0.01), "F4: 1P compare at eye 1.62 m, vFOV 68°")
	p.toggle_view()

	# ── desk focus: one camera eases into the 1P desk view ──
	p.spawn_at(Vector3(1.5, 0, 2.2), 0.0)
	await wait(0.3)
	lv._on_level_action("desk_focus", {})
	await wait(0.12)
	check(p.state == ShoulderPlayer3D.TABLE_FOCUS and p.snapshot().blend < 1.0, "desk focus blends (no cut)")
	await wait(0.4)
	var eye: Transform3D = lv.focus_eye.global_transform
	check(p.camera.global_position.distance_to(eye.origin) < 0.01, "desk eye reached in 0.26 s")
	var down := rad_to_deg(asin(-(-p.camera.global_basis.z).y))
	check(near(down, 42.0, 0.5), "Table_Focus_1P looks %.1f° down (42)" % down)
	check(near(p.camera.fov, 50.0, 0.01) and near(p.camera.near, 0.03, 0.001), "Table_Focus_1P vFOV 50°, near 0.03")
	# V-07: every hand-over of the one camera takes 0.20–0.28 s.
	var blends := [ShoulderPlayer3D.FOCUS_IN, ShoulderPlayer3D.FOCUS_OUT, ShoulderPlayer3D.EXAMINE_BLEND, DeskCalibrationLevel.EXAMINE_IN, DeskCalibrationLevel.EXAMINE_OUT, ShoulderPlayer3D.HAND_OVER]
	check(blends.all(func(t): return t >= 0.20 and t <= 0.28), "V-07 every hand-over 0.20–0.28 s")
	check(p.global_position.distance_to(lv.stand_spot.global_position) < 0.02, "body stepped to the desk")
	gs = groups()
	check("note" in gs and not ("letter" in gs) and not ("lantern" in gs) and not ("desk" in gs), "desk view: only the sheet until it is read (%s)" % ", ".join(gs))

	# ── read the note ──
	lv._on_level_action("note_pick", {})
	var flex_max := 0.0
	for i in 30:
		await physics_frame
		flex_max = maxf(flex_max, absf(note.flex))
	check(flex_max > 0.0005 and flex_max <= DeskPaper3D.FLEX_MAX, "the sheet flexes as it is lifted (%.1f mm)" % (flex_max * 1000.0))
	await wait(0.6)
	check(absf(note.flex) < flex_max * 0.6, "and settles once held still (%.1f mm)" % (absf(note.flex) * 1000.0))
	check(p.state == ShoulderPlayer3D.EXAMINE and lv.examined == note, "sheet held up to read")
	var d := note.global_position.distance_to(p.camera.global_position)
	check(near(d, 0.34, 0.01), "sheet held at %.2f m" % d)
	var frac := DeskNote3D.SIZE.y / (2.0 * d * tan(deg_to_rad(p.camera.fov) * 0.5))
	check(frac >= 0.68 and frac <= 0.75, "V-06 sheet fills %.0f %% of the screen height (68–75)" % (frac * 100.0))
	check(DeskNote3D.MARGIN.x >= 0.15 and DeskNote3D.MARGIN.y >= 0.15, "V-06 ≥ 15 % blank border on every side")
	var facing := note.global_basis.y.dot(p.camera.global_basis.z)
	check(facing > 0.98, "sheet faces the eye (%.3f)" % facing)
	var sheet_mi: MeshInstance3D = note.sheets[0]
	check(sheet_mi.layers & DeskProp3D.EXAMINE_LAYER and lv._exam_fill.light_cull_mask == DeskProp3D.EXAMINE_LAYER and not lv._exam_fill.shadow_enabled, "reading fill lights layer 18 only, no shadow")
	check(lv._exam_fill.light_color.is_equal_approx(Color("fff1d6")) and near(lv._exam_fill.light_energy, 0.65, 0.01), "reading fill #FFF1D6 at 0.65")
	check(p.camera.attributes is CameraAttributesPractical and (p.camera.attributes as CameraAttributesPractical).dof_blur_far_enabled, "background softened (DOF) while examining")
	lv._on_examine_turn(Vector2(4000, -4000))
	await wait(0.05)
	var tilt := rad_to_deg(acos(clampf(note.global_basis.y.normalized().dot(p.camera.global_basis.z), -1.0, 1.0)))
	check(tilt <= 43.0 and tilt > 25.0, "drag tilts the sheet but stops at ±30° per axis (%.1f°)" % tilt)
	lv._exam_turn = Vector2.ZERO
	lv._exam_rot = lv._exam_base
	check(lv.overlay.has_page(), "plain-text page ready on F")
	check(not lv._runtime_view().can_show, "HUD hidden while examining")
	await wait(1.0)
	check(lv.note_read, "held ≥ 1.2 s counts as read")
	lv._handle_key(KEY_E)
	await wait(0.1)
	check(lv.examined == note and not note.taken, "E does not pocket the sheet")
	lv._handle_key(KEY_ESCAPE)
	await wait(0.5)
	check(lv.examined == null and note.is_home(), "Esc puts the sheet back exactly")
	check(not (sheet_mi.layers & DeskProp3D.EXAMINE_LAYER), "back on the desk it leaves the fill's layer")
	check(bool(lv.unlocked_flags.get("note_read", false)), "note_read flag set")
	gs = groups()
	check("letter" in gs and "lantern" in gs and "watch" in gs, "letter, lantern, watch now offered (%s)" % ", ".join(gs))

	# ── take the letter ──
	lv._on_level_action("letter_pick", {})
	await wait(0.45)
	lv._handle_key(KEY_E)
	await wait(0.3)
	check(letter.taken and not letter.visible, "letter taken into the pocket")
	check(p.state == ShoulderPlayer3D.TABLE_FOCUS, "back to the desk view after taking")

	# ── take the lantern ──
	var lantern_light_id := lantern.light.get_instance_id()
	lv._on_level_action("lantern_take", {})
	await wait(0.02)
	check(lantern.get_parent() == p.hand and lantern.transform.origin.distance_to(Vector3(0, -0.30, 0)) > 0.05, "lantern re-parented at once, keeping its world pose")
	await wait(0.4)
	check(lantern.taken and lantern.get_parent() == p.hand and p.hand.position.x < 0.0, "lantern hangs in the LEFT hand")
	check(lantern.transform.origin.distance_to(Vector3(0, -0.30, 0)) < 0.002, "eased into the grip (0.22 s)")
	check(lantern.light.get_instance_id() == lantern_light_id and not lantern._contact.visible, "same light, never rebuilt; contact shadow left on the desk")
	check(lantern.lit and lv.shadowed_point_lights() == 1, "one shadowed point light (≤ 3)")
	check(lv.kit_ready and "kit_ready" in lv.beats, "letter + lantern completes the run")

	# ── the watch (optional) ──
	lv._on_level_action("watch_pick", {})
	await wait(0.45)
	var wd := watch.global_position.distance_to(p.camera.global_position)
	check(near(wd, watch.examine_distance, 0.01), "watch held at %.2f m" % wd)
	lv._handle_key(KEY_E)
	await wait(0.4)
	check(watch.taken and watch.visible and watch.get_parent() == p.right_hand, "watch carried open in the right hand")

	# ── stand up ──
	lv._handle_key(KEY_ESCAPE)
	await wait(0.4)
	check(p.state == ShoulderPlayer3D.EXPLORE and near(p.camera.fov, 66.0, 0.05), "Esc stands up behind the shoulder (0.22 s)")
	gs = groups()
	check(not ("note" in gs) and "desk" in gs, "props drop out of the HUD again")

	# ── lantern in the hand ──
	p.spawn_at(Vector3(3.8, 0, 0.42), 0.0)
	await wait(0.6)
	check(p.snapshot().hand_tuck > 0.9, "lantern hand tucks at the wall (%.2f)" % p.snapshot().hand_tuck)
	check(near(p.hand.position.distance_to(ShoulderPlayer3D.HAND_REST), 0.18, 0.02), "drawn 0.18 m in toward the chest")
	var flame: Vector3 = lantern.focus_point()
	check(flame.z > 0.1, "flame stays in the room (z %.2f)" % flame.z)
	lv._handle_key(KEY_F6)
	await wait(0.1)
	check(lantern.pale and lantern.light.light_color.is_equal_approx(DeskLantern3D.PALE), "F6: flame goes pale (rule 04 sample)")
	check(near(lantern.energy(), 1.05, 0.001), "pale flame energy 1.05")
	lv._handle_key(KEY_F6)
	lv._handle_key(KEY_R)
	await wait(0.05)
	check(not lantern.lit and lv.shadowed_point_lights() == 0, "R covers the lantern")
	lv._handle_key(KEY_R)

	# ── looks ──
	var blender := AcademyLookBlender.of(lv)
	lv._handle_key(KEY_F5)
	await wait(0.2)
	check(blender.is_blending(), "F5 blends (0.4 s)")
	await wait(0.35)
	check(blender.target_name == "desk_deco" and near(blender.current.ramp_smoothness, 0.025, 0.001), "Deco look reached")
	lv._handle_key(KEY_F5)
	await wait(0.5)
	lv._handle_key(KEY_F7)
	await wait(0.25)
	check(blender.current.riso_duotone_mix > 0.3 and blender.current.riso_duotone_mix <= 0.62, "Riso pulse peaks ≤ 0.62 duotone")
	await wait(1.4)
	check(blender.target_name == "desk_baseline" and blender.current.riso_duotone_mix < 0.01, "pulse returns to the baseline look")

	print("desk calibration: %s (%d failed)" % ["OK" if failed == 0 else "FAILED", failed])
	quit(1 if failed > 0 else 0)
