@tool
class_name PocketWatch3D
extends DeskProp3D
## Hunter-case pocket watch, hero scale (spec v2: drawn at Ø 80 mm so it reads from the shoulder
## cam): polished warm-brass case #C89B45 Ø 80 × 21 mm with its domed front lid hinged open at IX
## (110°, standing beside the dial), white porcelain dial with blued-steel hands and baton markers,
## crystal above the dial, crown and bow at XII, and a 20 cm chain of heavy round links coiled
## loosely round the case on the desk. Built at the true 50 mm and scaled 1.6× as one body, so
## every proportion stays a real watch's. Lies dial up, XII toward local −Z.
## Time runs from `start_time` (03:38 by default) unless `stopped` (rule 08: clocks stop together).

const R18n := preload("res://framework/ui/R18n.gd")
const CASE_R := 0.025
const CASE_H := 0.013
const DIAL_R := 0.022
## Hero scale: the whole watch is drawn 1.6× (Ø 50 → 80 mm).
const HERO := 1.6
## Chain length lying on the desk (m, hero scale).
const CHAIN_LEN := 0.20
## The hunter lid stands open this far about its hinge at IX.
const LID_OPEN_DEG := 110.0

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
var _body: Node3D

func _init() -> void:
	prop_id = "watch"
	examine_distance = 0.26
	examine_tilt_deg = Vector3(0, 0, 0)

func true_size() -> Vector3:
	return Vector3(CASE_R * 2.0, CASE_H, CASE_R * 2.0) * HERO

func _build() -> void:
	seconds = float(start_time)
	_body = gen(Node3D.new()) as Node3D
	_body.scale = Vector3.ONE * HERO
	var brass := toon("brass_polished")
	var steel := toon("blued_steel")
	# The case body stops 1.6 mm under the rim so the porcelain dial sits on top of it, inside the
	# bezel (a full-height case would cap the dial with brass).
	part(cyl(CASE_R, CASE_R * 0.96, CASE_H - 0.0016, 48), brass, Vector3(0, (CASE_H - 0.0016) * 0.5, 0), Vector3.ZERO, _body)
	part(torus(DIAL_R, CASE_R, 48, 10), brass, Vector3(0, CASE_H, 0), Vector3.ZERO, _body)                    # bezel
	part(cyl(DIAL_R, DIAL_R, 0.0008, 48), toon("porcelain"), Vector3(0, CASE_H - 0.0006, 0), Vector3.ZERO, _body)
	var crystal := part(cyl(DIAL_R, DIAL_R, 0.0006, 48), Mats.crystal_glass(), Vector3(0, CASE_H + 0.0015, 0), Vector3.ZERO, _body, false)
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pendant at XII (−Z): stem, crown, bow.
	part(cyl(0.0022, 0.0022, 0.004, 12), brass, Vector3(0, CASE_H * 0.5, -CASE_R - 0.002), Vector3(90, 0, 0), _body)
	part(cyl(0.0036, 0.0036, 0.0045, 18), brass, Vector3(0, CASE_H * 0.5, -CASE_R - 0.0055), Vector3(90, 0, 0), _body)
	part(torus(0.0068, 0.0085, 24, 8), brass, Vector3(0, CASE_H * 0.5, -CASE_R - 0.014), Vector3(0, 0, 0), _body)
	# Hunter lid: a shallow brass dome hinged at IX (−X), open 110°; a hinge knuckle and the lid's
	# lift spring catch at its free edge.
	var hinge := gen(Node3D.new(), _body) as Node3D
	hinge.name = "LidHinge"
	hinge.position = Vector3(-CASE_R, CASE_H, 0)
	hinge.rotation_degrees = Vector3(0, 0, LID_OPEN_DEG)
	part(lathe(PackedVector2Array([Vector2(CASE_R, 0.0), Vector2(CASE_R * 0.97, 0.0016), Vector2(CASE_R * 0.8, 0.0034),
		Vector2(CASE_R * 0.45, 0.0042), Vector2(0, 0.0044)]), 40), brass, Vector3(CASE_R, 0, 0), Vector3.ZERO, hinge)
	part(cyl(CASE_R * 0.995, CASE_R * 0.995, 0.0007, 40), toon("brass_brushed"), Vector3(CASE_R, -0.0003, 0), Vector3.ZERO, hinge)
	part(torus(CASE_R * 0.55, CASE_R * 0.6, 32, 4), brass, Vector3(CASE_R, 0.0038, 0), Vector3.ZERO, hinge)
	part(cyl(0.0016, 0.0016, 0.012, 10), brass, Vector3(-CASE_R, CASE_H, 0), Vector3(90, 0, 0), _body)
	part(box(Vector3(0.002, 0.0012, 0.003)), brass, Vector3(CASE_R * 2.0 + 0.0008, 0.0008, 0), Vector3.ZERO, hinge)
	# Markers: batons every hour (long at the quarters), numerals XII / III / VI / IX.
	var face_y := CASE_H - 0.0001
	for i in 12:
		var a := TAU * float(i) / 12.0
		var quarter := i % 3 == 0
		var len := 0.0042 if quarter else 0.0028
		var r := DIAL_R - 0.0016 - len * 0.5
		part(box(Vector3(0.0009 if quarter else 0.0006, 0.0002, len)), steel,
			Vector3(sin(a) * r, face_y, -cos(a) * r), Vector3(0, -rad_to_deg(a), 0), _body, false)
	var numerals := ["XII", "III", "VI", "IX"]
	for q in 4:
		var a := TAU * float(q) / 4.0
		var r := DIAL_R - 0.0098
		writing(numerals[q], Vector3(sin(a) * r, face_y + 0.0002, -cos(a) * r), 3.0, 0.012, HORIZONTAL_ALIGNMENT_CENTER, _body, Color("182438"))
	# Hands (pivot at the centre, pointing −Z at zero).
	_hour = _hand(0.0110, 0.0017, face_y + 0.0004, steel)
	_minute = _hand(0.0168, 0.0012, face_y + 0.0007, steel)
	_second = _hand(0.0185, 0.0005, face_y + 0.0010, steel)
	part(cyl(0.0012, 0.0012, 0.0014, 12), steel, Vector3(0, face_y + 0.0008, 0), Vector3.ZERO, _body)
	# Chain: 20 cm of burnished links off the bow, coiled loosely round the case (a widening
	# spiral, ≈ 0.9 turn), ending in a T-bar. Laid out at desk scale, outside the scaled body.
	chain = gen(Node3D.new()) as Node3D
	var link_mat := toon("brass_chain")
	var bow := Vector3(0, 0.0026, -(CASE_R + 0.017) * HERO)
	var r0 := bow.length() + 0.006
	var a0 := atan2(bow.x, -bow.z)
	var pitch := 0.0108
	var n := int(CHAIN_LEN / pitch)
	var prev := bow
	for i in n:
		var t := float(i + 1) / float(n)
		var r := r0 + 0.018 * t
		var a := a0 + (CHAIN_LEN * t) / ((r0 + r) * 0.5)
		var p := Vector3(sin(a) * r, 0.0026, -cos(a) * r)
		var dir := p - prev
		var yaw := atan2(dir.x, dir.z) if dir.length() > 1e-5 else 0.0
		# Heavy round links (wire Ø 3.4 mm), each turned 90° to the last.
		part(torus(0.0040, 0.0074, 16, 8), link_mat, p, Vector3(90 if i % 2 == 0 else 0, rad_to_deg(yaw), 0), chain, false)
		prev = p
	part(box(Vector3(0.028, 0.0045, 0.0045)), link_mat, prev, Vector3(0, rad_to_deg(atan2(prev.x, -prev.z)), 0), chain, false)
	# Nothing here casts a shadow (a 21 mm case this close to the lamp shows point-shadow acne
	# on the desk); a soft contact decal seats the case instead.
	_no_shadows(self)
	contact_shadow(Vector2(CASE_R * 3.2 * HERO, CASE_R * 2.0 * HERO + 0.03), 0.55)
	_update_hands()

func _hand(length: float, width: float, y: float, mat: Material) -> Node3D:
	var pivot := gen(Node3D.new(), _body) as Node3D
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
	return global_transform * Vector3(0, CASE_H * HERO, 0)

## Held (to the eye, or in the hand): the chain hangs out of view behind the fingers; the contact
## shadow stays on the desk only.
func set_held(on: bool) -> void:
	if is_instance_valid(chain):
		chain.visible = not on
	set_contact(not on)

## Taken along in the right hand (the player re-parents it): it stays visible.
func take() -> void:
	taken = true
	set_held(true)
	set_examine_layer(false)
