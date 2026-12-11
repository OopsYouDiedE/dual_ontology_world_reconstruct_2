@tool
extends EditorPlugin
## Story Director: native Godot 4.8 EditorDock ("剧情") plus a debugger bridge so the dock can
## dock on bottom, side, or floating windows and adapt its split direction automatically.

const Dock := preload("res://addons/story_director/story_dock.gd")
const Bridge := preload("res://addons/story_director/story_debugger.gd")


class StoryEditorDock extends EditorDock:
	var owner_dock: Node

	func _update_layout_and_slot(layout: int, _slot: int) -> void:
		if is_instance_valid(owner_dock) and owner_dock.has_method("set_dock_layout"):
			owner_dock.set_dock_layout(layout)


var dock: Node
var editor_dock: StoryEditorDock
var bridge: EditorDebuggerPlugin
var _ctx_card: VBoxContainer

func _enter_tree() -> void:
	dock = Dock.new()
	dock.name = "StoryDock"
	add_child(dock)
	dock.setup(self)

	editor_dock = StoryEditorDock.new()
	editor_dock.name = "StoryDirectorDock"
	editor_dock.owner_dock = dock
	editor_dock.title = "剧情"
	editor_dock.layout_key = "StoryDirector"
	editor_dock.icon_name = &"Script"
	editor_dock.default_slot = EditorDock.DOCK_SLOT_BOTTOM
	editor_dock.available_layouts = EditorDock.DOCK_LAYOUT_ALL
	var sc := Shortcut.new()
	var ev := InputEventKey.new()
	ev.keycode = KEY_3
	ev.alt_pressed = true
	sc.events = [ev]
	editor_dock.dock_shortcut = sc
	editor_dock.add_child(dock.root)
	add_dock(editor_dock)

	bridge = Bridge.new()
	bridge.dock = dock
	dock.bridge = bridge
	add_debugger_plugin(bridge)
	_register_context_card.call_deferred()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--story-dock-capture="):
			_capture.call_deferred(arg.get_slice("=", 1))

## `--story-dock-capture=res://.runtime/x.png`: picture of the dock in the real editor, then quit.
func _capture(path: String) -> void:
	var cap_path := "res://addons/archbuilder/ui_capture.gd"
	if not ResourceLoader.exists(cap_path):
		push_warning("story_director: ui_capture.gd not found, skipping capture")
		get_tree().quit()
		return
	var UiCapture = load(cap_path)
	for i in 90:
		await get_tree().process_frame
	if is_instance_valid(editor_dock):
		editor_dock.make_visible()
	else:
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
	var base := EditorInterface.get_base_control()
	if is_instance_valid(base) and base.has_meta(&"academy_context_dock"):
		var host = base.get_meta(&"academy_context_dock")
		if is_instance_valid(host) and host.has_method("unregister_provider"):
			host.unregister_provider("story")
	if is_instance_valid(_ctx_card):
		_ctx_card.queue_free()
	_ctx_card = null
	if bridge != null:
		bridge.dock = null
		remove_debugger_plugin(bridge)
		bridge = null
	if is_instance_valid(editor_dock):
		remove_dock(editor_dock)
		editor_dock.queue_free()
	editor_dock = null
	if is_instance_valid(dock):
		dock.queue_free()
	dock = null


func _register_context_card() -> void:
	var base := EditorInterface.get_base_control()
	if not is_instance_valid(base) or not base.has_meta(&"academy_context_dock"):
		return
	var host = base.get_meta(&"academy_context_dock")
	if not is_instance_valid(host) or not host.has_method("register_provider"):
		return
	_ctx_card = VBoxContainer.new()
	_ctx_card.name = "StoryContextCard"
	_ctx_card.add_theme_constant_override("separation", 6)
	var lbl := Label.new()
	lbl.text = "当前选中剧情/事件触发节点。完整 Cue 树与变量调试器可在「剧情」面板查看（支持拖到侧栏或浮动窗口）。"
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ctx_card.add_child(lbl)
	var open_btn := Button.new()
	open_btn.text = "打开「剧情」完整调试器"
	open_btn.pressed.connect(func():
		if is_instance_valid(editor_dock):
			editor_dock.make_visible())
	_ctx_card.add_child(open_btn)
	host.register_provider({
		"id": "story",
		"title": "剧情",
		"control": _ctx_card,
		"priority": 80,
		"matcher": func(n: Node) -> bool:
			if not is_instance_valid(n):
				return false
			if n.is_in_group(&"story_node") or n.get("cue_id") != null or n.get("story_cue") != null:
				return true
			var scr := n.get_script()
			var sname := str(scr.get_global_name()) if scr is Script else ""
			return sname == "LevelEventAction" or sname == "StoryDirector"
	})
