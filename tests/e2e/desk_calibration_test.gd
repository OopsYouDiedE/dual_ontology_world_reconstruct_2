extends SceneTree
## Desk calibration room end to end (levels/sandbox/desk_calibration.tscn), headless:
## manifest audit, true sizes of the desk kit, the shoulder cam constants, tight-hall and wall
## behaviour of the spring arm, the one-camera hand-overs into the desk view and the examine
## view, the story order (read the sheet first, then letter / lantern / watch), the lantern in the
## hand (tucks at walls, one shadowed point light), rule-04 pale flame and the look blends.
##   Godot --headless --path . -s res://tests/e2e/desk_calibration_test.gd

const SCENE := "res://levels/sandbox/desk_calibration.tscn"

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
	check(note.true_size().is_equal_approx(Vector3(0.148, 0.0008, 0.210)), "note is one A5 leaf 148 × 210 mm")
	check(letter.true_size().is_equal_approx(Vector3(0.220, 0.004, 0.110)), "letter is one sheet folded in three to 220 × 110 mm")
	check(note is DeskPaper3D and letter is DeskPaper3D and note.sheets.size() == 1, "both are real paper sheets (bend in the shader)")
	check(near(watch.true_size().x, 0.050, 0.0005), "watch case Ø 50 mm")
	check(near(lantern.true_size().y, 0.31, 0.02), "lantern ≈ 0.31 m to the bail")
	check(near(s.get_node("DeskStation").global_position.y, 0.78, 0.001), "desk top at 0.78 m")
	check(watch.reading() == "03:38", "watch reads 03:38 at the start")

	# ── explore: shoulder cam ──
	check(p.state == ShoulderPlayer3D.EXPLORE and p.view == ShoulderPlayer3D.VIEW_SHOULDER, "starts behind the shoulder")
	check(near(p.camera.fov, ShoulderPlayer3D.OTS_FOV, 0.01) and near(p.camera.near, 0.06, 0.001), "shoulder cam vFOV 56°, near 0.06")
	p.spawn_at(Vector3(3.6, 0, 1.6), 0.0)
	await wait(0.7)
	check(p.tight < 0.05, "study: arm not tightened")
	check(p.arm > 1.6 and p.arm <= ShoulderPlayer3D.ARM_LENGTH, "study: arm near 1.85 m (%.2f)" % p.arm)
	var gs := groups()
	var hud: Dictionary = lv.dual_ui.get_state_snapshot()
	check(hud.cplus_state == "none", "explore: no desk marker beyond 1.8 m (%s)" % hud.cplus_state)
	p.spawn_at(Vector3(1.9, 0, 2.2), 0.0)
	await wait(0.3)
	gs = groups()
	check("desk" in gs and not ("note" in gs), "explore: within 1.8 m only the desk is offered (%s)" % ", ".join(gs))
	p.spawn_at(Vector3(2.4, 0, 7.4), 0.0)
	await wait(0.9)
	check(p.tight > 0.9, "1.2 m corridor tightens the shoulder cam")
	check(p.arm <= ShoulderPlayer3D.TIGHT_ARM + 0.01, "corridor arm ≤ 1.35 m (%.2f)" % p.arm)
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
	check(p.camera.global_position.distance_to(eye.origin) < 0.01, "desk eye reached in 0.28 s")
	var down := rad_to_deg(asin(-(-p.camera.global_basis.z).y))
	check(down >= 38.0 and down <= 45.0, "desk view looks %.1f° down (38–45)" % down)
	check(near(p.camera.fov, 48.0, 0.01) and near(p.camera.near, 0.03, 0.001), "desk view vFOV 48°, near 0.03")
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
	check(near(d, note.examine_distance, 0.01), "sheet held at %.2f m" % d)
	var facing := note.global_basis.y.dot(p.camera.global_basis.z)
	check(facing > 0.98, "sheet faces the eye (%.3f)" % facing)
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
	lv._on_level_action("lantern_take", {})
	await wait(0.5)
	check(lantern.taken and lantern.get_parent() == p.hand, "lantern hangs in the right hand")
	check(lantern.lit and lv.shadowed_point_lights() == 1, "one shadowed point light (≤ 3)")
	check(lv.kit_ready and "kit_ready" in lv.beats, "letter + lantern completes the run")

	# ── the watch (optional) ──
	lv._on_level_action("watch_pick", {})
	await wait(0.45)
	var wd := watch.global_position.distance_to(p.camera.global_position)
	check(near(wd, watch.examine_distance, 0.01), "watch held at %.2f m" % wd)
	lv._handle_key(KEY_E)
	await wait(0.3)
	check(watch.taken, "watch taken")

	# ── stand up ──
	lv._handle_key(KEY_ESCAPE)
	await wait(0.4)
	check(p.state == ShoulderPlayer3D.EXPLORE and near(p.camera.fov, 56.0, 0.05), "Esc stands up behind the shoulder (0.22 s)")
	gs = groups()
	check(not ("note" in gs) and "desk" in gs, "props drop out of the HUD again")

	# ── lantern in the hand ──
	p.spawn_at(Vector3(3.8, 0, 0.42), 0.0)
	await wait(0.6)
	check(p.snapshot().hand_tuck > 0.3, "lantern hand tucks at the wall (%.2f)" % p.snapshot().hand_tuck)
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
