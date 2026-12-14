extends Node
## Global window-focus guard & unified UI modal stack (UiModalStack) across the entire project.
## - Single authoritative `_input(event)` Escape arbitrator (`PROCESS_MODE_ALWAYS`).
## - UI panels always use a free pointer. A camera-only mode may retain mouse look.
##   interactive play remembers the look preference across menus, automation never captures.
## - Whenever the game window loses OS focus (Alt+Tab, clicking another window/monitor,
##   OS overlay), immediately releases MOUSE_MODE_CAPTURED / CONFINED back to
##   MOUSE_MODE_VISIBLE so Godot never hijacks the cursor while unfocused.

const Tuning := preload("res://gameplay/player/GameFeel.tres")

signal modal_stack_changed(has_active_modal: bool)

var window_focused := true
var _modal_stack: Array[Dictionary] = []
var _capture_blocked := false
var _look_requested := false


static func is_automated_launch(args: PackedStringArray) -> bool:
	for arg in args:
		if arg.get_slice("=", 0) in ["-s", "--script", "--headless", "--quit", "--quit-after",
				"--capture", "--no-mouse-capture", "--rogue-mcp-dir", "--exit-check"]:
			return true
	return false


func disable_mouse_capture() -> void:
	_capture_blocked = true
	set_mouse_look(false)


func set_mouse_look(enabled: bool) -> void:
	_look_requested = enabled and not _capture_blocked
	if not _look_requested:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func desired_mouse_mode(exploring: bool, available: bool) -> Input.MouseMode:
	return Input.MOUSE_MODE_CAPTURED if _look_requested and exploring and available else Input.MOUSE_MODE_VISIBLE


func sync_mouse_look(exploring: bool) -> void:
	var mode := desired_mouse_mode(exploring, can_capture_mouse())
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode


func _ready() -> void:
	Tuning.apply_primary_keys()
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _is_headless() or is_automated_launch(OS.get_cmdline_args() + OS.get_cmdline_user_args()):
		disable_mouse_capture()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var win := get_window()
	if win != null:
		window_focused = true if _is_headless() else win.has_focus()
		if not win.focus_exited.is_connected(_on_focus_lost):
			win.focus_exited.connect(_on_focus_lost)
		if not win.focus_entered.is_connected(_on_focus_gained):
			win.focus_entered.connect(_on_focus_gained)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_on_focus_lost()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_on_focus_gained()


func _process(_delta: float) -> void:
	_prune_invalid_modals()
	if _capture_blocked or _requires_pointer():
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if _is_headless():
		return
	var focused_now := window_focused and DisplayServer.window_is_focused()
	if not focused_now and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	_prune_invalid_modals()
	# Outside UI the secondary button belongs to gameplay (aim / free look).
	if event is InputEventMouseButton and _modal_stack.is_empty() and not get_viewport().gui_is_dragging():
		return
	var was_locked := Input.mouse_mode != Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var vp := get_viewport()
	if vp != null and vp.gui_is_dragging():
		vp.gui_cancel_drag()
		vp.set_input_as_handled()
		return
	if not _modal_stack.is_empty():
		var top: Dictionary = _modal_stack[_modal_stack.size() - 1]
		var opts: Dictionary = top.get("opts", {})
		if bool(opts.get("esc_closable", true)):
			var top_id: StringName = top["id"]
			var cb: Callable = top["close_cb"]
			if vp != null:
				vp.gui_release_focus()
			if cb.is_valid():
				cb.call()
			if has_modal_id(top_id):
				pop_modal(top_id)
			if vp != null:
				vp.gui_release_focus()
				vp.set_input_as_handled()
			return
		if vp != null:
			vp.set_input_as_handled()
		return

	if was_locked:
		set_mouse_look(false)
		if vp != null:
			vp.set_input_as_handled()


# ── UiModalStack API ─────────────────────────────────────────────────────────

func push_modal(id: Variant, close_cb: Callable = Callable(), opts: Dictionary = {}) -> void:
	_prune_invalid_modals()
	var modal_id := StringName(id)
	var was_empty := _modal_stack.is_empty()

	for i in range(_modal_stack.size() - 1, -1, -1):
		if _modal_stack[i]["id"] == modal_id:
			_modal_stack.remove_at(i)
			break

	_modal_stack.append({
		"id": modal_id,
		"close_cb": close_cb,
		"opts": opts.duplicate(true),
	})
	if _requires_pointer() and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if was_empty:
		modal_stack_changed.emit(true)


func pop_modal(id: Variant = &"") -> bool:
	_prune_invalid_modals()
	if _modal_stack.is_empty():
		return false

	var target_id := StringName(id)
	if target_id == &"":
		_modal_stack.pop_back()
	else:
		var found_idx := -1
		for i in range(_modal_stack.size() - 1, -1, -1):
			if _modal_stack[i]["id"] == target_id:
				found_idx = i
				break
		if found_idx == -1:
			return false
		_modal_stack.remove_at(found_idx)

	if _modal_stack.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		modal_stack_changed.emit(false)
	return true


func has_modal() -> bool:
	_prune_invalid_modals()
	return not _modal_stack.is_empty()


func has_modal_id(id: Variant) -> bool:
	_prune_invalid_modals()
	var target_id := StringName(id)
	for entry in _modal_stack:
		if entry["id"] == target_id:
			return true
	return false


func get_top_modal_id() -> StringName:
	_prune_invalid_modals()
	if _modal_stack.is_empty():
		return &""
	return _modal_stack[_modal_stack.size() - 1]["id"]


func is_top_modal(id: Variant) -> bool:
	return get_top_modal_id() == StringName(id)


func close_all() -> void:
	_prune_invalid_modals()
	var guard := 0
	while not _modal_stack.is_empty() and guard < 32:
		guard += 1
		var top: Dictionary = _modal_stack[_modal_stack.size() - 1]
		var top_id: StringName = top["id"]
		var cb: Callable = top["close_cb"]
		if cb.is_valid():
			cb.call()
		if has_modal_id(top_id):
			pop_modal(top_id)
	if not _modal_stack.is_empty():
		_modal_stack.clear()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		modal_stack_changed.emit(false)
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()


func can_capture_mouse() -> bool:
	_prune_invalid_modals()
	return not _capture_blocked and window_focused and is_game_window_focused(get_tree()) and not _requires_pointer()


func _requires_pointer() -> bool:
	if _modal_stack.is_empty():
		return false
	return _modal_stack.size() != 1 or not _modal_stack[0].opts.get("mouse_look", false)


func _prune_invalid_modals() -> void:
	if _modal_stack.is_empty():
		return
	var had_any := true
	for i in range(_modal_stack.size() - 1, -1, -1):
		var entry: Dictionary = _modal_stack[i]
		var cb: Callable = entry.get("close_cb", Callable())
		var opts: Dictionary = entry.get("opts", {})
		var entry_owner: Variant = opts.get("owner", null)
		var is_zombie := false
		if cb.is_null():
			# Entries without a close_cb cannot be closed via callback; prune unless backed by a live in-tree owner or explicitly esc_closable.
			if entry_owner != null:
				is_zombie = (not is_instance_valid(entry_owner)) or (entry_owner is Node and not (entry_owner as Node).is_inside_tree())
			elif not bool(opts.get("esc_closable", true)):
				is_zombie = true
			else:
				is_zombie = true
		elif not cb.is_valid():
			is_zombie = true
		else:
			var target: Object = cb.get_object()
			if target != null and (not is_instance_valid(target) or (target is Node and not (target as Node).is_inside_tree())):
				is_zombie = true
		if is_zombie:
			_modal_stack.remove_at(i)
	if had_any and _modal_stack.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		modal_stack_changed.emit(false)


func _on_focus_lost() -> void:
	window_focused = false
	set_mouse_look(false)


func _on_focus_gained() -> void:
	window_focused = true


static func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower() == "headless"


static func is_game_window_focused(tree: SceneTree = null) -> bool:
	if _is_headless():
		if tree != null and tree.root != null:
			var guard := tree.root.get_node_or_null("WindowFocusMouseGuard")
			if guard != null:
				return bool(guard.get("window_focused"))
		return true
	return DisplayServer.window_is_focused()
