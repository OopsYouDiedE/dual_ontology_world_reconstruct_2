extends SceneTree
## Rule AST (framework/rules + gameplay/rulebook/AcademyRuleBook):
## All 38 rules of the 1900 Liminal World-OS (docs/design/1900-rule-horror-design-bible.md)
## compile 1:1 from the typed DSL, decompile → compile round-trips, unknown words are errors,
## prohibitions all hold at once, instant reactions run together, movement obligations follow
## RuleVocabulary priority, rules an actor lacks (e.g. Hale misled on P-04 by Railroad dogma)
## are reported as blind, consequences follow the danger phase, and EnvFacts drives the engine.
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
	check(e.rules.size() == 38, "34 core world-OS rules + 4 fault daemons compile: %d rules" % e.rules.size())
	check(RuleBook.printed().size() == 9 and RuleBook.printed().all(func(d): return not str(d.en).is_empty() and not str(d.zh).is_empty()),
		"the 9 Chapter-1 printed rules carry English (baseline) and Chinese text")
	check(e.rules.filter(func(r): return r.hidden).size() == 29, "the 29 deep/daemon rules are hidden initially")

	# Rollout tiers: puzzle-first rules land now, the rest are deferred; the two tiers partition all 38 rules.
	var tier1_ids: Array = RuleBook.by_rollout(1).map(func(d): return d.id)
	var tier2_ids: Array = RuleBook.by_rollout(2).map(func(d): return d.id)
	check(tier1_ids.size() == 21 and tier2_ids.size() == 17, "rollout tier 1/2 hold 21 + 17 rules: %d + %d" % [tier1_ids.size(), tier2_ids.size()])
	check(tier1_ids.size() + tier2_ids.size() == RuleBook.RULES.size() and RuleBook.RULES.all(func(d): return RuleBook.rollout_tier(str(d.id)) in [1, 2]),
		"every rule belongs to exactly one rollout tier")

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
	check(Compiler.compile("RULE Y FOR player\nWHEN always\nPROLOGUE none MAIN none").ok, "a bare statement compiles without obligations")
	check(not Compiler.compile("RULE Z FOR player\nWHEN fact.gas_flame_cyan\nPROLOGUE none MAIN none").ok, "a conditional rule that obliges nothing is rejected")
	var player_rule := Compiler.compile("RULE P1 FOR player, contracted\nWHEN env.temperature < 5.0 AND not fact.outside_warm_tile\nFORBID step_outside_warm_tile\nDO step_into_warm_tile\nPROLOGUE faint_reset MAIN hypothermia")
	check(player_rule.ok and player_rule.rule.when_all.size() == 2 and player_rule.rule.when_all[1].negate,
		"a player-written expedition contract with env comparison and negation compiles")

	# Evaluation and arbitration.
	var all := {
		"outside_warm_tile": true,
		"gas_flame_cyan": true,
		"leaving_room_with_gear": true,
		"room_unanchored": true,
		"checkout_pending": true,
		"anomaly_in_sight": true,
		"item_out_of_place": true,
		"chime_imminent": true,
		"wallpaper_jittering": true,
		"pendulum_double_tick": true,
	}
	var r := e.evaluate({"scope": "player", "known": PackedStringArray(RuleBook.PLAYER_RULES), "facts": all.duplicate()})
	check(r.move == "step_into_warm_tile" and r.move_rule == "P-02", "P-02 wins movement priority (move %s)" % r.move)
	check(["step_outside_warm_tile", "turn_up_gas_valve", "strike_match", "abandon_without_anchor", "climb_out_without_checkout",
		"look_directly", "speak_aloud", "expose_misplaced_item", "heal_or_eat_before_chime", "walk_past_300_steps",
		"cross_threshold_on_double_tick"].all(func(w): return r.forbid.has(w)), "all prohibitions hold at once")
	check(r.instant.has("damp_cloth_cover_lamp") and r.instant.has("grip_copper_pipe") and r.instant.has("lower_gaze_read_paper") and r.instant.has("hold_breath"),
		"instant reactions run together")
	var order: Array = r.moves.map(func(m): return m.rule)
	check(order == ["P-02", "T-01", "C-01", "S-02", "U-02", "S-01", "I-04"],
		"movement order follows RuleVocabulary priority (%s)" % str(order))

	# Hale's Railroad Guild blind spot on P-04.
	var p04_case := {"gas_flame_cyan": true, "anomaly_in_sight": true}
	var hale_eval := e.evaluate({"scope": "contracted", "known": PackedStringArray(RuleBook.HALE_KNOWN), "facts": p04_case})
	check(Array(hale_eval.blind).has("P-04"), "Hale is initially blind/misled on P-04 (%s)" % str(hale_eval.blind))
	check(hale_eval.active.has("I-04") and hale_eval.instant.has("lower_gaze_read_paper"), "rules Hale knows bind him (I-04)")
	check(Engine_.violated_by(r, "turn_up_gas_valve") == "P-04" and Engine_.violated_by(r, "climb_out_without_checkout") == "C-01",
		"a forbidden act names its rule")
	check(e.consequence("P-04", false) == "faint_reset" and e.consequence("P-04", true) == "critical_blast",
		"prologue caps at fainting; main applies the written consequence")

	var sb := e.evaluate({"scope": "player", "known": PackedStringArray(), "facts": {}})
	check(sb.active.is_empty(), "nothing holds when nothing is observed")

	# Facts from an EnvSample.
	var s := EnvSample.new()
	s.temperature = 2.0
	s.phi = 0.6
	s.time_rate = 0.0
	s.anchored = false
	s.presence = 0.5
	var f := Facts.from_sample(s)
	check(f.outside_warm_tile and f.gas_flame_cyan and f.room_unanchored and f.clock_stopped_here and f.anomaly_in_sight,
		"env facts: outside warm tile, cyan gas flame, unanchored, stopped clock, anomaly in sight")
	s.temperature = 20.0
	check(not Facts.from_sample(s).outside_warm_tile, "warm hearth tile clears outside_warm_tile")

	print("rule_ast_test: %d failed" % failed)
	quit(1 if failed > 0 else 0)
