extends SceneTree
## Regression test for the unified r18n, UI, FeelProfile, AcademyRenderProfile,
## Hale's orders in the shared interaction HUD (Q call, mouse wheel, E), and south-catwalk oil grace window.

const R18n = preload("res://framework/ui/R18n.gd")
const Feel = preload("res://framework/level/FeelProfile.gd")
const RenderProfile = preload("res://framework/rendering/AcademyRenderProfile.gd")

var fails := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok:
		print("  ok  " + what)
	else:
		push_error("FAIL " + what)
		fails += 1

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e

func run() -> void:
	R18n.set_locale("zh")
	var level = preload("res://levels/expedition_01/Sortie.tscn").instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
		await process_frame

	# 1. r18n live bilingual switching (ZH <-> EN via F8)
	check(R18n.locale() == "zh", "explicit Chinese locale is respected")
	check("灯油" in level.polish.oil_label.text, "oil label renders in zh")
	level._input(_key(KEY_F8))
	await process_frame
	check(R18n.locale() == "en", "F8 switches locale to en")
	check("Lamp Oil" in level.polish.oil_label.text, "oil label updates live to en")
	check(level.polish.lang_badge.text == "[F8] EN", "lang badge reflects en")
	check("Contract" in level.contracts.region_card("trial").rule, "region card switches to en")
	check("Caisson Watch Log" in level.contracts.manual_pages(false)[0], "manual switches to en")
	level._input(_key(KEY_F8))
	await process_frame
	check(R18n.locale() == "zh", "F8 toggles back to zh")

	# 2. Gameplay rule HUD is promoted out of F3 debug_layer
	check(level.polish.plate_line.get_parent() != level.polish.debug_layer, "plate_line is on live HUD canvas")
	check(level.polish.bead_row.get_parent() != level.polish.debug_layer, "bead_row is on live HUD canvas")
	check(level.polish.card_holder.get_parent() != level.polish.debug_layer, "region card is on live HUD canvas")
	level.polish.fail_card("测试", "契约A 第一码")
	await process_frame
	check(level.polish.fail_body.visible, "fail rule clause is visible without F3 debug")

	# 3. Hale's orders: one TeammateInteractable group in the shared HUD. Q calls him up, the
	#    mouse wheel cycles his orders, E runs the selected one through the level's provider.
	level.dual_ui.set_mode(0)
	level.walker.rotate_y(PI)  # look away: only Q may select him
	level.set_physics_process(false)
	level.runtime.refresh_interactions()
	var away: Dictionary = level.dual_ui.get_state_snapshot()
	check(not (away.cplus_focus_group == "hale" and away.cplus_state == "selected"), "Hale is not selected while you look away (%s)" % str(away))
	level._input(_key(KEY_Q))
	var snap: Dictionary = level.dual_ui.get_state_snapshot()
	check(level.hale_ix.summoned() and snap.cplus_focus_group == "hale" and snap.cplus_state == "selected", "Q calls Hale's order group up in the shared HUD (%s)" % str(snap))
	var hs: Array = []
	for g in level.runtime.interactions.last_groups():
		if str(g.id) == "hale":
			hs = g.hotspots
	check(hs.size() >= 2 and bool(level.runtime.interactions.last_groups().any(func(g): return str(g.id) == "hale" and g.get("teammate", false))), "Hale's group is a teammate group with several orders (%d)" % hs.size())
	var before: int = snap.cplus_index
	var scroll := InputEventMouseButton.new()
	scroll.button_index = MOUSE_BUTTON_WHEEL_DOWN
	scroll.pressed = true
	level._input(scroll)
	var after: int = level.dual_ui.get_state_snapshot().cplus_index
	check(hs.size() > 0 and after == posmod(before + 1, hs.size()), "one scroll step moves Hale's order selection once")
	var picked := [""]
	level.audit_action.connect(func(kind, value) -> void:
		if kind == "order": picked[0] = str(value))
	level._input(_key(KEY_E))
	check(hs.size() > after and picked[0] == str(hs[after].get("order_id", "")), "E runs the selected order through the provider (%s)" % picked[0])
	level.set_physics_process(true)

	# 4. Unified FeelProfile stride & lantern inertia
	check(is_equal_approx(Feel.stride_for_stance(Feel.ST_QUIET), 0.68), "quiet stride is 0.68 m")
	check(is_equal_approx(Feel.stride_for_stance(Feel.ST_WALK), 0.92), "walk stride is 0.92 m")
	check(is_equal_approx(Feel.stride_for_stance(Feel.ST_RUN), 1.24), "run stride is 1.24 m")
	level.walker.rotate_y(0.35)
	level.update_lantern(0.05)
	check(level._lamp_sway.length() > 0.001, "lantern develops spring inertia sway on yaw turn")

	# 5. Blue Prince HallFinish shader materials & regional atmosphere grading
	var brass: ShaderMaterial = level.kit.mat("brass")
	var glass: StandardMaterial3D = level.kit.mat("glass")
	var felt: ShaderMaterial = level.kit.mat("felt_dark")
	var door_g: ShaderMaterial = level.kit.mat("door_green")
	check(float(brass.get_shader_parameter("surface_roughness")) < 0.35, "brass HallFinish roughness applied")
	check(glass.roughness < 0.15 and glass.rim_enabled, "glass PBR preset applied")
	check(float(felt.get_shader_parameter("surface_roughness")) > 0.95, "felt_dark HallFinish roughness applied")
	check(float(door_g.get_shader_parameter("wood")) > 0.5, "door_green HallFinish wood grain applied")
	var a_arc := RenderProfile.atmosphere_for("arcade", 0.0)
	var a_shaft := RenderProfile.atmosphere_for("shaft", 0.0)
	check(a_shaft.fog_density > a_arc.fog_density and a_shaft.fog_color != a_arc.fog_color, "regional atmosphere differentiates shaft from arcade")

	# 6. South catwalk oil-out grace buffer (no instant hard death on 1 tick)
	level.released = true
	level.oil = 0.0
	level.walker.position = Vector3(61.0, 0.05, 23.2) # on south catwalk (radial.y > 2.65, len ~13.1)
	level.retry = 0.0
	level.rules(0.05)
	check(level.retry <= 0.0 and level.catwalk_oil_grace > 0.0 and not level.lamp_on, "south catwalk oil-out grants grace window instead of instant fail")

	print("PASS: unified r18n, UI, Hale HUD orders, FeelProfile, PBR/atmosphere, catwalk grace (%d failed)" % fails)
	level.queue_free()
	for frame in 12:
		await process_frame
	quit(0 if fails == 0 else 1)
