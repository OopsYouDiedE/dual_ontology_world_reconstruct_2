extends SceneTree
## The demo gallery (world/building/gallery/): four halls — level building,
## renderers, unified UI, commanding teammates — all run through the unified level pipeline.
## Checks: numbered plaques with visitor stops; every demo reaches its target and changes it
## (cycle values, presets, sweeps, explode, area gating with restore); recipe windows cut
## their wall openings; window pieces follow the hour; every sample kind builds; the trigger
## exhibit; the UI hall's interactables, unlock flag and demo "E" route; Hale's orders
## (follow, go there, operate with a ≥3 s wind-up, the stoppable mistake); help texts.
##   Godot --headless --path . -s res://tests/world/structure_gallery_test.gd

const GALLERY := "res://world/building/gallery/StructureGallery.tscn"
const Help := preload("res://addons/archbuilder/piece_help.gd")
const Demo := preload("res://world/building/gallery/GalleryDemo3D.gd")
const Sample := preload("res://world/building/gallery/GallerySample3D.gd")
const Layout := preload("res://world/building/gallery/GalleryLayout.gd")
const Note := preload("res://world/structure/LevelNote3D.gd")
const Station := preload("res://world/structure/LevelStation3D.gd")
const PlanView := preload("res://addons/archbuilder/plan_view.gd")

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

static func same(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	if a is Color and b is Color:
		return (a as Color).is_equal_approx(b)
	return str(a) == str(b)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	var g: Node3D = (load(GALLERY) as PackedScene).instantiate()
	root.add_child(g)
	await frames(3)
	check(g is LevelStructure3D, "the gallery is an editable LevelStructure3D scene")
	var level: Node = g.get_node("Level")
	_level_ref = level
	var visitor: CharacterBody3D = g.get_node("Visitor")
	check(level is AcademyLevelBase and level.audit_report.get("ok", false), "it runs as an AcademyLevelBase level whose manifest passes the audit (%s)" % str(level.audit_report.get("errors", [])))
	check(level.runtime != null and level.dual_ui != null and level.dialogue_presenter != null and level.runtime.has_method("call_teammate"), "unified runtime: HUD, captions and teammate call installed")
	var env: Environment = g.get_node("Level/WorldEnvironment").environment
	const Stage := preload("res://framework/rendering/AcademyStage.gd")
	if Stage.is_render_lite():
		check(env.tonemap_mode == Environment.TONE_MAPPER_FILMIC and not env.sdfgi_enabled, "the stage environment comes from bootstrap_viewport (render-lite)")
	else:
		check(env.sdfgi_enabled and env.glow_enabled, "the stage environment comes from bootstrap_viewport")
	var forward_plus := RenderingServer.get_current_rendering_method() == &"forward_plus"

	# ── plaques ────────────────────────────────────────────────────────────────
	var plaques: Array = get_nodes_in_group(&"gallery_plaque")
	var numbers: Array = plaques.map(func(p): return str(p.number))
	var expected := ["0", "1", "2", "3", "4"]
	for spec in [[1, 11], [2, 10], [3, 6], [4, 6]]:
		for i in spec[1]:
			expected.append("%d.%d" % [spec[0], i + 1])
	numbers.sort()
	expected.sort()
	check(numbers == expected, "%d plaques: intro, 4 hall entrances, 11 + 10 + 6 + 6 exhibits" % expected.size())
	check(plaques.all(func(p): return p.has_meta(&"view_from") and p.has_meta(&"view_to") and p.body.length() > 40), "every plaque has text and a visitor stop")
	var p13 := plaques.filter(func(p): return p.number == "1.3")[0] as Node3D
	var face: MeshInstance3D = p13.find_child("Face", true, false)
	var board: MeshInstance3D = p13.find_child("Board", true, false)
	check((face.global_position - board.global_position).dot(face.global_transform.basis.z) > 0.015, "the paper sits in front of the board along its normal")
	visitor.go_to(10)
	check(visitor.nearest_plaque() != null and visitor.nearest_plaque().number == "1.11", "] / [ order is numeric: the 11th stop is 1.11 (%s)" % (visitor.nearest_plaque().number if visitor.nearest_plaque() else "none"))
	visitor.go_to_hall(2)
	check(visitor.global_position.z > Layout.hall_z(2) and visitor.global_position.z < Layout.hall_z(3), "PgDn / PgUp jump between halls")

	# ── demos ──────────────────────────────────────────────────────────────────
	var demos: Array = g.find_children("*", "", true, false).filter(func(n): return n.get_script() == Demo)
	var stage_only := ["Demo_Ink", "Demo_Essence"]
	var reachable := demos.filter(func(d): return d.node() != null)
	var missing := demos.filter(func(d): return d.node() == null).map(func(d): return str(d.name))
	check(missing.all(func(n): return n in stage_only and not forward_plus), "every demo reaches its target (missing: %s)" % str(missing))
	check(demos.size() >= 25, "%d live demos across the four halls" % demos.size())
	var cycles := 0
	for d in reachable.filter(func(d): return d.mode == Demo.Mode.CYCLE and d.call_method == ""):
		var ok := true
		for i in d.values.size():
			d.index = i
			d._apply()
			var v = d.values[i]
			if d.property != "":
				ok = ok and same(Demo._read(d.node(), d.property), v)
			else:
				for path in v:
					ok = ok and same(Demo._read(d.node(), path), v[path])
		check(ok, "%s applies all %d values" % [d.name, d.values.size()])
		cycles += 1
	check(cycles >= 20, "%d demos cycle a parameter or preset" % cycles)
	var sweep: Node = g.get_node("Demos/Demo_PortalHeight")
	sweep._clock = sweep.period
	sweep._apply()
	var portal: Node = g.get_node("Structure/Portal")
	check(is_equal_approx(portal.get_node("Left").height, sweep.sweep_to) and is_equal_approx(portal.get_node("Top").spring_height, sweep.sweep_to), "the sweep drives the assembly parameter, which drives its members")
	var explode: Node = g.get_node("Demos/Demo_ColumnExplode")
	var column: Node3D = explode.node()
	var parts: Array = column.get_children().filter(func(c): return c is MeshInstance3D)
	explode.paused = true
	explode._explode(0.0)
	var before: Array = parts.map(func(p): return p.position)
	explode._explode(1.0)
	var moved := 0
	for i in parts.size():
		if not parts[i].position.is_equal_approx(before[i]):
			moved += 1
	check(moved >= 2, "explode view pulls the column's parts apart (%d moved)" % moved)
	explode._explode(0.0)
	check(parts.all(func(p): return p.position.is_equal_approx(before[parts.find(p)])), "and puts them back")

	# ── area-gated whole-screen demos ─────────────────────────────────────────
	var stage: Node = g.get_node("Demos/Demo_Stage")
	stage.index = 0
	env.sdfgi_enabled = true
	visitor.look_from(Vector3(-6, 0, 10.5), Vector3(0, 1, 10.5))
	await frames(2)
	check(not stage.active, "whole-screen demos wait until the visitor stands in front of them")
	visitor.look_from(Vector3(5, 0, Layout.hall_z(1) + 12.0), stage.global_position + Vector3(0, 1, 0))
	await frames(2)
	check(stage.active, "standing in the bay facing it starts the stage demo")
	stage.step()
	check(not env.sdfgi_enabled, "E steps it: SDFGI switched off")
	visitor.look_from(Vector3(-6, 0, 10.5), Vector3(0, 1, 10.5))
	await frames(2)
	check(not stage.active and env.sdfgi_enabled, "walking away restores the stage")
	var atmos: Node = g.get_node("Demos/Demo_Atmosphere")
	check(atmos.values.size() == 5 and atmos.values.all(func(v): return v.has("environment:fog_density")), "regional atmosphere presets come from atmosphere_for")

	# ── windows ────────────────────────────────────────────────────────────────
	var recipe_wall: Node = g.get_node("Walls/Wall_RecipeWindows")
	var cut: Array = recipe_wall.detect_child_openings()
	check(cut.size() == 2 and cut.all(func(o): return o.profile.size() >= 8), "arched and round recipe windows cut shaped openings in their wall (%d)" % cut.size())
	check(g.get_node("Windows/Window_LancetPair").get_node_or_null("Generated") != null and g.get_node("Windows/Window_Rose").get_node_or_null("Generated") != null, "the chapter-1 lancet pair and rose window linings build")
	var bay: Node = g.get_node("Windows/TimeOfDay/LancetBay")
	var time_demo: Node = g.get_node("Demos/Demo_TimeOfDay")
	check(time_demo._targets().size() == 2, "the time demo reaches both window pieces (broadcast apply_hour)")
	time_demo._put(4.0)
	var night: float = bay._window_lights[0].light.light_energy if not bay._window_lights.is_empty() else -1.0
	time_demo._put(12.0)
	var noon: float = bay._window_lights[0].light.light_energy if not bay._window_lights.is_empty() else -1.0
	check(noon > night + 1.0, "only window pieces bring time light: noon %.2f vs 4 am %.2f" % [noon, night])

	# ── samples ────────────────────────────────────────────────────────────────
	var kinds_built := {}
	for s in g.find_children("*", "", true, false).filter(func(n): return n.get_script() == Sample):
		for v in s.variants().size():
			s.variant = v
			s.rebuild()
			if s.get_child_count() > 1:
				kinds_built[s.kind] = true
		s.variant = 0
	check(kinds_built.size() == Sample.Kind.size(), "every sample kind builds every variant (%d / %d kinds)" % [kinds_built.size(), Sample.Kind.size()])
	var character: Node = g.get_node("Samples/Character")
	character.variant = 0
	character.rebuild()
	check(character.get_node("Figure").get_meta("hero", "") == "hale", "character samples load through ProductionCast.attach_hero")

	# ── trigger exhibit (1.9) ─────────────────────────────────────────────────
	var gate: Node = g.get_node("Movers/Gate")
	var enter: Node = g.get_node("Triggers/Trigger_Enter")
	var leave: Node = g.get_node("Triggers/Trigger_Leave")
	var dummy := Node3D.new()
	dummy.add_to_group(&"player")
	enter._on_body(dummy, true)
	await create_timer(1.6).timeout
	check(gate.is_open and is_equal_approx(g.get_node("Structure/GateLamp").light_energy, 4.0), "walking into the zone opens the gate and lights the lamp")
	leave._on_body(dummy, false)
	await create_timer(1.6).timeout
	check(not gate.is_open, "leaving the zone closes it again")
	dummy.free()

	# ── hall 3: unified UI ─────────────────────────────────────────────────────
	var director: AcademyInteractionDirector = level.runtime.interactions
	var ids: Array = director.collect().map(func(gr): return str(gr.id))
	check(["ui_states", "ui_modes", "ui_multi", "ui_voice", "ui_lever", "ui_blueprint"].all(func(i): return i in ids), "the UI hall's interactables publish through the director")
	check(ids.any(func(i): return str(i).begins_with("demo_")), "every demo is an interactable for the same HUD")
	check(not ("ui_chest_open" in ids), "the chest's Open waits for its unlock flag")
	level._on_level_action("ui_pull_lever", {})
	ids = director.collect().map(func(gr): return str(gr.id))
	check("ui_chest_open" in ids and g.get_node("Samples/UI_Lever").variant == 1, "pulling the lever sets the flag: the chest can be opened")
	var multi: Array = director.collect().filter(func(gr): return gr.id == "ui_multi")
	check(not multi.is_empty() and multi[0].hotspots.size() == 4, "one object, four actions")
	var bars: Node = g.get_node("Demos/Demo_Bays")
	var it: Node = bars.find_child("Interactable", true, false)
	var was: int = bars.index
	level._on_level_action("gallery_demo_step", {"node": it})
	check(bars.index == was + 1, "E on a demo goes through the unified HUD route to step()")
	var mode_before: String = level.runtime.interaction_snapshot().get("mode", "")
	level._on_level_action("ui_toggle_mode", {})
	check(level.runtime.interaction_snapshot().get("mode", "") != mode_before, "the style cabinet switches C+ / Detroit like V")
	level._on_level_action("ui_toggle_mode", {})
	level._on_level_action("ui_voice", {})
	level.play_dialogue("gal_hale_line")
	check(level.dialogue_presenter.has_active_caption(), "voice desk lines play as bottom captions")
	level._on_level_action("ui_blueprint", {})
	check(level._inspector_visible, "the board toggles the F2 blueprint")
	level.set_blueprint_inspector_visible(false)

	# ── hall 4: commanding Hale ────────────────────────────────────────────────
	var hale: CharacterBody3D = level.hale
	check(hale != null and hale.get_node("Model").get_meta("hero", "") == "hale", "Hale stands in hall 4 with his production model")
	var opts: Array = hale.teammate_orders().map(func(o): return o.id)
	check(["follow", "go_here", "operate", "mistake", "advise"].all(func(i): return i in opts), "Hale's orders are interaction hotspots (%s)" % str(opts))
	visitor.look_from(Layout.centre(3, 0, 0) + Vector3(0, 0, 7.0), Layout.centre(3, 0, 0))
	# Q calls him into the same HUD as objects: his group is force-selected wherever you look.
	visitor.look_from(Layout.centre(3, 0, 0) + Vector3(0, 0, 7.0), Layout.centre(3, 0, 0) + Vector3(0, 6, 7.0))
	var q := InputEventKey.new()
	q.physical_keycode = KEY_Q
	q.pressed = true
	check(level.runtime.handle_input(q), "Q is consumed by the teammate call")
	level.runtime.refresh_interactions()
	await process_frame
	var snap: Dictionary = level.runtime.interaction_snapshot()
	check("hale" in snap.group_ids and str(snap.get("cplus_focus_group", "")) == "hale" and str(snap.get("cplus_state", "")) == "selected", "Q: Hale's group is selected in the interaction HUD (%s)" % str(snap))
	visitor.look_from(Layout.centre(3, 0, 0) + Vector3(0, 0, 7.0), Layout.centre(3, 0, 0))
	check(team_order("follow"), "follow is a hotspot of Hale's group")
	var start := hale.global_position.distance_to(visitor.global_position)
	visitor.global_position += Vector3(6, 0, 0)
	await create_timer(2.5).timeout
	check(hale.global_position.distance_to(visitor.global_position) < start + 2.0 and hale.state == hale.State.FOLLOW, "follow: he keeps up with the visitor")
	visitor.look_from(Layout.centre(3, 0, 1) + Vector3(0, 0, 6.0), Layout.centre(3, 0, 1) + Vector3(0, 0, 1.0))
	var aim: Vector3 = level.aim_point()
	check(team_order("go_here") and level.runtime.is_pointing(), "go there: picking it switches to choosing a place")
	level.runtime.refresh_interactions()
	var target_ok := team_order("target", "hale.target")
	check(target_ok and not level.runtime.is_pointing(), "go there: E on the target marker sends him")
	await create_timer(7.0).timeout
	check(hale.global_position.distance_to(aim) < 0.8 and hale.state == hale.State.HOLD, "go there: he walks to the floor point in view (%.2f m off)" % hale.global_position.distance_to(aim))
	var team_gate: Node = g.get_node("Movers/Team_Gate")
	hale.global_position = hale.lever.global_position + Vector3(0, 0, 1.5)
	team_order("operate")
	await create_timer(1.2).timeout
	check(hale.telegraph > 0.0 and not team_gate.is_open, "operate: he announces it and counts down before touching the lever")
	check(hale.telegraph_total >= hale.MIN_FORESHADOW, "the wind-up lasts at least 3 s (%.1f s)" % hale.telegraph_total)
	await create_timer(hale.telegraph_total + 1.6).timeout
	check(team_gate.is_open and hale.lever.variant == 1, "then the lever goes down and the gate rises (open=%s lever=%d state=%d)" % [team_gate.is_open, hale.lever.variant, hale.state])
	var lamp: OmniLight3D = hale.hazard_lamp
	var lamp_colour := lamp.light_color
	hale.global_position = lamp.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -1.6)
	team_order("mistake")
	await create_timer(1.0).timeout
	var urgent: Array = hale.teammate_orders()
	check(hale.telegraph > 0.0 and urgent.size() == 1 and urgent[0].id == "hold" and urgent[0].urgent, "the mistake wind-up shows; his only order is an urgent Stop")
	level.runtime.refresh_interactions()
	var grp := hale_group()
	check(bool(grp.get("force_selected", false)), "the urgent Stop force-selects his group in the HUD")
	team_order("hold")
	await create_timer(4.5).timeout
	check(lamp.light_color == lamp_colour and hale.telegraph == 0.0, "ordering Stop during the wind-up prevents the mistake")
	team_order("mistake")
	await create_timer(hale.MIN_FORESHADOW + 2.5).timeout
	check(lamp.light_color != lamp_colour, "without Stop the mistake happens (lamp flares)")
	var route: Dictionary = level.level_manifest.ai_routes[0]
	check(route.waypoints.any(func(w): return w.get("is_rule_mistake", false) and float(w.foreshadow_sec) >= 3.0), "Hale's AI route declares the stoppable mistake with a ≥3 s telegraph")
	visitor.go_to(0)
	hale.on_teammate_order("advise", {})
	check(level.dialogue_presenter.has_active_caption(), "advise: Hale explains the exhibit in front of you")

	# ── notes, stations, help ──────────────────────────────────────────────────
	var hidden: Node3D = Note.new()
	hidden.title = "仅编辑器"
	root.add_child(hidden)
	await process_frame
	check(hidden.get_child_count() == 0 and hidden.plan_kind() == "note" and hidden.plan_label() == "仅编辑器", "a plain note draws nothing in game but has a plan card")
	var st: Node3D = Station.new()
	root.add_child(st)
	await process_frame
	check(st.find_child("EditorBox", true, false) == null, "stations stay invisible in game by default")
	var no_steps: Array = []
	for t in PlanView.TOOLS:
		if not Help.TOOL_STEPS.has(t[0]):
			no_steps.append(t[0])
	check(no_steps.is_empty(), "every plan tool has help steps (%s)" % str(no_steps))
	var kinds := ["wall", "floor", "column", "arch", "colonnade", "stair", "trigger", "mover", "station", "anchor", "assembly", "note", "demo", "sample"]
	check(kinds.all(func(k): return Help.KINDS.has(k) and Help.of(k).handles.size() > 0 and Help.of(k).params.size() > 0), "every piece kind has a help card")
	check(Help.kind_of(g.get_node("Walls/Wall_Openings")) == "wall" and Help.kind_of(g.get_node("Samples/Character")) == "sample" and Help.kind_of(g.get_node("Level/WorldEnvironment")) == "generic", "pieces map to their help card")

	print("STRUCTURE_GALLERY %s failed=%d" % ["OK" if failed == 0 else "FAIL", failed])
	quit(1 if failed else 0)

var _level_ref: Node

## Hale's interaction group as the HUD receives it.
func hale_group(gid := "hale") -> Dictionary:
	for grp in _level_ref.runtime.interactions.collect():
		if str(grp.id) == gid:
			return grp
	return {}

## Fire one of Hale's order hotspots exactly as E on it would (through its HUD callback).
func team_order(order_id: String, gid := "hale") -> bool:
	var grp := hale_group(gid)
	for h in grp.get("hotspots", []):
		if str(h.id) == "%s.%s" % [gid, order_id] or gid != "hale":
			h.callback.call()
			return true
	return false
