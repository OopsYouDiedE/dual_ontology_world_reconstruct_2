@tool
class_name PocketWatch3D
extends DeskProp3D
## Open-face pocket watch at true scale: polished-brass case Ø 50 mm × 13 mm, white porcelain
## dial Ø 44 mm with blued-steel hands and baton markers, crystal 1.5 mm above the dial, crown and
## bow at XII, a 14-link chain trailing on the desk. Lies dial up, XII toward local −Z.
## Time runs from `start_time` (03:38 by default) unless `stopped` (rule 08: clocks stop together).

const R18n := preload("res://framework/ui/R18n.gd")
const CASE_R := 0.025
const CASE_H := 0.013
const DIAL_R := 0.022

## Seconds since midnight shown when the scene starts.
@export var start_time := 3 * 3600 + 38 * 60
@export var stopped := false
## Seconds advance as one tick per second (a mechanical escapement), not a sweep.
@export var ticking := true

var seconds := 0.0
## The chain (it lies on the desk; held up close it would hang out of view, so it is hidden).
var chain: Node3D
var _hour: Node3D
var _minute: Node3D
var _second: Node3D

func _init() -> void:
	prop_id = "watch"
	examine_distance = 0.20
	examine_tilt_deg = Vector3(0, 0, 0)

func true_size() -> Vector3:
	return Vector3(CASE_R * 2.0, CASE_H, CASE_R * 2.0)

func _build() -> void:
	seconds = float(start_time)
	var brass := toon("brass_polished")
	var steel := toon("blued_steel")
	part(cyl(CASE_R, CASE_R * 0.96, CASE_H, 48), brass, Vector3(0, CASE_H * 0.5, 0))
	part(torus(DIAL_R, CASE_R, 48, 10), brass, Vector3(0, CASE_H, 0))                    # bezel
	part(cyl(DIAL_R, DIAL_R, 0.0008, 48), toon("porcelain"), Vector3(0, CASE_H - 0.0006, 0))
	var crystal := part(cyl(DIAL_R, DIAL_R, 0.0006, 48), Mats.crystal_glass(), Vector3(0, CASE_H + 0.0015, 0), Vector3.ZERO, null, false)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pendant at XII (−Z): stem, crown, bow.
	part(cyl(0.0022, 0.0022, 0.004, 12), brass, Vector3(0, CASE_H * 0.5, -CASE_R - 0.002), Vector3(90, 0, 0))
	part(cyl(0.0036, 0.0036, 0.0045, 18), brass, Vector3(0, CASE_H * 0.5, -CASE_R - 0.0055), Vector3(90, 0, 0))
	part(torus(0.0068, 0.0085, 24, 8), brass, Vector3(0, CASE_H * 0.5, -CASE_R - 0.014), Vector3(0, 0, 0))
	# Markers: batons every hour (long at the quarters), numerals XII / III / VI / IX.
	var face_y := CASE_H - 0.0001
	for i in 12:
		var a := TAU * float(i) / 12.0
		var quarter := i % 3 == 0
		var len := 0.0042 if quarter else 0.0028
		var r := DIAL_R - 0.0016 - len * 0.5
		part(box(Vector3(0.0009 if quarter else 0.0006, 0.0002, len)), steel,
			Vector3(sin(a) * r, face_y, -cos(a) * r), Vector3(0, -rad_to_deg(a), 0), null, false)
	var numerals := ["XII", "III", "VI", "IX"]
	for q in 4:
		var a := TAU * float(q) / 4.0
		var r := DIAL_R - 0.0098
		writing(numerals[q], Vector3(sin(a) * r, face_y + 0.0002, -cos(a) * r), 3.0, 0.012, HORIZONTAL_ALIGNMENT_CENTER, null, Color("182438"))
	# Hands (pivot at the centre, pointing −Z at zero).
	_hour = _hand(0.0110, 0.0017, face_y + 0.0004, steel)
	_minute = _hand(0.0168, 0.0012, face_y + 0.0007, steel)
	_second = _hand(0.0185, 0.0005, face_y + 0.0010, steel)
	part(cyl(0.0012, 0.0012, 0.0014, 12), steel, Vector3(0, face_y + 0.0008, 0))
	# Chain: 14 links trailing in a lazy curve off the bow, ending in a T-bar.
	chain = gen(Node3D.new()) as Node3D
	var prev := Vector3(0, 0.0016, -CASE_R - 0.020)
	for i in 14:
		var t := float(i) / 13.0
		var p := Vector3(0.010 * sin(t * 2.6) + t * 0.020, 0.0016, -CASE_R - 0.020 - t * 0.115)
		var dir := (p - prev)
		var yaw := atan2(dir.x, dir.z) if dir.length() > 1e-5 else 0.0
		part(torus(0.0026, 0.0040, 16, 6), brass, p, Vector3(90 if i % 2 == 0 else 0, rad_to_deg(yaw), 0), chain, false)
		prev = p
	part(box(Vector3(0.018, 0.003, 0.003)), brass, prev + Vector3(0, 0, -0.006), Vector3.ZERO, chain, false)
	# A 13 mm case this close to the lamp shows point-shadow acne on the desk; it casts none.
	for c in get_children(true):
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_hands()

func _hand(length: float, width: float, y: float, mat: Material) -> Node3D:
	var pivot := gen(Node3D.new()) as Node3D
	pivot.position = Vector3(0, y, 0)
	part(box(Vector3(width, 0.0003, length)), mat, Vector3(0, 0, -length * 0.42), Vector3.ZERO, pivot, false)
	return pivot

func _process(delta: float) -> void:
	if stopped or not is_instance_valid(_second):
		return
	var before := floorf(seconds)
	seconds += delta
	if not ticking or floorf(seconds) != before:
		_update_hands()

func _update_hands() -> void:
	var s := floorf(seconds) if ticking else seconds
	var sec := fmod(s, 60.0)
	var mins := fmod(s / 60.0, 60.0)
	var hrs := fmod(s / 3600.0, 12.0)
	_second.rotation.y = -TAU * sec / 60.0
	_minute.rotation.y = -TAU * mins / 60.0
	_hour.rotation.y = -TAU * hrs / 12.0

## "03:38" as the dial reads it.
func reading() -> String:
	var s := int(seconds)
	return "%02d:%02d" % [(s / 3600) % 24, (s / 60) % 60]

func focus_point() -> Vector3:
	return global_transform * Vector3(0, CASE_H, 0)

## Held up to the eye: the chain hangs down behind the hand, out of view.
func set_held(on: bool) -> void:
	if is_instance_valid(chain):
		chain.visible = not on
