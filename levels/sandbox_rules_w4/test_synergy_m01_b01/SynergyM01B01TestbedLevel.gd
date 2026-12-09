extends AcademyLevelBase
class_name SynergyM01B01TestbedLevel
## M-01 × B-01 synergy testbed (levels/sandbox_rules_w4/test_synergy_m01_b01/test_synergy_m01_b01.tscn):
##   - Shifting `dorm_b01` forward extrudes Room 1 and emits `debt_m01 = 4`, which flows directly
##     into B-01 BrassBalanceScale3D (`debt_limit = 4`) on the same tick, triggering `balance_liquidation`
##     and locking DormExitGate!
##   - Exiting Room 1 and reverting doorplates home (`hilbert_shift:dorm_b01:revert`) zeroes `debt_m01`,
##     lifting `balance_liquidation` and unlocking DormExitGate cleanly!

var root: Node3D
var player: ShoulderPlayer3D
var m01_rule: HilbertShiftRule
var b01_rule: BalanceRule
var _readout: Label
var _readout_on := false
var _exit_reached := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "synergy_m01_b01_testbed",
		"title": "Synergy M-01 x B-01 Testbed",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_extrude", "how": "E 顺移门牌挤出 1 号密室", "source_id": "m01_fwd_dorm_b01", "condition": "debt_per_shift=4 触发 B-01 清算", "effect": "balance_liquidation = true 封锁出口，进入密室取物", "dialogue_id": ""},
			{"id": "trg_revert", "how": "E 退回走廊逆移门牌归位平账", "source_id": "m01_rev_dorm_b01", "condition": "已离开 1 号密室", "effect": "debt_m01 归零，解除 B-01 清算并开启出口", "dialogue_id": "dlg_cleared"},
		],
		"dialogues": [
			{"id": "dlg_cleared", "speaker": "", "text_zh": "门牌归位合拢，铜天平赤字瞬间核销，清算封锁解除！", "text_en": "Doorplates reverted—causal debt cleared on the brass scale and liquidation lifted!"},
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
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("e6c884"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick("M-01 × B-01 联动关 · 顺移挤房触发清算封门，取物后退出密室逆移归位平账", "M-01 × B-01 Synergy · Shifting triggers liquidation; exit Room 1 and revert doorplates to clear debt"), 5.5)

func _on_world_rules_attached() -> void:
	m01_rule = world_rules.system("M-01") as HilbertShiftRule
	b01_rule = world_rules.system("B-01") as BalanceRule
	if m01_rule != null:
		m01_rule.corridor_shifted.connect(func(_cid: String, off: int):
			if off == 0:
				play_dialogue("dlg_cleared")
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if not ctx.get("handled_by_rules", false):
		if m01_rule != null and m01_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif b01_rule != null and b01_rule.handle_action(action_id):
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
	if not _exit_reached and is_instance_valid(player) and player.global_position.x > 12.3:
		_exit_reached = true
		runtime.toast(R18n.pick("已抵达安全出口——本关通关！", "Exit chamber reached—level cleared!"), 4.5)
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "M-01 shift=%s debt_m01=%s\nB-01 debt_total=%s/%s liq=%s" % [
		str(f.get("hilbert_shift_dorm_b01", 0)),
		str(f.get("debt_m01", 0)),
		str(f.get("balance_debt", 0)),
		str(f.get("balance_limit", 4)),
		str(f.get("balance_liquidation", false)),
	]
