extends SceneTree
## Verifies WorldRuleHost registration and lifecycle with GlobalTarCycleRule (T-04).

const RuleHost := preload("res://framework/rules/WorldRuleHost.gd")
const TarRulePath := "res://gameplay/tar_cycle/GlobalTarCycleRule.gd"

func _initialize() -> void:
	var systems := PackedStringArray(ProjectSettings.get_setting("academy/world_rules/systems", PackedStringArray()))
	var ok := systems.has(TarRulePath)
	var reg := RuleHost.registered()
	var ids := reg.map(func(m): return str(m.rule_id))
	ok = ok and ids.has("T-04")
	print("PASS" if ok else "FAIL", " world_rule_host_test registered=", ids)
	quit(0 if ok else 1)
