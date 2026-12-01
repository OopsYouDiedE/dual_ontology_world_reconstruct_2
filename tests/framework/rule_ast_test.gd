extends SceneTree
## Rule AST (framework/rules + gameplay/rulebook/AcademyRuleBook): the 14 initial rules compile
## from the typed DSL (H6 as two rules), decompile → compile round-trips, unknown words are
## errors, prohibitions all hold at once, movement obligations follow §5's priority
## (01 > 04 > H6 > 06 > 05 > 07 > 03 > 08), dousing removes 05's walk, rules an actor does not
## know are reported as blind (Hale: 04 / 05 / 07 / 08), consequences follow the danger phase,
## and env facts derived from a sample drive the same engine.
##   Godot --headless --path . -s res://tests/framework/rule_ast_test.gd

const RuleBook := preload("res://gameplay/rulebook/AcademyRuleBook.gd")
const Compiler := preload("res://framework/rules/RuleDslCompiler.gd")
const Engine_ := preload("res://framework/rules/RuleAstEngine.gd")
const Facts := preload("res://framework/rules/EnvFacts.gd")
const LevelAudit := preload("res://framework/level/AcademyLevelAudit.gd")

var failed := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func _initialize() -> void:
	var e := RuleBook.engine()
	check(e.rules.size() == 15, "8 printed rules + H1–H6 (H6 as leave / brace) compile: %d rules" % e.rules.size())
	check(RuleBook.printed().size() == 8 and RuleBook.printed().all(func(d): return not str(d.en).is_empty() and not str(d.zh).is_empty()), "the 8 printed rules carry English (baseline) and Chinese text")
	check(e.rules.filter(func(r): return r.hidden).size() == 7, "Hale's rules are hidden (never printed)")
	# Player-facing text passes the epistemic firewall.
	var dialogues: Array = RuleBook.printed().map(func(d): return {"id": "rule_" + d.id, "text_zh": d.zh, "text_en": d.en})
	var audit := LevelAudit.validate_manifest({"level_id": "rule_text", "title": "Rules", "capabilities": {"level_kind": "hall"}, "dialogues": dialogues})
	check(audit.ok, "printed rule text passes the epistemic firewall (%s)" % str(audit.errors))
	# Round trip.
	var round_ok := true
	for r in e.rules:
		var again := Compiler.compile(Compiler.decompile(r))
		if not again.ok or Compiler.decompile(again.rule) != Compiler.decompile(r):
			round_ok = false
			print("  round trip broke on ", r.id, " ", again.errors)
	check(round_ok, "decompile → compile reproduces every rule (1:1, unambiguous)")
	# Errors are errors, never guesses.
	var bad := Compiler.compile("RULE X FOR player\nWHEN fact.mist_above_knees\nDO run_away\nPROLOGUE nap MAIN death")
	check(not bad.ok and bad.errors.size() >= 3, "unknown fact / action / consequence are compile errors (%s)" % str(bad.errors))
	check(Compiler.compile("RULE Y FOR player\nWHEN always\nPROLOGUE none MAIN none").ok, "a bare statement (02) compiles without obligations")
	check(not Compiler.compile("RULE Z FOR player\nWHEN fact.lantern_pale\nPROLOGUE none MAIN none").ok, "a conditional rule that obliges nothing is rejected")
	var player_rule := Compiler.compile("RULE P1 FOR player, contracted\nWHEN env.tide_height > 0.5 AND not fact.lantern_lit\nFORBID crouch\nDO go_high\nPROLOGUE faint_reset MAIN death")
	check(player_rule.ok and player_rule.rule.when_all.size() == 2 and player_rule.rule.when_all[1].negate, "a player-written rule with env comparison and negation compiles")
	# Evaluation and arbitration (§5).
	var all := {"mist_above_shoes": true, "lantern_lit": true, "room_no_draught": true, "lantern_pale": true,
		"walking_with_lantern": true, "extra_shadow": true, "reflection_lag": true, "door_reopened": true,
		"corridor_repeated": true, "clocks_stopped_pair": true, "in_anomaly_zone": true, "chime_active": true}
	var r := e.evaluate({"scope": "player", "known": PackedStringArray(RuleBook.PLAYER_RULES), "facts": all.duplicate()})
	check(r.move == "go_high" and r.move_rule == "01", "01 wins every movement conflict (move %s)" % r.move)
	check(["touch_mist", "crouch", "turn_up_wick", "look_toward_shadow", "look_at_glass", "pass_reopened_door", "go_forward", "check_watch"].all(func(w): return r.forbid.has(w)), "all prohibitions hold at once")
	check(r.instant.has("douse_lantern") and r.instant.has("lower_gaze"), "instant actions run together (douse, lower gaze)")
	check(not r.moves.any(func(m): return m.action == "keep_pace_to_lamp"), "04 douses the lantern: 05's lamp walk drops out, its prohibitions stay")
	var order: Array = r.moves.map(func(m): return m.rule)
	check(order == ["01", "04", "06", "07", "03", "08"], "movement order follows §5 (%s)" % str(order))
	var no01 := all.duplicate()
	no01.erase("mist_above_shoes")
	no01.erase("lantern_pale")
	no01.erase("room_no_draught")
	var r2 := e.evaluate({"scope": "contracted", "known": PackedStringArray(RuleBook.HALE_KNOWN), "facts": no01})
	check(r2.move == "brace_bearing_wall" and r2.move_rule == "H6.brace", "during the chime H6 beats 06 / 05 / 07 / 03 / 08 (move %s)" % r2.move)
	check(Array(r2.blind) == ["05", "07", "08"] or Array(r2.blind).has("05") and Array(r2.blind).has("07") and Array(r2.blind).has("08"), "Hale is blind to 05 / 07 / 08 here (%s)" % str(r2.blind))
	check(not r2.active.has("05") and r2.active.has("06"), "rules he knows bind him, blind ones do not")
	check(Engine_.violated_by(r, "check_watch") == "08" and Engine_.violated_by(r, "run") == "05", "a forbidden act names its rule")
	check(e.consequence("08", false) == "faint_reset" and e.consequence("08", true) == "memory_lock", "prologue caps at fainting; main applies the written consequence")
	var h3 := e.evaluate({"scope": "contracted", "known": PackedStringArray(RuleBook.HALE_KNOWN), "facts": {"in_anomaly_zone": true, "analyzing": true}})
	check(h3.instant.has("close_notes") and h3.forbid.has("analyze"), "H3: analysing in the anomaly zone → close the notes")
	var sb := e.evaluate({"scope": "player", "known": PackedStringArray(), "facts": {}})
	check(sb.active.is_empty(), "nothing holds when nothing is observed (02 is a statement)")
	# Facts from a field sample.
	var s := EnvSample.new()
	s.tide_height = 0.15
	s.humidity = 0.9
	s.phi = 0.6
	s.time_rate = 0.0
	s.anchored = false
	var f := Facts.from_sample(s)
	check(f.mist_above_shoes and f.lantern_pale and f.in_anomaly_zone and f.clock_stopped_here and f.room_no_draught, "env facts: mist above shoes, pale flame, unanchored, stopped clock, still air")
	s.humidity = 0.4
	check(not Facts.from_sample(s).mist_above_shoes, "a dry floor layer is invisible: no 'mist above shoes' (only the lantern shows it)")
	print("rule_ast_test: %d failed" % failed)
	quit(1 if failed > 0 else 0)
