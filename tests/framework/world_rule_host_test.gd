extends SceneTree
## Verifies WorldRuleHost registration and lifecycle cleanly without legacy T-04 tar cycle.

const RuleHost := preload("res://framework/rules/WorldRuleHost.gd")

func _initialize() -> void:
	var systems := PackedStringArray(ProjectSettings.get_setting("academy/world_rules/systems", PackedStringArray()))
	var reg := RuleHost.registered()
	var ok := reg.size() == systems.size()
	var ids := reg.map(func(m): return str(m.rule_id))
	ok = ok and not ids.has("T-04")
	print("PASS" if ok else "FAIL", " world_rule_host_test registered=", ids)
	quit(0 if ok else 1)
