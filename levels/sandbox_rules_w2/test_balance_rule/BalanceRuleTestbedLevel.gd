extends AcademyLevelBase
class_name BalanceRuleTestbedLevel
## B-01 single-mechanic testbed (levels/sandbox_rules_w2/test_balance_rule/test_balance_rule.tscn):
##   - BrassBalanceScale3D (debt_limit = 6, warning_margin = 1)
##   - Borrow shortcut chips (`b01_record_debt:shortcut:3` / `b01_record_debt:shortcut:2`) across
##     all 4 tiers: balanced (0) -> tilted (3) -> critical (5) -> liquidation (6+, locks North Exit!)
##   - Pay tribute chips at LedgerTributeTray3D (`pay_tribute:main_tray`, -2 each) to reduce debt
##     below limit and lift Hubris Liquidation!

var root: Node3D
var player: ShoulderPlayer3D
var balance_rule: BalanceRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "balance_rule_testbed",
		"title": "B-01 Balance Rule Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_borrow_small", "how": "E 赊账借捷径 (+2 筹码)", "source_id": "borrow_ledger_2", "condition": "任何时候", "effect": "balance_debt +2，铜天平左盘倾斜", "dialogue_id": ""},
			{"id": "trg_borrow_heavy", "how": "E 赊账借重捷径 (+3 筹码)", "source_id": "borrow_ledger_3", "condition": "任何时候", "effect": "balance_debt +3，达到 5 进入 critical 预警，达到 6 启动傲慢清算封锁北门", "dialogue_id": ""},
			{"id": "trg_pay_tribute", "how": "E 铜盘抵押平账 (-2 筹码)", "source_id": "b01_tray_main_tray", "condition": "欠账或清算态", "effect": "balance_paid +2，净赤字回落至红线以下即解除清算并重开北门", "dialogue_id": "dlg_paid"},
		],
		"dialogues": [
			{"id": "dlg_liquidation", "speaker": "", "text_zh": "铜天平左盘翘破红线！全楼启动傲慢清算，北门已反锁——速去铜盘抵押平账！", "text_en": "Brass scale broke the redline! Hubris Liquidation engaged—North Exit locked until debt is paid!"},
			{"id": "dlg_cleared", "speaker": "", "text_zh": "筹码压平铜梁，傲慢清算解除，北门重新放行。", "text_en": "Scale balanced below the redline—Hubris Liquidation lifted and North Exit unlocked."},
			{"id": "dlg_paid", "speaker": "", "text_zh": "黄铜砝码落入右盘，赤字削减了 2 点。", "text_en": "Brass tribute placed on the right pan—causal deficit reduced by 2."},
		],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f5d284"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("B-01 测试关 · E 赊账/铜盘平账 · F2 规则蓝图 · F3 读数", "B-01 Testbed · E borrow/pay tribute · F2 blueprint · F3 readout"), 5.5)

func _on_world_rules_attached() -> void:
	balance_rule = world_rules.system("B-01") as BalanceRule
	if balance_rule == null:
		push_error("balance_rule_testbed: B-01 did not wake")
		return
	balance_rule.liquidation_changed.connect(func(active: bool):
		play_dialogue("dlg_liquidation" if active else "dlg_cleared")
		runtime.refresh_interactions()
	)
	balance_rule.tribute_paid.connect(func(_tid: String, _amt: int):
		play_dialogue("dlg_paid")
		runtime.refresh_interactions()
	)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "b01_reset":
		if balance_rule != null:
			balance_rule.reset_all()
		_exit_reached = false
		world_rules.step(0.0)
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false) and balance_rule != null and balance_rule.handle_action(action_id):
		world_rules.step(0.0)
		runtime.refresh_interactions()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(_delta: float) -> void:
	if not _exit_reached and is_instance_valid(player) and player.global_position.z < -0.5:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达北侧安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "B-01 debt=%s/%s (paid=%s) · state=%s · warn=%s · liquidation=%s" % [
		str(f.get("balance_debt", 0)),
		str(f.get("balance_limit", 6)),
		str(f.get("balance_paid", 0)),
		str(f.get("balance_state", "balanced")),
		str(f.get("balance_warning", false)),
		str(f.get("balance_liquidation", false)),
	]
