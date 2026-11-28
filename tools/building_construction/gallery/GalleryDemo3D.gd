@tool
class_name GalleryDemo3D
extends "res://scenes/components/structure/StructurePiece3D.gd"
## A live exhibit for the demo gallery (UE "Content Examples" style): drives one property of a
## target piece so visitors see what the parameter does, or pulls the piece apart to show
## what it is made of.
##   CYCLE   – step through `values` every `period` seconds (labels name each value)
##   SWEEP   – ping-pong a number between `sweep_from` and `sweep_to`
##   EXPLODE – move the piece's generated parts apart and back together
## Runs when the game runs (F6); in the editor it only shows its caption, so the exhibit can
## be edited by hand. A visitor pressing E nearby calls step(): next value / pause / toggle.

enum Mode { CYCLE, SWEEP, EXPLODE }

@export var target: NodePath:
	set(v): target = v; mesh_changed()
@export var mode: Mode = Mode.CYCLE:
	set(v): mode = v; mesh_changed()
## Property of the target (or "参数/<名字>" of an assembly).
@export var property := ""
@export var values: Array = []
## Display name of each value (CYCLE) – shown in the caption.
@export var labels: PackedStringArray = PackedStringArray()
@export var sweep_from := 0.0
@export var sweep_to := 1.0
@export_range(0.3, 30.0, 0.1) var period := 2.5
## Spread of EXPLODE (metres at full separation).
@export_range(0.1, 5.0, 0.05) var spread := 0.8
@export var caption := "":
	set(v): caption = v; mesh_changed()
## Caption height above this node.
@export var caption_height := 3.4:
	set(v): caption_height = v; mesh_changed()

var index := 0
var paused := false
var _clock := 0.0
var _t := 0.0
var _rest := {}
var _label: Label3D

func plan_kind() -> String:
	return "demo"

func plan_outline() -> PackedVector2Array:
	var c := to_plan(Vector3.ZERO)
	var r := 0.3
	return PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])

func plan_label() -> String:
	return "▶ " + caption

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()
	_label = Label3D.new()
	_label.name = "Caption"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.004
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.86, 0.55)
	_label.position = Vector3(0, caption_height, 0)
	add_child(_label)
	_refresh_caption()

func node() -> Node:
	return get_node_or_null(target) if not target.is_empty() else null

func value_text() -> String:
	match mode:
		Mode.CYCLE:
			if values.is_empty():
				return ""
			var i := index % values.size()
			var shown := labels[i] if i < labels.size() else str(values[i])
			return "%s = %s（%d/%d）" % [property, shown, i + 1, values.size()]
		Mode.SWEEP:
			var n := node()
			return "%s = %.2f" % [property, float(n.get(property))] if n != null and property != "" else ""
		Mode.EXPLODE:
			return "拆解" if _t > 0.5 else "组装"
	return ""

func _refresh_caption() -> void:
	if _label == null:
		return
	var v := value_text() if not Engine.is_editor_hint() else ""
	_label.text = caption + ("\n" + v if v != "" else "") + ("\n（暂停，按 E 继续）" if paused else "")

func _ready() -> void:
	super._ready()
	if not Engine.is_editor_hint():
		add_to_group(&"gallery_demo")
		_apply()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not paused:
		_clock += delta
		match mode:
			Mode.CYCLE:
				if _clock >= period:
					_clock = 0.0
					index += 1
					_apply()
			Mode.SWEEP:
				_apply()
			Mode.EXPLODE:
				# Hold apart / together for a beat each way.
				var phase := fmod(_clock, period * 2.0) / period
				var goal := 1.0 if phase < 1.0 else 0.0
				_t = move_toward(_t, goal, delta / 0.6)
				_explode(smoothstep(0.0, 1.0, _t))
	_refresh_caption()

## Visitor pressed E: next value (CYCLE), pause / resume (SWEEP), apart / together (EXPLODE).
func step() -> void:
	match mode:
		Mode.CYCLE:
			index += 1
			_clock = 0.0
			_apply()
		Mode.SWEEP:
			paused = not paused
		Mode.EXPLODE:
			_clock = 0.0 if _t > 0.5 else period
	_refresh_caption()

func _apply() -> void:
	var n := node()
	if n == null or property == "":
		return
	match mode:
		Mode.CYCLE:
			if not values.is_empty():
				n.set(property, _typed_like(n.get(property), values[index % values.size()]))
		Mode.SWEEP:
			var k := 0.5 - 0.5 * cos(_clock / period * PI)
			n.set(property, lerpf(sweep_from, sweep_to, k))

## Typed arrays (Array[Dictionary] openings…) only accept a value of the same type.
static func _typed_like(current: Variant, value: Variant) -> Variant:
	if current is Array and value is Array and (current as Array).is_typed():
		var c: Array = current
		var out := Array([], c.get_typed_builtin(), c.get_typed_class_name(), c.get_typed_script())
		out.assign(value)
		return out
	return value

## Move the target's generated parts away from its centre (k = 0 together, 1 apart).
func _explode(k: float) -> void:
	var n := node() as Node3D
	if n == null:
		return
	var parts: Array = n.get_children().filter(func(c): return c is Node3D and is_generated(c) and not (c is CollisionObject3D))
	if parts.is_empty():
		return
	var centre := Vector3.ZERO
	for p: Node3D in parts:
		if not _rest.has(p.get_instance_id()):
			_rest[p.get_instance_id()] = p.position
		centre += _rest[p.get_instance_id()]
	centre /= float(parts.size())
	for i in parts.size():
		var p: Node3D = parts[i]
		var rest: Vector3 = _rest[p.get_instance_id()]
		# Sideways from the centre, and stacked upwards in build order (base stays put).
		var away := Vector3(rest.x - centre.x, 0, rest.z - centre.z)
		away = away.normalized() * spread if away.length() > 0.05 else Vector3.ZERO
		p.position = rest + (away + Vector3(0, float(i) * spread * 0.6, 0)) * k
