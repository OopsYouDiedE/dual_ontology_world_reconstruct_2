extends AcademyLevelBase
class_name CheckoutRuleTestbedLevel
## C-01 single-mechanic testbed (levels/sandbox_rules/test_checkout_rule/test_checkout_rule.tscn):
##   - Pick up RoomKey3D (room_304) -> CHECKED_IN
##   - Normal checkout: drop key in CheckoutDesk3D copper tray + ring CheckoutBell3D -> CLOSED
##   - VIP exploit: while CHECKED_IN, open East VIP Archive door (VIP_RESIDENT_ONLY) to take ledger
##   - Fire-escape breach: cross South EMERGENCY_WINDOW while CHECKED_IN -> BREACHED,
##     all affiliated doors slam locked with red brass lamps
##   - Anti-softlock: wire TelegraphReset3D in South Alley (2.0s) -> IDLE (+debt_c01), doors unlock

var root: Node3D
var player: ShoulderPlayer3D
var checkout_rule: CheckoutRule
var vip_ledger_taken := false
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "checkout_rule_testbed",
		"title": "C-01 Checkout Rule Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_pick_key", "how": "E 拾取 304 房钥", "source_id": "chk_key_room_304", "condition": "开局 IDLE", "effect": "进入 CHECKED_IN 在住态，东侧 VIP 暗门开启", "dialogue_id": "dlg_key_picked"},
			{"id": "trg_drop_key", "how": "E 丢入前台铜盘", "source_id": "chk_tray_inn", "condition": "手持房钥", "effect": "房钥落盘，铜盘指示灯转绿", "dialogue_id": ""},
			{"id": "trg_ring_bell", "how": "E 摇响退房铜铃", "source_id": "chk_bell_inn", "condition": "房钥已全入盘", "effect": "事务闭环 CLOSED，解除全部联营门反锁", "dialogue_id": "dlg_checkout_closed"},
			{"id": "trg_fire_window", "how": "翻越火警逃生窗", "source_id": "fire_escape_window", "condition": "CHECKED_IN 未退房", "effect": "立刻触发 BREACHED，全楼联营门红灯反锁", "dialogue_id": "dlg_breached"},
			{"id": "trg_telegraph", "how": "E 街角电报亭发报", "source_id": "chk_telegraph_inn", "condition": "BREACHED 反锁态", "effect": "2 秒后破产强制销号回到 IDLE（+debt_c01），联营门解封", "dialogue_id": "dlg_telegraph_done"},
			{"id": "trg_vip_ledger", "how": "E 拿取 VIP 账册", "source_id": "vip_ledger", "condition": "CHECKED_IN 开启 VIP 暗门后", "effect": "获得隐藏手账", "dialogue_id": "dlg_vip_ledger"},
			{"id": "trg_reset", "how": "E 复位铃", "source_id": "reset_bell", "condition": "任何时候", "effect": "重置 C-01 全部状态与房钥", "dialogue_id": ""},
		],
		"dialogues": [
			{"id": "dlg_key_picked", "speaker": "", "text_zh": "拿到了 304 室铜钥。离开前记得还回前台铜盘并摇铃。", "text_en": "Got the Room 304 brass key. Drop it in the tray and ring the bell before leaving."},
			{"id": "dlg_checkout_closed", "speaker": "", "text_zh": "叮铃——退房手续已闭环，联营门禁全部放行。", "text_en": "Ding—checkout closed. All affiliated doors remain clear."},
			{"id": "dlg_breached", "speaker": "", "text_zh": "咔哒！未办退房擅自翻窗，全楼联营门扉已红灯反锁！", "text_en": "Click! Escaped without checkout—every affiliated door just slammed red!"},
			{"id": "dlg_telegraph_done", "speaker": "", "text_zh": "破产销号急电已回执。联营门锁弹开，但账本记了一笔赤字。", "text_en": "Bankruptcy wire confirmed. Affiliated locks released, at a cost on the ledger."},
			{"id": "dlg_vip_ledger", "speaker": "", "text_zh": "趁在住权限拿到了 VIP 密档手账。", "text_en": "Claimed the VIP archive ledger while still checked in."},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("f5d799"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("C-01 测试关 · E 交互 · F2 规则蓝图 · F3 实时读数", "C-01 Testbed · E interact · F2 blueprint · F3 readout"), 5.0)

func _on_world_rules_attached() -> void:
	checkout_rule = world_rules.system("C-01") as CheckoutRule
	if checkout_rule == null:
		push_error("checkout_rule_testbed: C-01 did not wake")
		return
	checkout_rule.key_picked.connect(_on_key_picked)
	checkout_rule.transaction_breached.connect(_on_breached)
	checkout_rule.bell_rung.connect(_on_bell_rung)
	checkout_rule.telegraph_reset_completed.connect(_on_telegraph_done)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	match action_id:
		"chk_reset":
			reset_testbed()
			return
		"chk_vip_ledger":
			take_vip_ledger()
			return
	if not ctx.get("handled_by_rules", false) and checkout_rule != null and checkout_rule.handle_action(action_id):
		world_rules.step(0.0)
		runtime.refresh_interactions()

func reset_testbed() -> void:
	if checkout_rule != null:
		checkout_rule.reset_all()
	vip_ledger_taken = false
	_exit_reached = false
	unlocked_flags.erase("vip_ledger_taken")
	var ledger := root.get_node_or_null("Rooms/VipArchive/VipLedger") as Node3D
	if ledger != null:
		ledger.visible = true
	if is_instance_valid(player):
		player.global_position = Vector3(4.5, 0.0, 5.2)
	world_rules.forget_saved()
	world_rules.step(0.0)
	runtime.refresh_interactions()

func take_vip_ledger() -> bool:
	if vip_ledger_taken:
		return true
	vip_ledger_taken = true
	unlocked_flags["vip_ledger_taken"] = true
	var ledger := root.get_node_or_null("Rooms/VipArchive/VipLedger") as Node3D
	if ledger != null:
		ledger.visible = false
	play_dialogue("dlg_vip_ledger")
	runtime.refresh_interactions()
	return true

func _on_key_picked(_hotel: String, _kid: String) -> void:
	play_dialogue("dlg_key_picked")
	runtime.refresh_interactions()

func _on_breached(_hotel: String) -> void:
	play_dialogue("dlg_breached")
	runtime.refresh_interactions()

func _on_bell_rung(_hotel: String, success: bool) -> void:
	if success:
		play_dialogue("dlg_checkout_closed")
	else:
		runtime.toast(R18n.pick("铜盘里还没放房钥！先把钥匙丢进铜盘再摇铃。", "No key in the tray yet! Drop the room key first."), 3.0)
	runtime.refresh_interactions()

func _on_telegraph_done(_hotel: String) -> void:
	play_dialogue("dlg_telegraph_done")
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
		if p.z < -0.5 or (p.x > 10.3 and p.z > 8.5):
			_exit_reached = true
			runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout) and checkout_rule != null:
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	var lines := PackedStringArray([
		"C-01 inn: state=%s (%s) · open=%s · locked=%s" % [
			checkout_rule.hotel_state_name("inn"),
			str(f.get("checkout_state_inn", 0)),
			str(f.get("checkout_open_inn", false)),
			str(f.get("affiliated_locked_inn", false)),
		],
		"keys_returned=%s · pending=%s · debt_c01=%s · vip_ledger=%s" % [
			str(f.get("keys_returned_inn", false)),
			str(f.get("checkout_pending", false)),
			str(f.get("debt_c01", 0)),
			"taken" if vip_ledger_taken else "-",
		],
	])
	return "\n".join(lines)
