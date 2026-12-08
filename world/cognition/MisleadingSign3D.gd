@tool
extends Node3D
class_name MisleadingSign3D
## I-03 corridor sign / plaque (`fact_reader` + `misleading_sign`).
## Reads `pollution_expression` (e.g. `wax_polluted_tape_01`): when true, silently swaps
## its displayed text & arrow direction while the player is not looking (`swap_unseen`),
## turning safe signs into false leads until the wax stylus is cleansed.

const TAG := &"misleading_sign"
const READER := &"fact_reader"
const Gizmo := preload("res://framework/rules/RuleGizmo.gd")
const Facts := preload("res://framework/rules/FactExpression.gd")
const Optics := preload("res://world/observation/ObservationOptics.gd")
const COLOR_CLEAN := Color("5cd68d")
const COLOR_POLLUTED := Color("d96b52")
const SEEN_HALF_ANGLE := 58.0
const SEEN_RANGE := 36.0

@export var sign_id := "corridor_arrow_01":
	set(v):
		sign_id = v
		_redraw()

@export_multiline var pollution_expression := "wax_polluted_archivist_tape_01":
	set(v):
		pollution_expression = v
		_redraw()
		if Engine.is_editor_hint():
			update_configuration_warnings()

@export var clean_text := "← WEST ARCHIVE (SAFE)":
	set(v):
		clean_text = v
		_sync_visuals()
		_redraw()

@export var polluted_text := "→ EAST DOOR (SAFE)":
	set(v):
		polluted_text = v
		_sync_visuals()
		_redraw()

@export var swap_unseen := true
@export var flip_arrow_on_polluted := true
@export var sample_offset := Vector3.ZERO
@export_range(0.0, 3.0, 0.05) var sample_radius := 0.45

var is_misleading := false
var pending := -1
var _expr: FactExpression
var _label: Label3D
var _bg: MeshInstance3D

func _enter_tree() -> void:
	add_to_group(TAG)
	add_to_group(READER)

func _ready() -> void:
	if not Engine.is_editor_hint():
		_ensure_visuals()
		_sync_visuals()
	_redraw()

func fact_id() -> String:
	return Facts.sanitize_id(sign_id if sign_id.strip_edges() != "" else str(name))

func displayed_text() -> String:
	return polluted_text if is_misleading else clean_text

func apply_facts(facts: Dictionary, ctx: Dictionary) -> bool:
	var src := pollution_expression.strip_edges()
	if src == "":
		return false
	if _expr == null or _expr.source != src:
		_expr = Facts.new(src)
	var v = _expr.evaluate(facts, null)
	if v == null:
		return false
	var want := bool(v)
	if want == is_misleading:
		pending = -1
		return false
	if swap_unseen and could_be_seen(ctx):
		pending = 1 if want else 0
		return false
	pending = -1
	is_misleading = want
	_sync_visuals()
	return false

func could_be_seen(ctx: Dictionary) -> bool:
	if bool(ctx.get("eyes_closed", false)):
		return false
	if not ctx.has("eye"):
		return false
	var eye: Transform3D = ctx.eye
	var at := global_transform * sample_offset
	var to := at - eye.origin
	var dist := to.length()
	if dist > SEEN_RANGE:
		return false
	if dist > sample_radius + 0.05:
		var ang := rad_to_deg((-eye.basis.z).angle_to(to))
		var widen := rad_to_deg(atan2(sample_radius, dist))
		if ang > maxf(SEEN_HALF_ANGLE, float(ctx.get("view_half_angle", SEEN_HALF_ANGLE))) + widen:
			return false
	var space: PhysicsDirectSpaceState3D = ctx.get("space")
	if space == null:
		return true
	var player: Node = ctx.get("player") as Node
	var pass_through: Array = [self, player] if is_instance_valid(player) else [self]
	return Optics.segment_clear(space, eye.origin, at, pass_through, int(ctx.get("sight_mask", 1)))

func _ensure_visuals() -> void:
	if _label != null and is_instance_valid(_label):
		return
	var holder := Node3D.new()
	holder.name = "SignBoard"
	add_child(holder, false, Node.INTERNAL_MODE_BACK)

	_bg = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.55, 0.34, 0.05)
	_bg.mesh = bm
	holder.add_child(_bg)

	_label = Label3D.new()
	_label.font_size = 38
	_label.pixel_size = 0.0028
	_label.outline_size = 8
	_label.outline_modulate = Color(0.05, 0.05, 0.05, 0.9)
	_label.position = Vector3(0.0, 0.0, 0.035)
	holder.add_child(_label)

func _sync_visuals() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _label == null:
		_ensure_visuals()
	_label.text = displayed_text()
	var col := COLOR_POLLUTED if is_misleading else COLOR_CLEAN
	_label.modulate = Color("ffd9cc") if is_misleading else Color("e0ffea")
	if _bg != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("4a2018") if is_misleading else Color("1d3f2a")
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.45
		_bg.material_override = mat

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if pollution_expression.strip_edges() == "":
		out.append("MisleadingSign3D '%s': pollution_expression is empty." % name)
	if clean_text.strip_edges() == polluted_text.strip_edges():
		out.append("MisleadingSign3D '%s': clean_text and polluted_text are identical." % name)
	if Engine.is_editor_hint() and not pollution_expression.strip_edges().is_empty():
		var scope := Facts.scope_of(self)
		if scope != null:
			var err := Facts.check(pollution_expression, WorldRuleHost.published_facts_in(scope))
			if err != "":
				out.append("MisleadingSign3D '%s': expression '%s' invalid (%s)." % [name, pollution_expression.strip_edges(), err])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()

func _redraw() -> void:
	if not is_inside_tree():
		return
	var root := Node3D.new()
	root.add_child(Gizmo.box(Vector3(1.55, 0.34, 0.08), Vector3.ZERO, COLOR_POLLUTED))
	var tag := Gizmo.label("I-03 Sign · %s\nclean: %s\npolluted: %s" % [fact_id(), clean_text, polluted_text], COLOR_POLLUTED, 0.0024)
	tag.position = Vector3(0.0, 0.42, 0.0)
	root.add_child(tag)
	Gizmo.attach(self, root)
