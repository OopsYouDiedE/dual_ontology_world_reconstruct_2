@tool
extends RefCounted
## Pictures of the plugin's own panels, cut from the real editor window. Only the
## `--archbuilder-editor-capture=…,ui` tour uses this (to check layouts by eye); nothing here
## runs while editing.

## Save what `control` shows right now (its visible rectangle, plus `margin` px around it).
static func shot(control: Control, path: String, margin := 0) -> Error:
	if not is_instance_valid(control):
		return ERR_INVALID_PARAMETER
	var tree := control.get_tree()
	if tree == null:
		return ERR_UNAVAILABLE
	for i in 4:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	if not is_instance_valid(control):
		return ERR_INVALID_PARAMETER
	var base := EditorInterface.get_base_control()
	var vp := base.get_viewport() if is_instance_valid(base) else null
	if vp == null:
		return ERR_UNAVAILABLE
	var tex := vp.get_texture()
	if tex == null:
		return ERR_UNAVAILABLE
	var img := tex.get_image()
	if img == null:
		return ERR_UNAVAILABLE
	var rect := Rect2i(control.get_global_rect()).grow(margin).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rect.size.x <= 0 or rect.size.y <= 0:
		return ERR_INVALID_PARAMETER
	img = img.get_region(rect)
	img.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	return img.save_png(ProjectSettings.globalize_path(path))

## Bring a dock page (a control that may sit inside wrappers) to the front of its tab bar.
static func raise_dock(page: Control) -> void:
	var n: Node = page
	while n != null and n.get_parent() != null and not (n.get_parent() is TabContainer):
		n = n.get_parent()
	if n != null and n.get_parent() is TabContainer:
		(n.get_parent() as TabContainer).current_tab = n.get_index()

## Scroll a ScrollContainer so that `target` (one of its descendants) is at the top.
static func scroll_to(scroll: ScrollContainer, target: Control) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(target):
		return
	scroll.scroll_vertical = int(target.get_global_rect().position.y - scroll.get_global_rect().position.y + scroll.scroll_vertical)
