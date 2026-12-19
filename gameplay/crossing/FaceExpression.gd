extends RefCounted
## Facial expression layer for CharacterAnimator: FACS-style blend shapes found by name on any
## MeshInstance3D under the body (the head mesh in practice). Missing shapes are skipped; a few
## new FACS shapes fall back to the legacy six (blink_l/r, brow_up, brow_down, smile, mouth_open).
##
## Layers, combined per shape with max(): expression (presets / single shapes, timed fades),
## automatic blink, and lid-follow (eye_look_down_lid_* when the head pitches below -25 deg).

const PRESETS := {
	&"neutral": {},
	&"duchenne": {"duchenne_smile": 1.0, "squint_l": 0.45, "squint_r": 0.45, "brow_inner_up": 0.1},
	&"smirk": {"smirk_l": 0.85, "squint_l": 0.2, "brow_lower": 0.15},
	&"sad": {"brow_inner_up": 0.85, "eye_look_down_lid_l": 0.3, "eye_look_down_lid_r": 0.3, "lip_press": 0.25},
	&"focused": {"brow_lower": 0.6, "squint_l": 0.35, "squint_r": 0.35, "lip_press": 0.3},
}
## New shape -> [legacy shape, scale] used when the new shape is absent on this face.
const FALLBACKS := {
	"duchenne_smile": ["smile", 1.0],
	"smirk_l": ["smile", 0.35],
	"smirk_r": ["smile", 0.35],
	"brow_inner_up": ["brow_up", 0.7],
	"brow_lower": ["brow_down", 1.0],
	"jaw_open": ["mouth_open", 1.0],
}
const LID_FOLLOW_START_DEG := -25.0
const LID_FOLLOW_FULL_DEG := -50.0
const BLINK_SHAPES := ["blink_l", "blink_r"]
const LID_SHAPES := ["eye_look_down_lid_l", "eye_look_down_lid_r"]

var blink_enabled := true
var lid_follow_enabled := true
## Head pitch in degrees (negative = looking down), fed by CharacterAnimator every frame.
var head_pitch_deg := 0.0

var _targets := {}        # shape -> Array of [MeshInstance3D, index]
var _expr := {}           # shape -> {"value", "target", "rate"}
var _blink := 0.0
var _blink_clock := 0.0
var _blink_next := 3.0
var _blink_t := -1.0
var _blink_double := false
var _lid := 0.0
var _applied := {}        # shape -> last written value
var _current := &"neutral"
var _out := {}
var _rng := RandomNumberGenerator.new()

func bind(body: Node) -> void:
	_targets.clear()
	_applied.clear()
	_expr.clear()
	if body == null:
		return
	for m in body.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_blend_shape_count():
			var shape := str(mi.mesh.get_blend_shape_name(i))
			if not _targets.has(shape):
				_targets[shape] = []
			_targets[shape].append([mi, i])
	_rng.seed = hash(body.get_instance_id())
	_blink_next = _rng.randf_range(1.2, 4.5)

func has_shape(shape: String) -> bool:
	return _targets.has(shape)

func shape_names() -> Array:
	return _targets.keys()

func current_expression() -> StringName:
	return _current

## `name` is a preset (neutral, duchenne, smirk, sad, focused) or a raw blend shape name.
## Presets replace the whole expression layer; a raw shape only changes that channel.
## `fade` is the time (s) to reach the new weights; 0 snaps.
func set_expression(expr_name: StringName, weight: float = 1.0, fade: float = 0.25) -> bool:
	weight = clampf(weight, 0.0, 1.0)
	var rate := INF if fade <= 0.0 else 1.0 / fade
	if PRESETS.has(expr_name):
		var want := resolve_preset(expr_name, weight)
		for shape in _expr:
			if not want.has(shape):
				_set_channel(shape, 0.0, rate)
		for shape in want:
			_set_channel(shape, want[shape], rate)
		_current = expr_name
		return true
	var shape := str(expr_name)
	if not _targets.has(shape):
		var fb: Array = FALLBACKS.get(shape, [])
		if fb.is_empty() or not _targets.has(fb[0]):
			return false
		_set_channel(fb[0], weight * float(fb[1]), rate)
		return true
	_set_channel(shape, weight, rate)
	return true

## Shape weights for a preset on this face, with fallbacks for missing FACS shapes.
func resolve_preset(expr_name: StringName, weight: float = 1.0) -> Dictionary:
	var out := {}
	var preset: Dictionary = PRESETS.get(expr_name, {})
	for shape in preset:
		var w := float(preset[shape]) * weight
		if _targets.has(shape):
			out[shape] = maxf(out.get(shape, 0.0), w)
		elif FALLBACKS.has(shape):
			var fb: Array = FALLBACKS[shape]
			if _targets.has(fb[0]) and not preset.has(fb[0]):
				out[fb[0]] = maxf(out.get(fb[0], 0.0), w * float(fb[1]))
	return out

## Value currently written to `shape` (0 when the face does not have it).
func get_weight(shape: String) -> float:
	return float(_applied.get(shape, 0.0))

func blink_now(double := false) -> void:
	_blink_t = 0.0
	_blink_double = double

func update(delta: float) -> void:
	if _targets.is_empty():
		return
	for shape in _expr:
		var ch: Dictionary = _expr[shape]
		ch.value = ch.target if is_inf(ch.rate) else move_toward(ch.value, ch.target, ch.rate * delta)
	_update_blink(delta)
	var lid_want := 0.0
	if lid_follow_enabled and head_pitch_deg < LID_FOLLOW_START_DEG:
		var t := clampf((head_pitch_deg - LID_FOLLOW_START_DEG) / (LID_FOLLOW_FULL_DEG - LID_FOLLOW_START_DEG), 0.0, 1.0)
		lid_want = t * t * (3.0 - 2.0 * t)
	_lid = lerpf(_lid, lid_want, 1.0 - exp(-12.0 * delta))
	if _lid < 0.001:
		_lid = 0.0
	_out.clear()
	for shape in _expr:
		_out[shape] = float(_expr[shape].value)
	for s in BLINK_SHAPES:
		_out[s] = maxf(float(_out.get(s, 0.0)), _blink)
	for s in LID_SHAPES:
		_out[s] = maxf(float(_out.get(s, 0.0)), _lid)
	for shape in _out:
		_write(shape, _out[shape])

func _update_blink(delta: float) -> void:
	if _blink_t < 0.0:
		_blink = 0.0
		if not blink_enabled:
			return
		_blink_clock += delta
		if _blink_clock >= _blink_next:
			_blink_clock = 0.0
			_blink_next = _rng.randf_range(2.2, 5.8)
			blink_now(_rng.randf() < 0.15)
		return
	# 0.07 s close, 0.04 s hold, 0.12 s open.
	_blink_t += delta
	var t := _blink_t
	if t < 0.07:
		_blink = t / 0.07
	elif t < 0.11:
		_blink = 1.0
	elif t < 0.23:
		_blink = 1.0 - (t - 0.11) / 0.12
	else:
		_blink = 0.0
		_blink_t = -1.0
		if _blink_double:
			_blink_double = false
			_blink_t = 0.0

func _set_channel(shape: String, target: float, rate: float) -> void:
	if not _expr.has(shape):
		_expr[shape] = {"value": 0.0, "target": 0.0, "rate": rate}
	_expr[shape].target = target
	_expr[shape].rate = rate

func _write(shape: String, value: float) -> void:
	if not _targets.has(shape):
		return
	if float(_applied.get(shape, -1.0)) == value:
		return
	_applied[shape] = value
	for t in _targets[shape]:
		var mi := t[0] as MeshInstance3D
		if is_instance_valid(mi):
			mi.set_blend_shape_value(t[1], value)
