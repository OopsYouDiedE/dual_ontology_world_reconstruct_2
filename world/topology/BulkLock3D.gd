@tool
extends FactSwitch3D
class_name BulkLock3D
## S-07 central invulnerable sealed coffer / bulk door (`boundary_bulk` + `fact_reader`).
## Inherits FactSwitch3D (index 0 = Locked, index 1 = Unlocked; swap_unseen = false so the
## player sees the bolts retract cleanly when the room's boundary is solved).
## Knocking on it while locked (`bnd_knock:<room_id>`) pulses all connected BoundaryBusbar3D lines.

const BULK_TAG := &"boundary_bulk"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")
const COLOR_VERDIGRIS := Color("5fa89a")

enum SolveMode { ALL_ZERO = 0, FLUX_SUM = 1, CUSTOM_EXPR = 2 }

@export var room_id := "hall":
	set(v):
		room_id = v
		_sync_auto_expression()
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var solve_mode: SolveMode = SolveMode.ALL_ZERO:
	set(v):
		solve_mode = v
		_redraw()

@export var target_flux := 0:
	set(v):
		target_flux = v
		_redraw()

@export var auto_expression := true:
	set(v):
		auto_expression = v
		_sync_auto_expression()

@export var auto_interactable := true

func _init() -> void:
	swap_unseen = false

func _enter_tree() -> void:
	super._enter_tree()
	add_to_group(BULK_TAG)
	_sync_auto_expression()

func _ready() -> void:
	_sync_auto_expression()
	super._ready()
	if not Engine.is_editor_hint() and auto_interactable:
		_ensure_interactable()
	_redraw()

func room_key() -> String:
	return Facts.sanitize_id(room_id if room_id.strip_edges() != "" else str(name))

func _sync_auto_expression() -> void:
	if auto_expression and solve_mode != SolveMode.CUSTOM_EXPR:
		expression = "boundary_solved_" + room_key()

func published_facts() -> PackedStringArray:
	var rk := room_key()
	return PackedStringArray([
		"bulk_locked",
		"boundary_flux_" + rk,
		"boundary_active_" + rk,
		"boundary_solved_" + rk,
	])

func _ensure_interactable() -> void:
	if get_node_or_null("KnockInteractable") != null:
		return
	var it := Interactable.new()
	it.name = "KnockInteractable"
	it.interactable_id = "s07_bulk_" + room_key()
	it.title_zh = "死封铁箱 / 死封门"
	it.title_en = "Sealed Bulk Coffer"
	it.verb_zh = "检视死封锁栓"
	it.verb_en = "Inspect sealed lock"
	it.action_id = "bnd_knock:" + room_key()
	it.anchor_offset = Vector3(0.0, 0.85, 0.0)
	it.enabled = (index == 0)
	add_child(it)
	if not switched.is_connected(_on_bulk_switched):
		switched.connect(_on_bulk_switched)

func _on_bulk_switched(_from: int, to: int) -> void:
	var it := get_node_or_null("KnockInteractable") as AcademyInteractable
	if it != null:
		it.enabled = (to == 0)

func rule_warnings() -> PackedStringArray:
	var out := super.rule_warnings()
	if room_id.strip_edges() == "":
		out.append("BulkLock3D '%s': room_id is empty." % name)
	return out

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.1, 1.1, 1.1), Vector3(0.0, 0.55, 0.0), COLOR_VERDIGRIS))
	var m_str: String = PackedStringArray(["ALL_ZERO", "FLUX=%d" % target_flux, "CUSTOM"])[clampi(int(solve_mode), 0, 2)]
	var tag := Gizmo.label("S-07 Bulk · %s\n[%s]" % [room_key(), m_str], COLOR_VERDIGRIS, 0.0028)
	tag.position = Vector3(0.0, 1.45, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
