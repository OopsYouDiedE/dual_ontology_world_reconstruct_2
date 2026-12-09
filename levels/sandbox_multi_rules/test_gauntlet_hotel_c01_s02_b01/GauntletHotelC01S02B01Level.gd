extends AcademyLevelBase
class_name GauntletHotelC01S02B01Level
## Three-rule concurrent gauntlet: C-01 × S-02 × B-01 (Burning Pawn-Hotel Lobby).
##   - C-01: Player starts CHECKED_IN holding Room 304 key (breach_debt = 2).
##   - B-01: BrassBalanceScale3D starts at 4/6; breaching C-01 tips it to 6/6 Hubris Liquidation.
##   - S-02: North main exit is a quantum Wall <-> Door sector; anchor it via west SwitchLamp3D
##           before turning away to check out or detour through the alley!

var root: Node3D
var player: ShoulderPlayer3D
var checkout_rule: CheckoutRule
var balance_rule: BalanceRule
var director: ObservationDirector
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "gauntlet_hotel_c01_s02_b01",
		"title": "Gauntlet: C-01 x S-02 x B-01 Burning Pawn-Hotel",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_anchor_north", "how": "E 拉开西墙锚定电闸", "source_id": "exit_anchor_lamp", "condition": "北侧量子门为 Door 形态时", "effect": "anchored_north_exit = true，背对时不再塌回实墙", "dialogue_id": "dlg_anchored"},
			{"id": "trg_zero_checkout", "how": "E 南侧前台丢钥并摇铃", "source_id": "chk_bell_inn", "condition": "房钥已入铜盘", "effect": "C-01 零息闭环 (debt_c01=0)，B-01 赤字回落，北门放行", "dialogue_id": "dlg_closed"},
			{"id": "trg_breach_tribute", "how": "翻越东侧火警窗后在巷道铜盘平账", "source_id": "b01_tray_alley_tray", "condition": "触发 6/6 清算态", "effect": "抵押筹码将净赤字降至 4/6，解除 B-01 清算封锁", "dialogue_id": "dlg_tribute"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "重置 C-01 / S-02 / B-01 全部状态", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_anchored", "speaker": "", "text_zh": "北侧量子主门已锚定为出口！现在可以放心转身去办退房或绕巷平账。", "text_en": "North quantum exit anchored open! Safe to turn back for checkout or the alley."},
			{"id": "dlg_anchored_wall", "speaker": "", "text_zh": "电闸在北门仍是实墙时合上了——请先关闸、移开视线等它变成门后再重新锚定！", "text_en": "Anchor engaged while exit is a solid wall—switch it off, look away to flip it to a door, then re-anchor!"},
			{"id": "dlg_closed", "speaker": "", "text_zh": "叮铃！零息退房闭环，铜天平回稳，北侧主门畅通！", "text_en": "Ding! Zero-interest checkout closed—brass scale settled and north main exit is clear!"},
			{"id": "dlg_liq", "speaker": "", "text_zh": "翻窗逃单记账 +2！铜天平翘破 6/6 红线，全楼清算封锁了主街大门！", "text_en": "Window breach (+2 debt)! Brass scale hit 6/6—Hubris Liquidation slammed the main exit shut!"},
			{"id": "dlg_tribute", "speaker": "", "text_zh": "巷道铜盘抵押筹码平账，傲慢清算解除！", "text_en": "Alley tribute deposited—Hubris Liquidation lifted!"},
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
	runtime.toast(R18n.pick("三规则试炼 · C-01×S-02×B-01：锚定北门 + 退房销账或巷道平账脱身", "3-Rule Gauntlet · C-01×S-02×B-01: Anchor north exit + checkout or pay alley tribute"), 5.5)

func _on_world_rules_attached() -> void:
	checkout_rule = world_rules.system("C-01") as CheckoutRule
	balance_rule = world_rules.system("B-01") as BalanceRule
	var qrule := world_rules.system("S-02")
	if qrule != null:
		director = qrule.director
	if balance_rule != null:
		balance_rule.liquidation_changed.connect(func(active: bool):
			if active:
				play_dialogue("dlg_liq")
			runtime.refresh_interactions()
		)
	if checkout_rule != null:
		checkout_rule.bell_rung.connect(func(_h: String, ok: bool):
			if ok:
				play_dialogue("dlg_closed")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "g1_reset":
		reset_testbed()
		return
	if action_id == "obs_lamp:exit_anchor_lamp" and director != null:
		if not ctx.get("handled_by_rules", false):
			director.handle_action(action_id)
		world_rules.step(0.0)
		if bool(world_rules.fact("anchored_north_exit", false)):
			var sec := director.sector("north_exit") as ObservedSector3D
			if sec != null and sec.variant_name() == "Door":
				play_dialogue("dlg_anchored")
			else:
				play_dialogue("dlg_anchored_wall")
		runtime.refresh_interactions()
		return
	if not ctx.get("handled_by_rules", false):
		var handled := false
		if checkout_rule != null and checkout_rule.handle_action(action_id):
			handled = true
		elif balance_rule != null and balance_rule.handle_action(action_id):
			handled = true
			if action_id.begins_with("pay_tribute:"):
				play_dialogue("dlg_tribute")
		elif director != null and director.handle_action(action_id):
			handled = true
		if handled:
			world_rules.step(0.0)
			runtime.refresh_interactions()

func reset_testbed() -> void:
	world_rules.forget_saved()
	if director != null:
		director.restore(director.authored)
		director.rebase_start()
	if checkout_rule != null:
		checkout_rule.reset_all()
	if balance_rule != null:
		balance_rule.reset_all()
	_exit_reached = false
	if is_instance_valid(player):
		player.global_position = Vector3(5.0, 0.0, 4.8)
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
		if p.z < -0.5 or p.x > 14.2:
			_exit_reached = true
			runtime.toast(R18n.pick("已抵达主街安全出口——三规则试炼通关！", "Exit chamber reached—3-rule gauntlet cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	var sec := director.sector("north_exit") if director != null else null
	return "S-02 north=%s anc=%s | C-01=%s debt_c01=%s\nB-01 debt=%s/%s liq=%s" % [
		str(sec.variant_name()) if sec != null else "-",
		str(f.get("anchored_north_exit", false)),
		checkout_rule.hotel_state_name("inn") if checkout_rule != null else "-",
		str(f.get("debt_c01", 0)),
		str(f.get("balance_debt", 0)),
		str(f.get("balance_limit", 6)),
		str(f.get("balance_liquidation", false)),
	]
