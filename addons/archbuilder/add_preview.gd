@tool
extends VBoxContainer
## What is about to be added, shown before it is added: a slow turntable render of the real
## node (made by the same factory the add uses, so it is exactly what lands in the scene),
## its name, its footprint in metres and a line or two on what it is for.
##
##   var preview := AddPreview.new()
##   preview.show_subject(node, "墙", "一段直墙：拖两端手柄改长度和方向。")   # takes the node
##   preview.outline()   -> footprint on the plan, relative to the node's origin (for a ghost)
##   preview.clear()
##
## The node lives under a LevelStructure3D inside the preview's own world, so structure
## pieces build as they do in a level; it never enters the edited scene.

const ToolTheme := preload("res://world/building/ToolTheme.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")

## Height of the render in pixels at editor scale 1.
const VIEW_HEIGHT := 150
## Camera elevation (degrees) and how far the subject swings either side of its 3/4 view.
const ELEVATION := 24.0
const VIEW_SWING := 38.0
const BASE_YAW := -28.0

var title_label: Label
var size_label: Label
var text_label: Label
var _container: SubViewportContainer
var _viewport: SubViewport
var _stage: Node3D
var _pivot: Node3D
var _camera: Camera3D
var _empty: Label
var _subject: Node3D
var _box := AABB()
var _settle := 0
var _time := 0.0

func _init() -> void:
	add_theme_constant_override("separation", 4)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", ToolTheme.box(ToolTheme.BG, 6, Vector4.ZERO, 1))
	frame.custom_minimum_size = Vector2(0, VIEW_HEIGHT * (EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0))
	add_child(frame)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_container.add_child(_viewport)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.78, 0.8, 0.86)
	env.environment.ambient_light_energy = 0.9
	_viewport.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48, 36, 0)
	key.light_energy = 1.1
	_viewport.add_child(key)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	_viewport.add_child(_camera)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	_stage = Structure.new()
	_stage.name = "PreviewStage"
	_pivot.add_child(_stage)
	_empty = Label.new()
	_empty.text = "单击一项，先在这里看看它"
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty.add_theme_color_override("font_color", ToolTheme.MUTED)
	frame.add_child(_empty)
	var head := HBoxContainer.new()
	add_child(head)
	title_label = Label.new()
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title_label)
	size_label = Label.new()
	size_label.add_theme_color_override("font_color", ToolTheme.MUTED)
	head.add_child(size_label)
	text_label = Label.new()
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.max_lines_visible = 3
	text_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text_label.add_theme_color_override("font_color", ToolTheme.MUTED)
	text_label.custom_minimum_size = Vector2(120, 0)
	add_child(text_label)
	clear()

func has_subject() -> bool:
	return is_instance_valid(_subject)

func subject() -> Node3D:
	return _subject if has_subject() else null

## Show `node` (the preview takes it and frees it when replaced). `what` is the hint text;
## the tooltip keeps the whole of it when three lines are not enough.
func show_subject(node: Node3D, title: String, what: String) -> void:
	_drop()
	title_label.text = title
	title_label.get_parent().show()
	title_label.tooltip_text = title
	text_label.text = what
	text_label.tooltip_text = what
	text_label.visible = what != ""
	if node == null:
		size_label.text = ""
		_empty.text = "这一项没有可预览的形体"
		_empty.show()
		return
	_subject = node
	_subject.position = Vector3.ZERO
	_stage.add_child(_subject)
	_empty.hide()
	_hide_editor_tags()
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	# Pieces build their meshes over the next frames: keep reframing until they settle.
	_settle = 12
	_frame()

## Floating editor tags ("EditorTag" on triggers, "EnvTag" on field pieces) name the node and are
## a few pixels tall here; they would also count into the size read-out. Pieces rebuild their
## generated children over the first frames, so this runs on every settling frame.
func _hide_editor_tags() -> void:
	if has_subject():
		for l in _subject.find_children("*", "Label3D", true, false):
			if str(l.name) in ["EditorTag", "EnvTag"] or str(l.text).begins_with("@"):
				l.hide()

func clear() -> void:
	_drop()
	title_label.text = ""
	title_label.get_parent().hide()
	size_label.text = ""
	text_label.text = ""
	text_label.hide()
	_empty.text = "单击一项，先在这里看看它"
	_empty.show()

func _drop() -> void:
	if has_subject():
		var p := _subject.get_parent()
		if p != null:
			p.remove_child(_subject)
		_subject.queue_free()
	_subject = null
	_box = AABB()
	size_label.text = ""
	if _viewport != null:
		# One more render so the emptied scene replaces the last frame of the old subject.
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

## Footprint of the subject on the plan, relative to its origin (X right, Z down), as the
## piece draws itself in the 2D tab when it can, else the rectangle under its bounds.
func outline() -> PackedVector2Array:
	if not has_subject():
		return PackedVector2Array()
	if _subject.has_method("plan_outline") and not (_subject.has_method("plan_open_path") and _subject.plan_open_path()):
		var pts: PackedVector2Array = _subject.plan_outline()
		if pts.size() >= 3:
			# Pieces report plan points in their parent's space; the turntable shifts the subject.
			var shift := Vector2(_subject.position.x, _subject.position.z)
			for i in pts.size():
				pts[i] -= shift
			return pts
	var b := _bounds()
	if b.size.x < 0.05 and b.size.z < 0.05:
		b = AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0, 0.5))
	return PackedVector2Array([Vector2(b.position.x, b.position.z), Vector2(b.end.x, b.position.z),
		Vector2(b.end.x, b.end.z), Vector2(b.position.x, b.end.z)])

## Bounds of everything visible in the subject, in the subject's own space.
func _bounds() -> AABB:
	var box := AABB()
	var first := true
	if not has_subject() or absf(_subject.global_transform.basis.determinant()) < 1e-6:
		return box
	var inv := _subject.global_transform.affine_inverse()
	for vi in _subject.find_children("*", "VisualInstance3D", true, false) + [_subject]:
		if not (vi is VisualInstance3D) or vi is Light3D or not vi.is_visible_in_tree():
			continue
		var b: AABB = (inv * (vi as VisualInstance3D).global_transform) * (vi as VisualInstance3D).get_aabb()
		if b.size == Vector3.ZERO:
			continue
		box = b if first else box.merge(b)
		first = false
	return box

func _frame() -> void:
	var b := _bounds()
	if b == _box:
		return
	_box = b
	if b.size == Vector3.ZERO:
		size_label.text = ""
		b = AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	else:
		size_label.text = "%s × %s × %s m" % [_metres(b.size.x), _metres(b.size.z), _metres(b.size.y)]
		size_label.tooltip_text = "宽 × 深 × 高"
	# Swing +-VIEW_SWING about the middle of the subject, seen from a little above, and back the
	# camera off just far enough that every corner of the bounds stays inside the frame all along.
	_subject.position = -b.get_center()
	var dir := Vector3(0, sin(deg_to_rad(ELEVATION)), cos(deg_to_rad(ELEVATION)))
	_camera.position = dir * 10.0
	_camera.look_at(Vector3.ZERO)
	var right := _camera.global_transform.basis.x
	var up := _camera.global_transform.basis.y
	var aspect := maxf(0.5, float(_viewport.size.x) / maxf(1.0, float(_viewport.size.y)))
	var tv := tan(deg_to_rad(_camera.fov * 0.5)) * 0.9
	var th := tv * aspect
	var dist := 0.5
	for step in 9:
		var spin := Basis(Vector3.UP, deg_to_rad(BASE_YAW - VIEW_SWING + 2.0 * VIEW_SWING * step / 8.0))
		for k in 8:
			var corner: Vector3 = spin * (b.position + b.size * Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1) - b.get_center())
			var along := corner.dot(dir)
			dist = maxf(dist, maxf(absf(corner.dot(right)) / th, absf(corner.dot(up)) / tv) + along)
	_camera.position = dir * dist
	_camera.look_at(Vector3.ZERO)
	_camera.near = maxf(0.02, dist - b.size.length())
	_camera.far = dist + b.size.length() * 2.0

## Where the subject's bounds land in the render, as fractions of the viewport (for the tour's fit check).
func screen_extent() -> Rect2:
	if not has_subject() or _box.size == Vector3.ZERO or _viewport.size.x <= 0 or _viewport.size.y <= 0:
		return Rect2()
	var size := Vector2(_viewport.size)
	var box := Rect2()
	var first := true
	for i in 8:
		var corner: Vector3 = _subject.global_transform * (_box.position + _box.size * Vector3(i & 1, (i >> 1) & 1, (i >> 2) & 1))
		var q := _camera.unproject_position(corner) / size
		box = Rect2(q, Vector2.ZERO) if first else box.expand(q)
		first = false
	return box

static func _metres(v: float) -> String:
	return ("%.2f" % v).trim_suffix("0").trim_suffix("0").trim_suffix(".")

func _process(delta: float) -> void:
	if not has_subject() or not is_visible_in_tree():
		return
	_time += delta
	_pivot.rotation.y = deg_to_rad(BASE_YAW) + deg_to_rad(VIEW_SWING) * sin(_time * 0.7)
	if _settle > 0:
		_settle -= 1
		_hide_editor_tags()
		_frame()
		if _settle == 0 and _box.size == Vector3.ZERO:
			_empty.text = "它本身没有形体，只在运行时起作用（见下面的说明）"
			_empty.show()
