extends SceneTree
## Headless regression test for BroadsheetStack + NewspaperInspectionBridge + Rule I-03 lamp verification.
## Run:
##   godot --headless --path . --audio-driver Dummy --fixed-fps 60 \
##     --script res://tests/interactables/test_broadsheet_stack.gd -- --no-mouse-capture --no-rule-save

const BroadsheetStackScene := preload("res://interactables/newspaper/broadsheet_stack/BroadsheetStack.tscn")
const BroadsheetStackScript := preload("res://interactables/newspaper/broadsheet_stack/BroadsheetStack.gd")
const TestScenePacked := preload("res://interactables/newspaper/broadsheet_stack/test_broadsheet_stack.tscn")
const BridgeScript := preload("res://framework/ui/NewspaperInspectionBridge.gd")
const ReaderScript := preload("res://framework/ui/NewspaperReaderOverlay.gd")

var _passed: int = 0
var _failed: int = 0


class MockSessionState extends RefCounted:
	var read_events: Array[Dictionary] = []
	var collected_ids: PackedStringArray = PackedStringArray()
	var verified_ids: Dictionary = {}

	func mark_page_read(issue_id: String, page_index: int, is_lit: bool) -> void:
		read_events.append({"issue_id": issue_id, "page": page_index, "lit": is_lit})

	func mark_collected(issue_id: String) -> void:
		collected_ids.append(issue_id)

	func mark_lamp_verified(issue_id: String, intensity: float) -> void:
		verified_ids[issue_id] = intensity

	func is_issue_verified(issue_id: String) -> bool:
		return verified_ids.has(issue_id)


func _initialize() -> void:
	call_deferred(&"_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % msg)


func _run_all() -> void:
	var guard := root.get_node_or_null("WindowFocusMouseGuard")
	if guard != null and guard.has_method("disable_mouse_capture"):
		guard.disable_mouse_capture()

	print("=== BroadsheetStack & NewspaperInspectionBridge Headless Tests ===")
	await _test_prefab_and_metadata()
	await _test_bridge_and_reader_flow()
	await _test_playable_scene_and_lamp_i03()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_prefab_and_metadata() -> void:
	print("\n[1] Prefab Instantiation & Metadata")
	var stack := BroadsheetStackScene.instantiate() as BroadsheetStackScript
	_assert(stack != null, "BroadsheetStack.tscn instantiates BroadsheetStack")
	root.add_child(stack)
	await process_frame

	_assert(stack.is_in_group(&"lightable"), "BroadsheetStack registers in &'lightable' group")
	var inter := stack.get_interactable()
	_assert(inter != null, "BroadsheetStack creates AcademyInteractable child")
	if inter != null:
		_assert(not inter.display_title().contains("[ID:"), "Resolved title without [ID: placeholder")
		_assert(not inter.verb_zh.contains("[ID:"), "Resolved verb without [ID: placeholder")

	var col := stack.find_children("*", "CollisionShape3D", true, false)
	_assert(not col.is_empty(), "BroadsheetStack builds collision shape")

	var issue := stack.get_issue()
	_assert(issue != null and issue.validate(), "Default issue_id resolves valid NewspaperIssueData")
	_assert(not stack.is_lamp_lit(), "Unlit by default")

	stack.on_lamp_light_changed(true, 0.72)
	_assert(stack.is_lamp_lit() and is_equal_approx(stack.get_lamp_intensity(), 0.72), "Lamp light callback updates lit state")
	stack.on_lamp_light_changed(false, 0.0)
	_assert(not stack.is_lamp_lit(), "Lamp off clears lit state")

	stack.queue_free()
	await process_frame


func _test_bridge_and_reader_flow() -> void:
	print("\n[2] Bridge, Reader Navigation, Session Duck-Typing & Stack Depletion")
	var holder := Node3D.new()
	root.add_child(holder)

	var stack := BroadsheetStackScene.instantiate() as BroadsheetStackScript
	stack.issue_id = "delayed_gazette_1922_094"
	stack.stack_sheets = 2
	holder.add_child(stack)

	var reader := ReaderScript.new()
	holder.add_child(reader)

	var session := MockSessionState.new()
	var bridge := BridgeScript.new()
	holder.add_child(bridge)
	bridge.bind(reader, null, session)

	await process_frame

	# Dark inspection: opens, flips page, does NOT verify under I-03
	var opened_dark: bool = bridge.inspect_prop(stack)
	_assert(opened_dark and bridge.is_reading(), "Bridge opens NewspaperReaderOverlay from BroadsheetStack")
	_assert(not bridge.is_issue_verified(stack.issue_id), "Dark inspection does not mark Rule I-03 verified")

	reader.next_page()
	var pages: PackedInt32Array = bridge.get_read_pages(stack.issue_id)
	_assert(pages.size() >= 2, "Bridge records page navigation (pages read: %d)" % pages.size())
	bridge.close_active()
	_assert(not bridge.is_reading(), "Bridge closes NewspaperReaderOverlay cleanly")

	# Lit inspection: verifies under Rule I-03 and notifies duck-typed session_state
	stack.on_lamp_light_changed(true, 0.85)
	_assert(bridge.inspect_prop(stack), "Bridge re-opens stack under lamp light")
	_assert(bridge.is_issue_verified(stack.issue_id), "Lit inspection marks issue Rule I-03 verified")
	_assert(session.is_issue_verified(stack.issue_id), "Duck-typed session_state receives mark_lamp_verified")

	# Take copies until depleted, then reset
	reader.take_requested.emit(stack.issue_id)
	_assert(stack.stack_sheets == 1 and bridge.is_issue_collected(stack.issue_id), "Take decrements stack_sheets and marks collected")
	_assert(not bridge.is_reading(), "Take closes reader modal")
	_assert(stack.take_copy(null) and stack.stack_sheets == 0, "Second take depletes stack to 0")
	_assert(not stack.visible and not stack.interact_enabled, "Depleted stack hides and disables interaction")

	stack.reset_stack(4)
	_assert(stack.visible and stack.interact_enabled and stack.stack_sheets == 4, "reset_stack restores visibility, interaction, and sheets")

	holder.queue_free()
	await process_frame


func _test_playable_scene_and_lamp_i03() -> void:
	print("\n[3] Playable F6 Scene & Live DeskLamp I-03 Integration")
	var level := TestScenePacked.instantiate()
	_assert(level != null, "test_broadsheet_stack.tscn instantiates cleanly")
	root.add_child(level)
	for _i in 6:
		await physics_frame

	var stack: BroadsheetStackScript = level.get_stack()
	var lamp: Node = level.get_lamp()
	var bridge: Node = level.get_bridge()
	_assert(stack != null and lamp != null and bridge != null, "Scene exposes stack, lamp, and bridge")

	# Lamp starts OFF -> dark read is unverified
	_assert(not lamp.is_on and not stack.is_lamp_lit(), "DeskLamp starts off; stack starts unlit")
	level._on_level_action("inspect_broadsheet", {})
	_assert(bridge.is_reading() and not bridge.is_issue_verified(stack.issue_id), "Action inspect_broadsheet opens reader unverified when dark")
	bridge.close_active()

	# Toggle DeskLamp ON -> physics rescan lights BroadsheetStack -> re-inspect verifies under I-03
	level._on_level_action("toggle_desk_lamp", {})
	for _i in 4:
		await physics_frame
	lamp.force_rescan()
	_assert(lamp.is_on and stack.is_lamp_lit(), "Turning on DeskLamp illuminates BroadsheetStack via &'lightable' raycast")

	level._on_level_action("inspect_broadsheet", {})
	_assert(bridge.is_reading() and bridge.is_issue_verified(stack.issue_id), "Inspecting under active DeskLamp verifies Rule I-03")
	bridge.close_active()

	level.queue_free()
	await process_frame
	await process_frame
