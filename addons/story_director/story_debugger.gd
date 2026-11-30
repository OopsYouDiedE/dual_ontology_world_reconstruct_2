@tool
extends EditorDebuggerPlugin
## Editor side of the live link (game side: StoryEngine.attach_debugger). The running game sends
## `story:state` [state dict, recent cue ids] whenever its story state changes; the dock sends
## `story:set` [key, value] · `story:fire` [cue id] · `story:clock` [minutes] · `story:pull` [].

var dock: Node

func _has_capture(capture: String) -> bool:
	return capture == "story"

func _capture(message: String, data: Array, _session_id: int) -> bool:
	if message == "story:state" and dock != null:
		dock.on_live_state(data[0] if data.size() > 0 else {}, data[1] if data.size() > 1 else [])
		return true
	return false

func live() -> bool:
	for s in get_sessions():
		if s.is_active():
			return true
	return false

func send(message: String, data: Array) -> void:
	for s in get_sessions():
		if s.is_active():
			s.send_message("story:" + message, data)
