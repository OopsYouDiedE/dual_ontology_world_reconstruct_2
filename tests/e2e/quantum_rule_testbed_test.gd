extends SceneTree
## Quantum-rule testbed end to end (levels/sandbox/test_quantum_rule/test_quantum_rule.tscn), headless: the rule
## wakes on its own (no director authored, S-06 dormant), the room badges, the one-shot vault
## (dark: it only changes while the light-circuit anchor lets go; walking through settles it for
## good and saves it; the save comes back on the next visit; the reset bell forgets it), the
## cyclic side door (strict Wall → Door → Grate order, one step per look away; the mirror holds
## it with your back turned), the cyclic chalkboard and the photograph that pins it (read the
## code, open the strongbox), the no-stranding check on the real scene and the frozen F2 blueprint.
## Spec: docs/design/world-rules-quantum-spin.md §2.
##   Godot --headless --path . -s res://tests/e2e/quantum_rule_testbed_test.gd

const SCENE := "res://levels/sandbox/test_quantum_rule/test_quantum_rule.tscn"
const SAVE := "user://world_rules/quantum_rule_testbed.json"

var failed := 0
var s: Node3D
var lv: QuantumRuleTestbedLevel
var host: WorldRuleHost
var d: ObservationDirector
var eye := Transform3D.IDENTITY

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func wait(t: float) -> void:
	await create_timer(t).timeout

func look(from: Vector3, at: Vector3) -> void:
	eye = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)

func look_away() -> void:
	look(Vector3(5.5, 1.6, 6.9), Vector3(5.5, 1.6, 9.0))

## Advance every resident rule by `seconds` in 0.1 s steps.
func sim(seconds: float) -> void:
	for i in int(round(seconds / 0.1)):
		host.step(0.1)

func act(id: String) -> void:
	lv._route_level_action(id, {})

func sector(id: String) -> ObservedSector3D:
	return d.sector(id) as ObservedSector3D

func holders(id: String) -> PackedStringArray:
	return ObservationDirector.holder_names(sector(id).holders)

func has_issue(list: PackedStringArray, part: String) -> bool:
	for it in list:
		if it.contains(part):
			return true
	return false

func open_scene() -> void:
	s = (load(SCENE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await wait(0.8)
	await physics_frame
	lv = s.get_node("Level") as QuantumRuleTestbedLevel
	host = lv.world_rules
	d = lv.director
	# Tests drive the rules step by step from a known eye.
	host.set_physics_process(false)
	host.eye_provider = func(): return eye
	if d != null:
		d.eye_provider = func(): return eye
		d.sounds = false

func run() -> void:
	root.size = Vector2i(1280, 720)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await open_scene()
	check(bool(lv.audit_report.get("ok", false)), "manifest audit passes")
	check(host.is_attached and host.awake_ids() == PackedStringArray(["S-02"]) and host.dormant.has("S-06") and not host.dormant.has("S-02"),
		"the quantum rule woke on the room's tags; the spin rule stays dormant (no cut here)")
	var rule = host.system("S-02")
	check(rule.made_director and d != null and d.scope == s, "no director authored: the rule made one over the whole room")
	check(d.sectors.size() == 3 and d.anchors.size() == 3 and d.lamps.size() == 3 and d.mirrors.size() == 1,
		"bound 3 quantum pieces, 3 anchors, 3 lamps, 1 mirror")
	check(lv.ui_layer.get_node_or_null("EyelidVeil") != null, "eyelid veil mounted under the level UI (hold B)")
	var foyer_badge := s.get_node("Rooms/Foyer/RuleBadge") as ActiveRulesProbe3D
	var annex_badge := s.get_node("Rooms/Annex/RuleBadge") as ActiveRulesProbe3D
	foyer_badge.refresh()
	annex_badge.refresh()
	check(foyer_badge.rule_ids() == PackedStringArray(["S-02"]) and (foyer_badge.report.warnings as PackedStringArray).is_empty(),
		"foyer badge: S-02, no warnings")
	check(annex_badge.rule_ids().is_empty() and annex_badge.badge_text().contains("no resident rule"), "annex badge: no resident rule")
	check(host.audit().is_empty(), "the room passes the rule's own checks (no stranding): %s" % ", ".join(host.audit()))
	check(sector("vault_door").quantum().is_one_shot() and not sector("side_door").quantum().is_one_shot()
		and not sector("chalkboard").quantum().is_one_shot(), "lifecycles: vault one-shot, side door and chalkboard cyclic")

	# ── vault: one-shot in the dark, the light circuit holds it ──
	var vault := sector("vault_door")
	check(vault.variant_name() == "Wall" and not vault.is_collapsed() and host.fact("collapsed_vault_door") == false, "the vault starts as a wall, not settled")
	look_away()
	sim(5.0)
	check(vault.variant_name() == "Door", "unheld, it became a door (drift 4 s)")
	check(lv._door_seen, "first door seen: the line plays")
	sim(10.0)
	check(vault.variant_name() == "Door", "in the dark nobody can look: one change, then it waits")
	act("obs_lamp:vault_circuit")
	sim(0.2)
	check(d.lamp("vault_circuit").lit and host.fact("anchored_vault_door") == true and "anchor" in holders("vault_door"),
		"circuit on: the anchor holds the vault (anchored_vault_door)")
	act("obs_lamp:vault_circuit")
	sim(5.0)
	check(vault.variant_name() == "Wall" and host.fact("anchored_vault_door") == false, "circuit off: it lets go and the door is a wall again")
	act("obs_lamp:vault_circuit")
	sim(0.2)
	act("obs_lamp:vault_circuit")
	sim(5.0)
	check(vault.variant_name() == "Door", "on, off: a door again (the circuit is how you look at it)")
	act("obs_lamp:vault_circuit")
	sim(20.0)
	check(vault.variant_name() == "Door" and not vault.is_collapsed(), "held 20 s with your back turned: still a door, still not settled (the preview)")
	lv.player.global_position = Vector3(4.5, 0, 0.0)
	sim(0.1)
	check(vault.is_collapsed() and host.fact("collapsed_vault_door") == true and "lock" in holders("vault_door"),
		"walked through: settled for good (collapsed_vault_door)")
	check(FileAccess.file_exists(SAVE) and FileAccess.get_file_as_string(SAVE).contains("vault_door"), "written to the level's save at once")
	lv.player.global_position = Vector3(5.5, 0, 6.9)
	act("obs_lamp:vault_circuit")
	sim(30.0)
	check(vault.variant_name() == "Door", "circuit off, 30 s in the dark: it stays a door")

	# ── side door: cyclic, strictly in order; the mirror holds it ──
	var side := sector("side_door")
	check(side.flips == 1 and sector("chalkboard").flips == 1, "unwatched during the vault minutes, the side door and the board each stepped once (one change per look)")
	side.reset_to(0)
	sector("chalkboard").reset_to(0)
	var at_side := func(): look(Vector3(5.5, 1.6, 4.0), Vector3(9.0, 1.05, 3.5))
	at_side.call()
	sim(0.4)
	check(side.variant_name() == "Wall" and "gaze" in holders("side_door"), "the side door is lit enough to watch (work light)")
	var seen := PackedStringArray()
	for i in 3:
		look_away()
		sim(2.4)
		seen.append(side.variant_name())
		at_side.call()
		sim(0.3)
	check(seen == PackedStringArray(["Door", "Grate", "Wall"]), "one step per look away, strictly Wall → Door → Grate → Wall: %s" % ", ".join(seen))
	look_away()
	sim(2.4)
	check(side.variant_name() == "Door", "a fourth look away: a door again")
	look(Vector3(1.7, 1.6, 3.4), Vector3(0.12, 1.4, 3.4))   # into the mirror, back to the door
	sim(0.3)
	check(host.fact("anchored_side_door") == true and "anchor" in holders("side_door"), "looking into the mirror holds the side door behind you")
	sim(12.0)
	check(side.variant_name() == "Door", "12 s with your back to it: still a door (mirror frustum anchor)")
	lv.player.global_position = Vector3(8.9, 0, 3.5)
	look(Vector3(5.5, 1.6, 6.9), Vector3(5.5, 1.6, 9.0))
	sim(4.0)
	check(side.variant_name() == "Door", "standing in the doorway: it will not shut on you")
	lv.player.global_position = Vector3(5.5, 0, 6.9)
	sim(2.4)
	check(side.variant_name() == "Grate", "out of the doorway, unseen: the next step")

	# ── chalkboard: cyclic, the photograph pins it; the code opens the box ──
	var board := sector("chalkboard")
	board.reset_to(0)   # it stepped once more while the side door was the subject
	var at_board := func(): look(Vector3(2.5, 1.6, 5.8), Vector3(0.22, 1.4, 5.8))
	at_board.call()
	sim(0.3)
	check(board.variant_name() == "Blank" and "gaze" in holders("chalkboard"), "the board is lit by its own light: watched")
	act("qtb_strongbox")
	check(not lv.box_open, "the strongbox does not open on a guess")
	look_away()
	sim(2.4)
	at_board.call()
	sim(0.3)
	check(board.variant_name() == "Half", "away and back: half the code")
	look_away()
	sim(2.4)
	at_board.call()
	sim(0.3)
	await physics_frame
	await physics_frame
	check(board.variant_name() == "Code" and lv.code_seen, "away and back: the whole code, read")
	act("obs_anchor:board_photo")
	var photo := d.anchor("board_photo")
	check(photo.engaged and str(photo.get_node("Switch").verb_en) == "Unpin the photograph" and (photo.get_node("Engaged") as Node3D).visible
		and not (photo.get_node("Released") as Node3D).visible, "E pins the photograph (verb and print follow)")
	look_away()
	sim(12.0)
	check(board.variant_name() == "Code" and host.fact("anchored_chalkboard") == true, "pinned: the code stays, 12 s unwatched")
	act("qtb_strongbox")
	check(lv.box_open and (s.get_node("Rooms/Foyer/Strongbox/Note") as Node3D).visible, "the code opens the strongbox")
	act("obs_anchor:board_photo")
	sim(2.4)
	check(board.variant_name() == "Blank", "unpinned and unseen: Code → Blank, round again")

	# ── the no-stranding check on the real room ──
	var stairs := s.get_node("Rooms/Foyer/StairsExit") as PortalPort3D
	stairs.safe_exit = false
	var issues := host.audit()
	check(has_issue(issues, "has no way to a safe exit"), "stairs no longer a safe exit: the check finds the foyer stranded when the side door is shut")
	foyer_badge.refresh()
	check(not (foyer_badge.report.warnings as PackedStringArray).is_empty(), "the foyer badge turns to a warning")
	stairs.safe_exit = true
	foyer_badge.refresh()
	check(host.audit().is_empty() and (foyer_badge.report.warnings as PackedStringArray).is_empty(), "stairs back: sound again")

	# ── F2: the rules freeze, their drawings show ──
	lv.set_blueprint_inspector_visible(true)
	var before := side.variant_name()
	look_away()
	sim(10.0)
	check(host.is_suspended() and d.is_suspended() and side.variant_name() == before, "F2 open: every rule frozen")
	check((foyer_badge.get_node("Badge") as Node3D).visible and (stairs.get_node("RuleGizmo") as Node3D).visible, "F2 open: badges and port frames visible")
	check(lv._inspector_text.text.contains("6. 常驻规则") and lv._inspector_text.text.contains("S-02"), "F2 blueprint lists the awake rules")
	lv.set_blueprint_inspector_visible(false)
	check(not host.is_suspended() and not (foyer_badge.get_node("Badge") as Node3D).visible, "F2 closed: running, drawings hidden")

	# ── the save comes back on the next visit ──
	s.queue_free()
	await process_frame
	await process_frame
	await open_scene()
	vault = sector("vault_door")
	check(vault.is_collapsed() and vault.variant_name() == "Door" and host.fact("collapsed_vault_door") == true,
		"next visit: the vault is the door you walked through (from the save)")
	check(not lv._door_seen, "put back quietly (no story line on load)")
	act("obs_reset")
	check(not vault.is_collapsed() and vault.variant_name() == "Wall" and not FileAccess.file_exists(SAVE), "the reset bell undoes it and forgets the save")
	check(not lv.box_open and not d.lamp("vault_circuit").lit and not d.anchor("board_photo").engaged, "reset: box shut, circuit off, photograph down")

	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("ALL PASS (0 failed)" if failed == 0 else "FAILED (%d)" % failed)
	quit(1 if failed > 0 else 0)
