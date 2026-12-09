extends AcademyLevelBase
class_name SynergyB01C01TestbedLevel
## B-01 × C-01 synergy testbed (levels/sandbox_rules_w2/test_synergy_b01_c01/test_synergy_b01_c01.tscn):
##   - BrassBalanceScale3D starts at initial_debt = 4, debt_limit = 6.
##   - CheckoutZone3D (hotel_id="inn", breach_debt=2) starts CHECKED_IN holding room_304 key.
##   - Jumping out the South Emergency Window triggers C-01 BREACHED -> writes `debt_c01 = 2`!
##   - B-01 aggregates 4 + 2 = 6 >= 6 in the SAME physics frame -> `balance_liquidation = true`,
##     slamming the Alley Liquidation Gate shut!
##   - Two valid solutions:
##       A) Zero-interest cancellation: return to lobby desk, drop key + ring bell -> C-01 CLOSED
##          -> `debt_c01` drops back to 0 -> `balance_debt` drops to 4 -> Liquidation lifts!
##       B) Tribute payment: deposit tribute chips at street-corner LedgerTributeTray3D (`pay_tribute:alley_tray`)
##          -> `balance_paid` offsets debt -> `balance_debt` drops below 6 -> Liquidation lifts!

var root: Node3D
var player: ShoulderPlayer3D
var checkout_rule: CheckoutRule
var balance_rule: BalanceRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_b01_c01_testbed",
		"title": "Synergy B-01 x C-01 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_breach_liquidation", "how": "翻越火警窗逃单", "source_id": "fire_escape_window", "condition": "CHECKED_IN", "effect": "debt_c01 = 2 汇总入 B-01 天平 (4+2=6) 触发全楼傲慢清算封门", "dialogue_id": "dlg_breach_liq"},
			{"id": "trg_zero_interest", "how": "回前台丢钥匙 + 摇铃", "source_id": "chk_bell_inn", "condition": "BREACHED 清算态", "effect": "C-01 闭环销账 (debt_c01 -> 0)，零息解除 B-01 清算", "dialogue_id": "dlg_zero_clear"},
			{"id": "trg_alley_tribute", "how": "街角铜盘抵押平账", "source_id": "b01_tray_alley_tray", "condition": "BREACHED 清算态", "effect": "抵押筹码压低净赤字，直接解除街角清算铁门", "dialogue_id": "dlg_tribute_clear"},
		],
		"dialogues": [
			{"id": "dlg_breach_liq", "speaker": "", "text_zh": "翻窗逃单记账 +2！铜天平翘破红线（6/6），全楼傲慢清算封锁了出口！", "text_en": "Skipped checkout (+2 debt)! Brass scale broke the redline (6/6)—Hubris Liquidation locked the exit!"},
			{"id": "dlg_zero_clear", "speaker": "", "text_zh": "补办退房零息销账！铜天平回落，全楼清算解除。", "text_en": "Checkout closed with zero interest—the brass scale settled and liquidation lifted."},
			{"id": "dlg_tribute_clear", "speaker": "", "text_zh": "在街角铜盘抵押筹码平账，清算铁门弹开了。", "text_en": "Tribute paid at the alley tray—liquidation gate unlocked."},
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
	runtime.toast(R18n.pick("B-01 × C-01 联动关 · 翻窗逃单触发天平清算，可补退房销账或街角抵押平账", "B-01 × C-01 Synergy · Window breach tips scale to liquidation; cancel via checkout or pay alley tribute"), 5.5)

func _on_world_rules_attached() -> void:
	checkout_rule = world_rules.system("C-01") as CheckoutRule
	balance_rule = world_rules.system("B-01") as BalanceRule
	if balance_rule != null:
		balance_rule.liquidation_changed.connect(func(active: bool):
			if active:
				play_dialogue("dlg_breach_liq")
			runtime.refresh_interactions()
		)
	if checkout_rule != null:
		checkout_rule.bell_rung.connect(func(_h: String, ok: bool):
			if ok:
				play_dialogue("dlg_zero_clear")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "syn_reset":
		if checkout_rule != null:
			checkout_rule.reset_all()
		if balance_rule != null:
			balance_rule.reset_all()
		_exit_reached = false
		if is_instance_valid(player):
			player.global_position = Vector3(5.0, 0.0, 5.0)
		world_rules.step(0.0)
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false):
		var handled := false
		if checkout_rule != null and checkout_rule.handle_action(action_id):
			handled = true
		elif balance_rule != null and balance_rule.handle_action(action_id):
			handled = true
			if action_id.begins_with("pay_tribute:"):
				play_dialogue("dlg_tribute_clear")
		if handled:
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
	if not _exit_reached and is_instance_valid(player):
		var p := player.global_position
		if p.x > 10.3 and p.z > 8.5:
			_exit_reached = true
			runtime.toast(R18n.pick("已抵达安全街出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "C-01 state=%s debt_c01=%s\nB-01 debt=%s/%s paid=%s state=%s liq=%s" % [
		checkout_rule.hotel_state_name("inn") if checkout_rule != null else "-",
		str(f.get("debt_c01", 0)),
		str(f.get("balance_debt", 0)),
		str(f.get("balance_limit", 6)),
		str(f.get("balance_paid", 0)),
		str(f.get("balance_state", "balanced")),
		str(f.get("balance_liquidation", false)),
	]
