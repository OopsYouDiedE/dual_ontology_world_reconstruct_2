@tool
class_name BroadsheetStack
extends "res://interactables/InteractablePropBase.gd"
## Physical 3D broadsheet newspaper stack interactable.
## Participates in DeskLamp's &"lightable" protocol for Rule I-03 lamp-light verification
## and resolves issues through NewspaperCatalog (or an optional duck-typed archive loader).

signal inspected(issue_id: String, lit_verified: bool)
signal taken(issue_id: String)
signal lamp_lit_changed(is_lit: bool, intensity: float)

const _NewspaperCatalog := preload("res://framework/documents/NewspaperCatalog.gd")

const LIGHTABLE_GROUP: StringName = &"lightable"
const META_LIT: StringName = &"lit_by_lamp"
const META_INTENSITY: StringName = &"lit_intensity"
const MIN_SHEETS: int = 1
const MAX_SHEETS: int = 24
const SHEET_THICKNESS_M: float = 0.006
const SHEET_WIDTH_M: float = 0.36
const SHEET_DEPTH_M: float = 0.26

@export var issue_id: String = "imperial_times_1922_4812":
	set(value):
		issue_id = value.strip_edges()
		if is_node_ready():
			_sync_issue_label()

@export_range(1, 24, 1) var stack_sheets: int = 6:
	set(value):
		stack_sheets = clampi(value, 0, MAX_SHEETS)
		if is_node_ready():
			_rebuild_stack_geometry()

@export var allow_take: bool = true
@export var requires_lamp_verification: bool = true
@export_range(0.0, 1.0, 0.01) var min_lamp_intensity: float = 0.05

var archive_loader: Object = null

var _is_lit: bool = false
var _lamp_intensity: float = 0.0
var _visual_root: Node3D
var _stack_body: StaticBody3D
var _stack_col: CollisionShape3D
var _sheets_container: Node3D
var _lit_pip_mat: StandardMaterial3D


func _init() -> void:
	prop_material = &"paper"
	enable_hover_lift = true
	action_id = "inspect_broadsheet"
	title_zh = "油印大报叠"
	title_en = "Broadsheet Stack"
	verb_zh = "翻阅"
	verb_en = "Read"
	anchor_offset = Vector3(0.0, 0.14, 0.0)


func _ready() -> void:
	if not is_in_group(LIGHTABLE_GROUP):
		add_to_group(LIGHTABLE_GROUP)
	set_meta(&"light_sample_offset", Vector3(0.0, 0.05, 0.0))
	super._ready()
	_sync_issue_label()
	_refresh_lit_indicator()


func _build_visuals() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	_stack_body = StaticBody3D.new()
	_stack_body.name = "StackCollision"
	_stack_body.set_meta(&"whitebox_preserve", true)
	_stack_col = CollisionShape3D.new()
	_stack_col.name = "Col"
	_stack_col.shape = BoxShape3D.new()
	_stack_body.add_child(_stack_col)
	_visual_root.add_child(_stack_body)

	_sheets_container = Node3D.new()
	_sheets_container.name = "Sheets"
	_visual_root.add_child(_sheets_container)

	_lit_pip_mat = _make_mat(Finish.signboard, 0.0, 0.05, 0.45)
	_rebuild_stack_geometry()


func _rebuild_stack_geometry() -> void:
	if not is_instance_valid(_sheets_container):
		return
	for child in _sheets_container.get_children():
		child.queue_free()

	var visible_sheets := maxi(stack_sheets, 1)
	var total_h := maxf(float(visible_sheets) * SHEET_THICKNESS_M, 0.012)

	if is_instance_valid(_stack_col) and _stack_col.shape is BoxShape3D:
		(_stack_col.shape as BoxShape3D).size = Vector3(SHEET_WIDTH_M, total_h, SHEET_DEPTH_M)
		_stack_col.position = Vector3(0.0, total_h * 0.5, 0.0)

	var paper_a := Finish.finish(Finish.ivory.darkened(0.05), 0.0, 0.88)
	var paper_b := Finish.finish(Finish.plaster, 0.0, 0.90)
	var ink_mat := Finish.finish(Finish.signboard, 0.0, 0.72)
	var cord_mat := Finish.finish(Finish.cord, 0.0, 0.85)
	var stamp_mat := Finish.finish(Finish.cinnabar, 0.0, 0.62)
	var brass_mat := Finish.hardware()

	var rendered_layers := mini(visible_sheets, 8)
	var layer_h := total_h / float(rendered_layers)
	for i in rendered_layers:
		var y := layer_h * (float(i) + 0.5)
		var yaw := 0.0 if i == rendered_layers - 1 else (sin(float(i) * 2.1) * 2.4)
		var mat := paper_a if (i % 2 == 0) else paper_b
		_add_box(
			_sheets_container,
			"Sheet_%d" % i,
			Vector3(SHEET_WIDTH_M, layer_h * 0.92, SHEET_DEPTH_M),
			Vector3(0.0, y, 0.0),
			mat,
			false,
			Vector3(0.0, yaw, 0.0)
		)

	var top_y := total_h + 0.0015
	# Masthead banner & two-column lead ink strips on top sheet
	_add_box(_sheets_container, "MastheadRule", Vector3(0.30, 0.002, 0.032), Vector3(0.0, top_y, -0.088), ink_mat)
	_add_box(_sheets_container, "SubheadRule", Vector3(0.30, 0.0018, 0.008), Vector3(0.0, top_y, -0.058), ink_mat)
	for col in [-1, 1]:
		for row in 3:
			_add_box(
				_sheets_container,
				"Col_%d_%d" % [col, row],
				Vector3(0.13, 0.0015, 0.016),
				Vector3(float(col) * 0.075, top_y, -0.02 + float(row) * 0.034),
				ink_mat
			)

	# Binding twine and cinnabar press seal
	_add_box(_sheets_container, "TwineX", Vector3(SHEET_WIDTH_M + 0.008, total_h + 0.004, 0.010), Vector3(0.0, total_h * 0.5, 0.0), cord_mat)
	_add_cyl(_sheets_container, "PressSeal", 0.014, 0.014, 0.003, Vector3(0.12, top_y + 0.001, -0.088), stamp_mat, 14)
	_add_box(_sheets_container, "BrassClip", Vector3(0.024, 0.005, 0.012), Vector3(-0.145, top_y + 0.002, -0.105), brass_mat)

	# Subtle Rule I-03 lamp-lit verification pip on top corner
	_add_cyl(_sheets_container, "LitIndicator", 0.009, 0.009, 0.004, Vector3(0.145, top_y + 0.002, 0.095), _lit_pip_mat, 12)
	_refresh_lit_indicator()


func _sync_issue_label() -> void:
	var issue := get_issue()
	if issue != null and not issue.title.strip_edges().is_empty():
		title_zh = "《%s》" % issue.title.strip_edges()
		title_en = issue.title.strip_edges()
	else:
		title_zh = "油印大报叠"
		title_en = "Broadsheet Stack"
	_sync_interactable_node()


func apply_visual_state(state: String) -> void:
	var depleted := (state == "collected" or stack_sheets <= 0)
	visible = not depleted
	interact_enabled = not depleted
	if is_instance_valid(_stack_body):
		_stack_body.collision_layer = 0 if depleted else 1
	_sync_interactable_node()


func on_lamp_light_changed(lit: bool, intensity: float, _source: Node = null) -> void:
	var effective_lit := lit and intensity >= min_lamp_intensity
	var changed := (_is_lit != effective_lit) or (absf(_lamp_intensity - intensity) > 0.02)
	_is_lit = effective_lit
	_lamp_intensity = intensity if effective_lit else 0.0
	_refresh_lit_indicator()
	if changed:
		lamp_lit_changed.emit(_is_lit, _lamp_intensity)


func is_lamp_lit() -> bool:
	if _is_lit:
		return true
	if bool(get_meta(META_LIT, false)):
		return float(get_meta(META_INTENSITY, 1.0)) >= min_lamp_intensity
	return false


func get_lamp_intensity() -> float:
	if _is_lit:
		return _lamp_intensity
	if bool(get_meta(META_LIT, false)):
		return float(get_meta(META_INTENSITY, 0.0))
	return 0.0


func _refresh_lit_indicator() -> void:
	if _lit_pip_mat == null:
		return
	if is_lamp_lit():
		_set_mat_color(_lit_pip_mat, Finish.valid, 0.85)
	else:
		_set_mat_color(_lit_pip_mat, Finish.signboard, 0.0)


func get_issue() -> NewspaperIssueData:
	if archive_loader != null and archive_loader.has_method("load_issue"):
		var loaded: Variant = archive_loader.call("load_issue", issue_id)
		if loaded is NewspaperIssueData:
			return loaded as NewspaperIssueData
	return _NewspaperCatalog.get_issue(issue_id)


func get_inspection_payload() -> Dictionary:
	var issue := get_issue()
	var lit_now := is_lamp_lit()
	var verified := lit_now or (not requires_lamp_verification)
	return {
		"issue_id": issue_id,
		"issue": issue,
		"allow_take": allow_take and stack_sheets > 0,
		"is_lit": lit_now,
		"lamp_intensity": get_lamp_intensity(),
		"lamp_verified": verified,
		"stack_sheets": stack_sheets,
	}


func mark_inspected() -> Dictionary:
	var payload := get_inspection_payload()
	if not Engine.is_editor_hint() and is_inside_tree():
		emit_feel_latch(&"paper_flip", 0.34, Vector3.UP, {"mass_kg": 0.35})
		_play_paper_flutter(0.055)
	inspected.emit(issue_id, bool(payload.get("lamp_verified", false)))
	return payload


func take_copy(inventory: Node = null) -> bool:
	if not allow_take or not interact_enabled or stack_sheets <= 0:
		return false
	var issue := get_issue()
	var display_name := issue.title if (issue != null and not issue.title.is_empty()) else "油印大报"
	if inventory != null:
		var item := {
			"id": "newspaper_%s" % issue_id,
			"name": display_name,
			"grid_size": Vector2i.ONE,
			"size_tag": "small",
			"issue_id": issue_id,
			"lamp_verified": is_lamp_lit() or not requires_lamp_verification,
		}
		var added := false
		if inventory.has_method("add_item"):
			added = StringName(inventory.call("add_item", item)) != &""
		elif inventory.has_method("add_item_to_container"):
			added = not String(inventory.call("add_item_to_container", &"bag", item)).is_empty()
		if not added:
			return false
	if not Engine.is_editor_hint() and is_inside_tree():
		emit_feel_latch(&"paper_flip", 0.42, Vector3.UP, {"mass_kg": 0.4})
	stack_sheets = maxi(stack_sheets - 1, 0)
	if stack_sheets <= 0:
		visual_state = "collected"
	else:
		_play_paper_flutter(-0.06)
	taken.emit(issue_id)
	return true


func _play_paper_flutter(scale_kick_y: float) -> void:
	if Engine.is_editor_hint() or not is_inside_tree() or not is_instance_valid(_sheets_container):
		return
	var peak_y := clampf(1.0 + scale_kick_y, 0.88, 1.14)
	var tw := _sheets_container.create_tween()
	tw.tween_property(_sheets_container, "scale", Vector3(1.0, peak_y, 1.0), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sheets_container, "scale", Vector3.ONE, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func reset_stack(initial_sheets: int = 6) -> void:
	stack_sheets = clampi(initial_sheets, MIN_SHEETS, MAX_SHEETS)
	visual_state = "idle"
	_refresh_lit_indicator()
