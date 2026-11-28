@tool
class_name GalleryDemo3D
extends "res://scenes/components/structure/StructurePiece3D.gd"
## A live exhibit for the demo gallery (UE "Content Examples" style): drives one property of a
## target piece so visitors see what the parameter does, or pulls the piece apart to show
## what it is made of.
##   CYCLE   – step through `values` every `period` seconds (labels name each value)
##   SWEEP   – ping-pong a number between `sweep_from` and `sweep_to`
##   EXPLODE – move the piece's generated parts apart and back together
## `property` may be a plain property, "参数/<名字>" of an assembly, or an indexed path such as
## "environment:fog_density" / "material_override:shader_parameter/opacity". With `property`
## empty, each CYCLE value is a Dictionary {path: value} applied together (a preset).
## With `call_method` set the value is passed to that method instead (`broadcast` = on every
## node below the target that has it, e.g. apply_hour on all window pieces).
## Whole-screen effects (ink, fog, post) set `active_area`: they run only while the visitor
## stands in that XZ rectangle facing the demo, and put everything back when they leave.
## Runs when the game runs (F6); in the editor it only shows its caption, so the exhibit can
## be edited by hand. At runtime it is an AcademyInteractable: E (unified HUD) calls step().

enum Mode { CYCLE, SWEEP, EXPLODE }

const Interactable := preload("res://scenes/components/interaction/AcademyInteractable.gd")
const STEP_ACTION := "gallery_demo_step"

@export var target: NodePath:
	set(v): target = v; mesh_changed()
@export var mode: Mode = Mode.CYCLE:
	set(v): mode = v; mesh_changed()
## Property of the target ("参数/<名字>" of an assembly, "a:b" indexed paths work too).
@export var property := ""
## Method that receives the value instead of a property (e.g. apply_hour).
@export var call_method := ""
## Apply to every node below the target that has `property` / `call_method`.
@export var broadcast := false
@export var values: Array = []
## Display name of each value (CYCLE) – shown in the caption.
@export var labels: PackedStringArray = PackedStringArray()
@export var sweep_from := 0.0
@export var sweep_to := 1.0
@export_range(0.3, 30.0, 0.1) var period := 2.5
## Spread of EXPLODE (metres at full separation).
@export_range(0.1, 5.0, 0.05) var spread := 0.8
## World XZ rectangle the visitor must stand in (facing the demo) for it to run; empty = always.
@export var active_area := Rect2()
@export var caption := "":
	set(v): caption = v; mesh_changed()
## Caption height above this node.
@export var caption_height := 3.4:
	set(v): caption_height = v; mesh_changed()

var index := 0
var paused := false
var active := true
var _clock := 0.0
var _t := 0.0
var _rest := {}
var _saved := {}  # path -> value before an area-gated demo started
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
		if is_generated(child) and not (child is AcademyInteractable):
			remove_child(child)
			child.queue_free()
	_label = Label3D.new()
	_label.name = "Caption"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.004
	_label.font_size = 40
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.86, 0.55)
	_label.render_priority = 110  # after full-screen passes (ink, essence)
	_label.position = Vector3(0, caption_height, 0)
	add_child(_label)
	var it := get_node_or_null("Interactable") as AcademyInteractable
	if it != null:
		it.title_zh = caption
		it.title_en = caption
		it.verb_zh = verb()
		it.verb_en = verb_en()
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
			var what := property if property != "" else call_method
			return ("%s = %s（%d/%d）" % [what, shown, i + 1, values.size()]) if what != "" else "%s（%d/%d）" % [shown, i + 1, values.size()]
		Mode.SWEEP:
			var n := node()
			if call_method != "":
				return "%s(%.1f)" % [call_method, _sweep_value()]
			return "%s = %.2f" % [property, float(_read(n, property))] if n != null and property != "" else ""
		Mode.EXPLODE:
			return "拆解" if _t > 0.5 else "组装"
	return ""

func _refresh_caption() -> void:
	if _label == null:
		return
	var v := value_text() if not Engine.is_editor_hint() else ""
	var waiting := not active and not Engine.is_editor_hint()
	_label.text = caption + ("\n" + v if v != "" and not waiting else "") + ("\n（走进展台、面向它开始演示）" if waiting else "") + ("\n（暂停，按 E 继续）" if paused else "")

func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	add_to_group(&"gallery_demo")
	# The unified interaction HUD offers "E" on every demo (same UI as any level object).
	var it := Interactable.attach_to(self, {
		"id": "demo_" + str(name).to_lower(),
		"title_zh": caption, "title_en": caption,
		"verb_zh": verb(), "verb_en": verb_en(),
		"action_id": STEP_ACTION,
		"anchor_offset": Vector3(0, 1.3, 0),
	})
	it.set_meta(&"_structure_generated", true)
	active = not active_area.has_area()
	if active:
		_apply()

func verb() -> String:
	return ["下一个值", "暂停 / 继续", "拆开 / 合上"][int(mode)]

func verb_en() -> String:
	return ["Next value", "Pause / resume", "Apart / together"][int(mode)]

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if active_area.has_area():
		var want := visitor_engaged()
		if want != active:
			_set_active(want)
	if active and not paused:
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

## Visitor in `active_area` and looking roughly towards this demo.
func visitor_engaged() -> bool:
	var players := get_tree().get_nodes_in_group(&"player")
	if players.is_empty():
		return false
	var p: Node3D = players[0]
	if not active_area.has_point(Vector2(p.global_position.x, p.global_position.z)):
		return false
	var to := global_position - p.global_position
	to.y = 0.0
	var forward := -p.global_transform.basis.z
	forward.y = 0.0
	return to.length() < 0.5 or forward.normalized().dot(to.normalized()) > 0.0

func _set_active(on: bool) -> void:
	active = on
	if on:
		_saved.clear()
		for path in _paths():
			for n in _targets():
				_saved[[n.get_instance_id(), path]] = _read(n, path)
		_clock = 0.0
		_apply()
	else:
		for key in _saved:
			var n := instance_from_id(key[0]) as Node
			if n != null:
				_write(n, key[1], _saved[key])
		if call_method != "" and not values.is_empty():
			pass  # method demos have no stored state to restore
		_saved.clear()

## Every path this demo writes (one property, or the keys of preset dictionaries).
func _paths() -> Array:
	if property != "":
		return [property]
	var out := []
	for v in values:
		if v is Dictionary:
			for k in v:
				if not out.has(k):
					out.append(k)
	return out

func _targets() -> Array:
	var n := node()
	if n == null:
		return []
	if not broadcast:
		return [n]
	var out := []
	for c in [n] + n.find_children("*", "", true, false):
		if (call_method != "" and c.has_method(call_method)) or (property != "" and property.get_slice(":", 0) in c):
			out.append(c)
	return out

## Visitor pressed E: next value (CYCLE), pause / resume (SWEEP), apart / together (EXPLODE).
func step() -> void:
	if not active:
		_set_active(true)
	match mode:
		Mode.CYCLE:
			index += 1
			_clock = 0.0
			_apply()
		Mode.SWEEP:
			paused = not paused
		Mode.EXPLODE:
			_clock = period if _t > 0.5 else 0.0
	_refresh_caption()

func _sweep_value() -> float:
	var k := 0.5 - 0.5 * cos(_clock / period * PI)
	return lerpf(sweep_from, sweep_to, k)

func _apply() -> void:
	match mode:
		Mode.CYCLE:
			if values.is_empty():
				return
			_put(values[index % values.size()])
		Mode.SWEEP:
			_put(_sweep_value())

func _put(value: Variant) -> void:
	for n in _targets():
		if call_method != "":
			n.call(call_method, value)
		elif property != "":
			_write(n, property, _typed_like(_read(n, property), value))
		elif value is Dictionary:
			for path in value:
				_write(n, path, value[path])

static func _read(n: Object, path: String) -> Variant:
	return n.get_indexed(NodePath(path)) if path.contains(":") else n.get(path)

static func _write(n: Object, path: String, value: Variant) -> void:
	if path.contains(":"):
		n.set_indexed(NodePath(path), value)
	else:
		n.set(path, value)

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
	var parts: Array = n.get_children().filter(func(c): return c is Node3D and is_generated(c) and not (c is CollisionObject3D) and not (c is AcademyInteractable))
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
