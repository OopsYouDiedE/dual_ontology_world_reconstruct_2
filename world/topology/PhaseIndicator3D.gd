@tool
extends Node3D
class_name PhaseIndicator3D
## A gauge in the world for the spin rule's state (S-06): whoever walks the loop sees it move the
## moment the leaf turns, so going round reads as control, not as being lost. It reads an
## expression over the world rules' facts (FactExpression) and shows the number:
##   ROTATE  turns `needle` about `turn_axis` by `degrees_per_unit` per unit (a clock hand that
##           jumps six hours a lap — 180° — on spin ½)
##   LAMPS   lights |value| of the children of `lamps`, in `plus_color` or `minus_color` by sign
##           (left laps white, right laps cyan)
##   SELECT  lights only the lamp at value mod N (three glass globes, one per leaf)
##   TINT    colours the light `tint_light` with palette[value mod N] (the hall turns cold)
## Lamps are MeshInstance3D children (optionally with a Light3D child that follows them).

const READER := &"fact_reader"
const Facts := preload("res://framework/rules/FactExpression.gd")

enum Style { ROTATE, LAMPS, SELECT, TINT }

@export_multiline var expression := ""
@export var style: Style = Style.ROTATE
@export var needle := NodePath("Needle")
@export var degrees_per_unit := 180.0
## Local axis the needle turns about (a dial facing +Z turns clockwise about -Z).
@export var turn_axis := Vector3(0, 0, -1)
@export_range(0.0, 3.0, 0.05) var settle := 0.45
@export var lamps := NodePath("Lamps")
@export var plus_color := Color("f6ecd0")
@export var minus_color := Color("7fd8ea")
@export var off_color := Color("2a2926")
@export var tint_light := NodePath("")
@export var palette := PackedColorArray()

var value := 0
var _expr: FactExpression
var _rest := Basis.IDENTITY
var _shown := 0.0
var _target := 0.0
var _lamp_mats: Array[StandardMaterial3D] = []

func _enter_tree() -> void:
	add_to_group(READER)

func _ready() -> void:
	set_process(false)
	# The editor shows the gauge as authored (value 0); nothing here may dirty the scene.
	if Engine.is_editor_hint():
		return
	var n := get_node_or_null(needle) as Node3D
	if n != null:
		_rest = n.basis
	_lamp_mats.clear()
	for l in _lamp_nodes():
		var m := StandardMaterial3D.new()
		m.roughness = 0.4
		m.emission_enabled = true
		l.material_override = m
		_lamp_mats.append(m)
	_show_now(0)

func apply_facts(facts: Dictionary, _ctx: Dictionary) -> bool:
	if Engine.is_editor_hint() or expression.strip_edges().is_empty():
		return false
	if _expr == null or _expr.source != expression:
		_expr = Facts.new(expression)
	var raw = _expr.evaluate(facts, null)
	if raw == null:
		return false
	var v := Facts.to_number(raw)
	if v != value:
		show_value(v)
	return false

func show_value(v: int) -> void:
	value = v
	_target = float(v)
	if style == Style.ROTATE and settle > 0.0 and is_inside_tree():
		set_process(true)
	else:
		_shown = _target
		_show_now(v)

func _process(delta: float) -> void:
	_shown = move_toward(_shown, _target, delta / maxf(settle, 0.01) * maxf(1.0, absf(_target - _shown)))
	_turn(_shown)
	if is_equal_approx(_shown, _target):
		set_process(false)

func _show_now(v: int) -> void:
	match style:
		Style.ROTATE:
			_turn(float(v))
		Style.LAMPS:
			var ls := _lamp_nodes()
			for i in ls.size():
				_light(i, i < absi(v), plus_color if v > 0 else minus_color)
		Style.SELECT:
			var ls := _lamp_nodes()
			for i in ls.size():
				var c: Color = palette[i] if i < palette.size() else plus_color
				_light(i, ls.size() > 0 and i == posmod(v, ls.size()), c)
		Style.TINT:
			var l := get_node_or_null(tint_light) as Light3D
			if l != null and not palette.is_empty():
				l.light_color = palette[posmod(v, palette.size())]

## The needle's turn now (degrees), for tests and readouts.
func needle_degrees() -> float:
	return _shown * degrees_per_unit

func _turn(units: float) -> void:
	var n := get_node_or_null(needle) as Node3D
	if n != null:
		n.basis = _rest.rotated(turn_axis.normalized(), deg_to_rad(degrees_per_unit * units))

func _lamp_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var g := get_node_or_null(lamps)
	if g == null:
		return out
	for c in g.get_children():
		if c is MeshInstance3D:
			out.append(c)
	return out

func lit_count() -> int:
	var n := 0
	for m in _lamp_mats:
		if m.emission_energy_multiplier > 0.5:
			n += 1
	return n

func _light(i: int, on: bool, color: Color) -> void:
	if i >= _lamp_mats.size():
		return
	var m := _lamp_mats[i]
	m.albedo_color = color if on else off_color
	m.emission = color
	m.emission_energy_multiplier = 2.4 if on else 0.0
	for c in _lamp_nodes()[i].get_children():
		if c is Light3D:
			(c as Light3D).visible = on
			(c as Light3D).light_color = color

func rule_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if Engine.is_editor_hint() and not expression.strip_edges().is_empty():
		var scope := Facts.scope_of(self)
		if scope != null:
			var err := Facts.check(expression, WorldRuleHost.published_facts_in(scope))
			if err != "":
				out.append("%s: expression '%s' does not read against the facts here (%s)" % [name, expression.strip_edges(), err])
	return out

func _get_configuration_warnings() -> PackedStringArray:
	return rule_warnings()
