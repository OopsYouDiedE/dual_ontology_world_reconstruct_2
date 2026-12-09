extends AcademyLevelBase
class_name GauntletCorridorM01C02B01Level
## Pack B Gauntlet 1 — M-01 × C-02 × B-01 (希尔伯特紫雾长廊):
##   1. Shift doorplates forward (`hilbert_shift:mist_hall:forward`): extrudes Secret Room 1,
##      bridges C-02 wainscot gap (`bridge_expression = "hilbert_room1_open_mist_hall"`), and
##      pushes `debt_m01 = 4` over B-01 `debt_limit = 4`, locking MainExitGate (`balance_liquidation`).
##   2. Start C-02 at auspicious plaque (`c02_start:mist_rail`), trace along the bridged wainscot
##      into the purple-mist ward (`ward_exempt_purple_ward = true`), and take the Ward Key
##      (`packb_take_ward_key`).
##   3. Return to the main corridor and revert doorplates (`hilbert_shift:mist_hall:revert`) to
##      zero `debt_m01` and lift B-01 liquidation, then unlock MainExitGate (`packb_m01_exit`).

signal gauntlet_cleared()

var root: Node3D
var player: ShoulderPlayer3D
var m01_rule: HilbertShiftRule
var c02_rule: WainscotChainRule
var b01_rule: BalanceRule

var has_ward_key := false
var cleared := false
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "gauntlet_corridor_m01_c02_b01",
		"title": "Gauntlet: M-01 x C-02 x B-01 Hilbert Purple Mist Corridor",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_shift_bridge", "how": "E 顺移宿舍门牌铜滑轨", "source_id": "m01_fwd_mist_hall", "condition": "顺移挤出 1 号密室", "effect": "补通 C-02 墙裙缺口，但 debt_m01=4 触碰 B-01 红线锁死主出口", "dialogue_id": "dlg_shifted"},
			{"id": "trg_ward_key", "how": "吉位起手扶墙穿过紫雾取钥", "source_id": "packb_ward_key_pedestal", "condition": "ward_exempt_purple_ward == true", "effect": "获得紫雾禁区铜钥", "dialogue_id": "dlg_key"},
			{"id": "trg_revert_exit", "how": "退回走廊逆移门牌核销赤字并通关", "source_id": "packb_m01_exit_door", "condition": "has_ward_key 且 not balance_liquidation", "effect": "主出口解锁通关", "dialogue_id": "dlg_cleared"},
		],
		"dialogues": [
			{"id": "dlg_shifted", "speaker": "", "text_zh": "1 号密室挤出并接通了墙裙缺口！但铜天平赤字已破红线，主出口落锁。", "text_en": "Room 1 extruded and bridged the wainscot gap—yet causal debt broke the brass scale limit!"},
			{"id": "dlg_key", "speaker": "", "text_zh": "拿到紫雾禁区铜钥！立刻退回主走廊，将门牌逆移归位核销赤字。", "text_en": "Ward Key secured! Retreat to the corridor and revert doorplates to clear causal debt."},
			{"id": "dlg_cleared", "speaker": "", "text_zh": "门牌归位平账，紫雾钥匙开启主出口——三规则试炼【希尔伯特紫雾长廊】通关！", "text_en": "Debt cleared and main exit unlocked—Hilbert Purple Mist Gauntlet cleared!"},
		],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	var plaque_font := UiStyle.make_font()
	for n in root.find_children("*", "Label3D", true, false):
		(n as Label3D).font = plaque_font
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("e6c884"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	runtime.toast(R18n.pick(
		"三规则试炼 1 · M-01×C-02×B-01 希尔伯特紫雾长廊：顺移补墙裙→扶墙取钥→逆移平账通关",
		"Tri-Rule Gauntlet 1 · M-01×C-02×B-01: Shift to bridge wainscot → trace into mist for key → revert debt to exit"), 6.0)

func _on_world_rules_attached() -> void:
	m01_rule = world_rules.system("M-01") as HilbertShiftRule
	c02_rule = world_rules.system("C-02") as WainscotChainRule
	b01_rule = world_rules.system("B-01") as BalanceRule
	if m01_rule != null:
		m01_rule.corridor_shifted.connect(func(_cid: String, off: int):
			if off > 0:
				play_dialogue("dlg_shifted")
				runtime.toast(R18n.pick("1 号密室已挤出 · C-02 墙裙已接通 · B-01 铜天平进入清算封锁！", "Room 1 extruded · Wainscot bridged · B-01 Liquidation active!"), 4.0)
			else:
				runtime.toast(R18n.pick("门牌归位合拢 · debt_m01 已核销 · 清算封锁解除！", "Doorplates reverted · debt_m01 cleared · Liquidation lifted!"), 4.0)
			runtime.refresh_interactions()
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "packb_take_ward_key":
		_handle_take_ward_key()
		return
	if action_id == "packb_m01_exit":
		_handle_exit()
		return
	if not ctx.get("handled_by_rules", false):
		if m01_rule != null and m01_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif c02_rule != null and c02_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()
		elif b01_rule != null and b01_rule.handle_action(action_id):
			world_rules.step(0.0)
			runtime.refresh_interactions()

func _handle_take_ward_key() -> void:
	if has_ward_key:
		return
	if not bool(world_rules.fact("ward_exempt_purple_ward", false)):
		runtime.toast(R18n.pick("必须保持吉位扶墙链进入紫雾禁区才能取走铜钥！", "Maintain the auspicious wainscot chain inside the mist ward to take the key!"), 3.5)
		return
	has_ward_key = true
	var key_mesh := root.get_node_or_null("Rooms/HilbertMistCorridor/WardKeyPedestal/KeyProp") as Node3D
	if key_mesh != null:
		key_mesh.visible = false
	play_dialogue("dlg_key")
	runtime.toast(R18n.pick("已拾取【紫雾禁区铜钥】！请退回走廊逆移门牌平账后开启主出口", "Ward Key acquired! Retreat to corridor, revert doorplates, and unlock the exit"), 4.5)
	runtime.refresh_interactions()

func _handle_exit() -> void:
	if bool(world_rules.fact("balance_liquidation", false)):
		runtime.toast(R18n.pick("B-01 铜天平清算封锁中！请先逆移门牌归位核销赤字。", "B-01 Liquidation lock active! Revert doorplates to clear causal debt first."), 3.5)
		return
	if not has_ward_key:
		runtime.toast(R18n.pick("主出口需要紫雾禁区铜钥！请顺移门牌并吉位扶墙入禁区取钥。", "Main exit requires the Purple Ward Brass Key!"), 3.5)
		return
	cleared = true
	play_dialogue("dlg_cleared")
	runtime.toast(R18n.pick("★ 通关成功！M-01 × C-02 × B-01 希尔伯特紫雾长廊试炼完成！", "★ CLEARED! M-01 × C-02 × B-01 Hilbert Purple Mist Gauntlet Complete!"), 6.0)
	gauntlet_cleared.emit()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(_delta: float) -> void:
	if _readout_on and is_instance_valid(_readout):
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "M-01 shift=%s room1=%s debt=%s\nC-02 chain=%s bridged=%s exempt=%s\nB-01 debt=%s/%s liq=%s | key=%s cleared=%s" % [
		str(f.get("hilbert_shift_mist_hall", 0)),
		str(f.get("hilbert_room1_open_mist_hall", false)),
		str(f.get("debt_m01", 0)),
		str(f.get("chain_active_mist_rail", false)),
		str(f.get("chain_bridged_mist_rail", false)),
		str(f.get("ward_exempt_purple_ward", false)),
		str(f.get("balance_debt", 0)),
		str(f.get("balance_limit", 4)),
		str(f.get("balance_liquidation", false)),
		str(has_ward_key),
		str(cleared),
	]
