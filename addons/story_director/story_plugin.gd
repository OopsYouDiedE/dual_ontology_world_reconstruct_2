@tool
extends EditorPlugin
## Story Director: the 「剧情」 dock (story_dock.gd) plus a debugger bridge so the dock can follow
## the running game's story state and push variables / cues back into it.

const Dock := preload("res://addons/story_director/story_dock.gd")
const Bridge := preload("res://addons/story_director/story_debugger.gd")

var dock: Node
var bridge: EditorDebuggerPlugin

func _enter_tree() -> void:
	dock = Dock.new()
	dock.name = "StoryDock"
	add_child(dock)
	dock.setup(self)
	add_control_to_bottom_panel(dock.root, "剧情")
	bridge = Bridge.new()
	bridge.dock = dock
	dock.bridge = bridge
	add_debugger_plugin(bridge)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--story-dock-capture="):
			_capture.call_deferred(arg.get_slice("=", 1))

## `--story-dock-capture=res://.runtime/x.png`: picture of the dock in the real editor, then quit
## (layout check by eye; nothing here runs while editing).
func _capture(path: String) -> void:
	var cap_path := "res://addons/archbuilder/ui_capture.gd"
	if not ResourceLoader.exists(cap_path):
		push_warning("story_director: ui_capture.gd not found, skipping capture")
		get_tree().quit()
		return
	var UiCapture = load(cap_path)
	for i in 90:
		await get_tree().process_frame
	UiCapture.raise_dock(dock.root)
	dock.set_var("watch.held", true)
	dock.set_var("hale.met", true)
	dock._show_menu.select(1)
	dock._dirty = true
	for i in 10:
		await get_tree().process_frame
	var it: TreeItem = dock._tree.get_root().get_first_child() if dock._tree.get_root() != null else null
	for n in 12:
		if it != null and it.get_metadata(0) == "ask_what":
			break
		it = it.get_next() if it != null else null
	if it != null:
		dock._tree.set_selected(it, 0)
	await UiCapture.shot(dock.root, path, 4)
	get_tree().quit()

func _exit_tree() -> void:
	if bridge != null:
		bridge.dock = null
		remove_debugger_plugin(bridge)
		bridge = null
	if is_instance_valid(dock):
		if is_instance_valid(dock.root):
			remove_control_from_bottom_panel(dock.root)
			dock.root.queue_free()
		dock.queue_free()
	dock = null
