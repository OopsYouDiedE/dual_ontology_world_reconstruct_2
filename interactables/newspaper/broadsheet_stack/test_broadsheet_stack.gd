extends "res://interactables/InteractableTest.gd"
## Playable F6 test scene for BroadsheetStack + NewspaperInspectionBridge + DeskLamp I-03 verification.

const BroadsheetStackScript := preload("res://interactables/newspaper/broadsheet_stack/BroadsheetStack.gd")
const DeskLampScript := preload("res://interactables/lighting/desk_lamp/DeskLamp.gd")
const InspectionBridgeScript := preload("res://framework/ui/NewspaperInspectionBridge.gd")
const ReaderOverlayScript := preload("res://framework/ui/NewspaperReaderOverlay.gd")

@onready var _table: Node3D = $GridTable
@onready var _lamp: DeskLampScript = $DeskLamp
@onready var _stack: BroadsheetStackScript = $BroadsheetStack

var _reader: Node
var _bridge: Node


func define_level_manifest() -> Dictionary:
	return {
		"level_id": "test_broadsheet_stack",
		"title": "油印大报叠白模测试",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": true,
			"allow_lamp": false,
			"allow_stomp": false,
			"allow_teammate_call": false,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [],
		"dialogues": [],
	}


func _on_level_ready() -> void:
	_reader = ReaderOverlayScript.new()
	_reader.name = "NewspaperReaderOverlay"
	add_child(_reader)

	_bridge = InspectionBridgeScript.new()
	_bridge.name = "NewspaperInspectionBridge"
	add_child(_bridge)
	_bridge.bind(_reader, get_inventory())
	_bridge.inspection_started.connect(_on_inspection_started)
	_bridge.inspection_closed.connect(_on_inspection_closed)
	_bridge.issue_taken.connect(_on_issue_taken)

	_lamp.configure_interactable("toggle_desk_lamp", _lamp.title_key, _lamp.verb_key, "desk_lamp", true, Vector3(0.0, 0.28, 0.0))
	_lamp.lit_targets_changed.connect(_on_lit_targets_changed)
	_lamp.force_rescan()

	_update_hud()


func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"inspect_broadsheet":
			inspect_stack()
		"toggle_desk_lamp":
			toggle_lamp()


func inspect_stack() -> bool:
	var ok := bool(_bridge.inspect_prop(_stack))
	_update_hud()
	return ok


func toggle_lamp() -> void:
	_lamp.toggle()
	_lamp.force_rescan()
	_update_hud()


func get_bridge() -> Node:
	return _bridge


func get_stack() -> BroadsheetStackScript:
	return _stack


func get_lamp() -> DeskLampScript:
	return _lamp


func get_reader() -> Node:
	return _reader


func _on_inspection_started(_issue_id: String, _prop: Node, _is_lit: bool) -> void:
	_update_hud()


func _on_inspection_closed(_issue_id: String, _pages_read: int, _lamp_verified: bool) -> void:
	_update_hud()


func _on_issue_taken(_issue_id: String, _prop: Node) -> void:
	_update_hud()


func _on_lit_targets_changed(_lit_nodes: Array) -> void:
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(_status_label) or not is_instance_valid(_stack) or not is_instance_valid(_lamp):
		return
	var verified := is_instance_valid(_bridge) and bool(_bridge.is_issue_verified(_stack.issue_id))
	var lines: PackedStringArray = [
		"油印大报叠白模测试 (BroadsheetStack + Rule I-03 灯下核验)",
		"操作: [WASD] 移动 | 靠近报叠按 [E] 翻阅 | 靠近台灯按 [E] 开关 | [I] 背包 | [F4] 视角",
		"刊号: %s | 剩余份数: %d | 台灯照射: %s (%.2f) | I-03 核验: %s" % [
			_stack.issue_id,
			_stack.stack_sheets,
			"是" if _stack.is_lamp_lit() else "否",
			_stack.get_lamp_intensity(),
			"已核验" if verified else "未核验",
		],
	]
	_status_label.text = "\n".join(lines)
