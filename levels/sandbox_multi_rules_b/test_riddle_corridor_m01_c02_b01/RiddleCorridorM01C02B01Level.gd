extends AcademyLevelBase
class_name RiddleCorridorM01C02B01Level
## Riddle-style tri-rule prototype — M-01 × C-02 × B-01 (希尔伯特紫雾长廊 · 猜谜版).
## Zero walkthrough banners or step instructions: players discover the rules through
## encountering obstacles, reading three minimalist 1900 weird-tale brass plaques,
## probing anomalies, and watching physical feedback (purple-mist eviction flash,
## wainscot gap bridging, crimson iron portcullis slamming/rising, and brass double
## doors physically swinging open into a sunlit warm-white exit corridor).

signal riddle_cleared()

const PORTCULLIS_UP_Y := 2.38
const PORTCULLIS_DOWN_Y := 0.0
const DOOR_OPEN_RAD := 1.72

var root: Node3D
var player: ShoulderPlayer3D
var m01_rule: HilbertShiftRule
var c02_rule: WainscotChainRule
var b01_rule: BalanceRule

var has_ward_key := false
var doors_opened := false
var cleared := false
var breach_count := 0

var _key_pivot: Node3D
var _key_light: OmniLight3D
var _portcullis: Node3D
var _portcullis_col: CollisionShape3D
var _left_leaf: Node3D
var _right_leaf: Node3D
var _left_leaf_col: CollisionShape3D
var _right_leaf_col: CollisionShape3D
var _door_interactable: AcademyInteractable
var _flash_rect: ColorRect
var _flash_alpha := 0.0
var _door_open_t := 0.0
var _portcullis_y := PORTCULLIS_UP_Y
var _key_spin_t := 0.0
var _readout: Label
var _readout_on := false

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "riddle_corridor_m01_c02_b01",
		"title": "Riddle Prototype: M-01 x C-02 x B-01 Hilbert Purple Mist Corridor",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	if is_instance_valid(player):
		player.rotation.y = 0.0
		player.spawn_at(Vector3(8.4, 0.0, 3.0), -PI * 0.5)

	var plaque_font := UiStyle.make_font()
	for n in root.find_children("*", "Label3D", true, false):
		(n as Label3D).font = plaque_font

	var hall := root.get_node_or_null("Rooms/HilbertMistCorridor")
	if hall != null:
		_key_pivot = hall.get_node_or_null("WardKeyPedestal/KeyPivot") as Node3D
		_key_light = hall.get_node_or_null("WardKeyPedestal/KeyHaloLight") as OmniLight3D
		_portcullis = hall.get_node_or_null("IronPortcullis") as Node3D
		_portcullis_col = hall.get_node_or_null("IronPortcullis/PortcullisBody/Shape") as CollisionShape3D
		_left_leaf = hall.get_node_or_null("EastDoubleDoor/LeftLeafPivot") as Node3D
		_right_leaf = hall.get_node_or_null("EastDoubleDoor/RightLeafPivot") as Node3D
		_left_leaf_col = hall.get_node_or_null("EastDoubleDoor/LeftLeafPivot/DoorLeafBody/Shape") as CollisionShape3D
		_right_leaf_col = hall.get_node_or_null("EastDoubleDoor/RightLeafPivot/DoorLeafBody/Shape") as CollisionShape3D
		_door_interactable = hall.get_node_or_null("EastDoubleDoor/Interactable") as AcademyInteractable
		if _portcullis != null:
			_portcullis.position.y = PORTCULLIS_UP_Y
			_portcullis_y = PORTCULLIS_UP_Y
		if _portcullis_col != null:
			_portcullis_col.disabled = true

	# Fullscreen violet anomaly flash overlay for purple-mist eviction
	_flash_rect = ColorRect.new()
	_flash_rect.name = "MistEvictFlash"
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(0.58, 0.22, 0.85, 0.0)
	ui_layer.add_child(_flash_rect)

	# Debug readout (hidden by default; F3 toggles)
	_readout = Label.new()
	_readout.name = "RuleReadout"
	_readout.position = Vector2(18, 72)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("e6c884"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)

func _on_world_rules_attached() -> void:
	m01_rule = world_rules.system("M-01") as HilbertShiftRule
	c02_rule = world_rules.system("C-02") as WainscotChainRule
	b01_rule = world_rules.system("B-01") as BalanceRule
	if m01_rule != null:
		m01_rule.corridor_shifted.connect(func(_cid: String, _off: int):
			runtime.refresh_interactions()
		)
	if c02_rule != null and c02_rule.has_signal("ward_breached_signal"):
		c02_rule.ward_breached_signal.connect(func(_wid: String):
			breach_count += 1
			_flash_alpha = 0.72
			runtime.toast(R18n.pick("紫雾骤涌，将你推回长廊。", "Violet mist surges and throws you back into the hall."), 2.4)
		)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func get_level_player() -> Node3D:
	return player

func _on_level_action(action_id: String, ctx: Dictionary) -> void:
	if action_id == "riddle_take_ward_key":
		_handle_take_ward_key()
		return
	if action_id == "riddle_open_return_door":
		_handle_open_return_door()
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
		_flash_alpha = 0.55
		return
	has_ward_key = true
	if is_instance_valid(_key_pivot):
		_key_pivot.visible = false
	if is_instance_valid(_key_light):
		_key_light.visible = false
	var key_inter := root.get_node_or_null("Rooms/HilbertMistCorridor/WardKeyPedestal/Interactable") as AcademyInteractable
	if is_instance_valid(key_inter):
		key_inter.enabled = false
	runtime.toast(R18n.pick("已取得黄铜钥匙。", "Brass key taken."), 2.6)
	runtime.refresh_interactions()

func _handle_open_return_door() -> void:
	if doors_opened:
		return
	if bool(world_rules.fact("balance_liquidation", false)):
		runtime.toast(R18n.pick("赤红铁栅沉重落锁，纹丝不动。", "The crimson iron portcullis holds fast."), 2.6)
		return
	if not has_ward_key:
		runtime.toast(R18n.pick("黄铜门锁空着，缺一把钥匙。", "The brass lock is empty—it needs a key."), 2.6)
		return
	doors_opened = true
	if is_instance_valid(_left_leaf_col):
		_left_leaf_col.disabled = true
	if is_instance_valid(_right_leaf_col):
		_right_leaf_col.disabled = true
	if is_instance_valid(_door_interactable):
		_door_interactable.enabled = false
	runtime.refresh_interactions()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F3:
		_readout_on = not _readout_on
		if is_instance_valid(_readout):
			_readout.visible = _readout_on
		get_viewport().set_input_as_handled()
		return
	super._input(event)

func _process(delta: float) -> void:
	# 1) Floating rotating brass key in purple mist ward
	if is_instance_valid(_key_pivot) and _key_pivot.visible:
		_key_spin_t += delta
		_key_pivot.rotation.y = _key_spin_t * 1.45
		_key_pivot.position.y = 1.24 + sin(_key_spin_t * 2.4) * 0.08

	# 2) Purple-mist eviction flash decay
	if _flash_alpha > 0.0 and is_instance_valid(_flash_rect):
		_flash_alpha = maxf(0.0, _flash_alpha - delta * 1.25)
		_flash_rect.color = Color(0.62, 0.20, 0.90, _flash_alpha)

	# 3) Physical crimson iron portcullis driven by B-01 balance_liquidation
	if is_instance_valid(_portcullis) and world_rules != null:
		var liq := bool(world_rules.fact("balance_liquidation", false))
		var target_y := PORTCULLIS_DOWN_Y if liq else PORTCULLIS_UP_Y
		var speed := 6.8 if liq else 3.2
		_portcullis_y = move_toward(_portcullis_y, target_y, delta * speed)
		_portcullis.position.y = _portcullis_y
		if is_instance_valid(_portcullis_col):
			_portcullis_col.disabled = _portcullis_y > 1.8

	# 4) Grand brass double doors swinging outward into the warm-white exit corridor
	if doors_opened and _door_open_t < 1.0:
		_door_open_t = minf(1.0, _door_open_t + delta * 0.95)
		var ease_t := 1.0 - pow(1.0 - _door_open_t, 3.0)
		if is_instance_valid(_left_leaf):
			_left_leaf.rotation.y = DOOR_OPEN_RAD * ease_t
		if is_instance_valid(_right_leaf):
			_right_leaf.rotation.y = -DOOR_OPEN_RAD * ease_t

	# 5) Stride out past the open doors into the bright exit corridor to clear
	if doors_opened and not cleared and is_instance_valid(player):
		if player.global_position.x >= 15.6:
			cleared = true
			runtime.toast(R18n.pick("「账目两清 · 已离长廊」", "\"Accounts Settled · Corridor Left Behind\""), 5.0)
			riddle_cleared.emit()

	if _readout_on and is_instance_valid(_readout) and world_rules != null:
		_readout.position = Vector2(536.0 if _inspector_visible else 18.0, 72.0)
		_readout.text = readout_text()

func readout_text() -> String:
	var f := world_rules.facts
	return "M-01 shift=%s room1=%s debt=%s\nC-02 chain=%s bridged=%s exempt=%s breach=%d\nB-01 debt=%s/%s liq=%s | key=%s doors=%s cleared=%s" % [
		str(f.get("hilbert_shift_riddle_hall", 0)),
		str(f.get("hilbert_room1_open_riddle_hall", false)),
		str(f.get("debt_m01", 0)),
		str(f.get("chain_active_riddle_rail", false)),
		str(f.get("chain_bridged_riddle_rail", false)),
		str(f.get("ward_exempt_purple_ward", false)),
		breach_count,
		str(f.get("balance_debt", 0)),
		str(f.get("balance_limit", 4)),
		str(f.get("balance_liquidation", false)),
		str(has_ward_key),
		str(doors_opened),
		str(cleared),
	]
