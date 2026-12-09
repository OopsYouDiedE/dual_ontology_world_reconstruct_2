extends Node
## Global window-focus guard for mouse capture across the entire project.
## Whenever the game window loses OS focus (Alt+Tab, clicking another window/monitor,
## OS overlay), immediately releases MOUSE_MODE_CAPTURED / CONFINED back to
## MOUSE_MODE_VISIBLE so Godot never hijacks the cursor while unfocused.

var window_focused := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	if _is_headless():
		return
	var focused_now := window_focused and DisplayServer.window_is_focused()
	if not focused_now and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_focus_lost() -> void:
	window_focused = false
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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
