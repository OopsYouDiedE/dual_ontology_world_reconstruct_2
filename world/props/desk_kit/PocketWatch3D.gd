@tool
class_name PocketWatch3D
extends DeskProp3D
## Hunter-case pocket watch, hero scale (spec v2: drawn at Ø 80 mm so it reads from the shoulder
## cam): polished warm-brass case #C89B45 Ø 80 mm with its domed front lid hinged open at IX
## (110°, standing beside the dial), white porcelain dial with Roman numerals and a separate blued-steel seconds dial,
## crystal above the dial, crown and bow at XII, and an interleaved oval-link chain coiled
## loosely beside the case on the desk. Built at the true 50 mm and scaled 1.6× as one body, so
## every proportion stays a real watch's. Lies dial up, XII toward local −Z.
## Time runs from `start_time` (03:38 by default) unless `stopped` (rule 08: clocks stop together).

const CASE_R := 0.025
const CASE_H := 0.0085
const DIAL_R := 0.0238
## Hero scale: the whole watch is drawn 1.6× (Ø 50 → 80 mm).
const HERO := 1.6
## Chain length lying on the desk (m, hero scale).
const CHAIN_LEN := 0.32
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
var lid_hinge: Node3D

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
	# Stamped back, case band and bezel have distinct highlights when viewed edge-on.
	part(lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.022, 0), Vector2(0.024, 0.0007),
		Vector2(CASE_R, 0.0018), Vector2(CASE_R, 0.0057), Vector2(0.0244, 0.0064),
		Vector2(CASE_R, 0.0071), Vector2(CASE_R, 0.0077), Vector2(0.0245, 0.0084),
		Vector2(DIAL_R, 0.00865), Vector2(0, 0.00865)]), 64), brass, Vector3.ZERO, Vector3.ZERO, _body)
	part(torus(0.0241, 0.0247, 56, 8), toon("brass_brushed"), Vector3(0, 0.0064, 0), Vector3.ZERO, _body)
	part(cyl(DIAL_R, DIAL_R, 0.0006, 56), toon("porcelain"), Vector3(0, 0.0086, 0), Vector3.ZERO, _body)
	part(lathe(PackedVector2Array([Vector2(DIAL_R, 0.0101), Vector2(0.018, 0.0108),
		Vector2(0.009, 0.01115), Vector2(0, 0.01125)]), 56), Mats.crystal_glass(), Vector3.ZERO, Vector3.ZERO, _body, false)
	# Pendant at XII: a knurled crown and brass bow sharing a stem along −Z.
	var crown := Vector3(0, CASE_H * 0.5, -CASE_R - 0.0055)
	part(cyl(0.0022, 0.0022, 0.004, 12), brass, Vector3(0, crown.y, -CASE_R - 0.002), Vector3(90, 0, 0), _body)
	part(cyl(0.0034, 0.0034, 0.0045, 32), brass, crown, Vector3(90, 0, 0), _body)
	var flutes: Array[Transform3D] = []
	for i in 24:
		var angle := TAU * i / 24.0
		var spin := Basis(Vector3.BACK, angle)
		flutes.append(Transform3D(spin, crown + spin.x * 0.0034))
	part(copies(box(Vector3(0.0006, 0.00052, 0.0034)), flutes), brass, Vector3.ZERO, Vector3.ZERO, _body)
	part(torus(0.0068, 0.0085, 32, 10), brass, Vector3(0, crown.y, -CASE_R - 0.014), Vector3.ZERO, _body)
	# Hunter lid: a shallow brass dome hinged at IX (−X), open 110°; a hinge knuckle and the lid's
	# lift spring catch at its free edge.
	lid_hinge = gen(Node3D.new(), _body) as Node3D
	var hinge := lid_hinge
	hinge.name = "LidHinge"
	hinge.position = Vector3(-CASE_R, CASE_H, 0)
	hinge.rotation_degrees = Vector3(0, 0, LID_OPEN_DEG)
	part(lathe(PackedVector2Array([Vector2(CASE_R, 0.0), Vector2(CASE_R * 0.97, 0.0016), Vector2(CASE_R * 0.8, 0.0034),
		Vector2(CASE_R * 0.45, 0.0042), Vector2(0, 0.0044)]), 40), brass, Vector3(CASE_R, 0, 0), Vector3.ZERO, hinge)
	part(cyl(CASE_R * 0.995, CASE_R * 0.995, 0.0007, 48), toon("brass_brushed"), Vector3(CASE_R, -0.0003, 0), Vector3.ZERO, hinge)
	# The inner cover is engine-turned around a small plain cartouche.
	for r in [0.0072, 0.0146, 0.0208, 0.0228]:
		part(torus(r, r + 0.00042, 48, 6), brass, Vector3(CASE_R, -0.00072, 0), Vector3.ZERO, hinge)
	part(torus(CASE_R * 0.55, CASE_R * 0.6, 32, 4), brass, Vector3(CASE_R, 0.0038, 0), Vector3.ZERO, hinge)
	part(cyl(0.0016, 0.0016, 0.012, 10), brass, Vector3(-CASE_R, CASE_H, 0), Vector3(90, 0, 0), _body)
	part(box(Vector3(0.002, 0.0012, 0.003)), brass, Vector3(CASE_R * 2.0 + 0.0008, 0.0008, 0), Vector3.ZERO, hinge)
	# A fine railway track leaves room for the Roman chapter ring and recessed seconds register.
	var face_y := 0.00894
	var ink := toon("ink")
	ink.set_shader_parameter("albedo", Color("26374a"))
	var track_r := DIAL_R - 0.001
	for r in [track_r - 0.00165, track_r]:
		part(torus(r - 0.00010, r, 80, 4), ink, Vector3(0, face_y, 0), Vector3.ZERO, _body, false)
	_dial_ticks(60, track_r - 0.00008, Vector3(0, face_y, 0), 0.00012, 0.00145, ink)
	var numerals := ["XII", "I", "II", "III", "IV", "V", "", "VII", "VIII", "IX", "X", "XI"]
	for i in numerals.size():
		if numerals[i].is_empty(): # The seconds register occupies VI.
			continue
		var a := TAU * i / 12.0
		var r := track_r - 0.004
		var glyph := writing(numerals[i], Vector3(sin(a) * r, face_y + 0.0002, -cos(a) * r),
			4.1, 0.009, HORIZONTAL_ALIGNMENT_CENTER, _body, Color("192537"))
		glyph.font = ThemeDB.fallback_font
		glyph.basis = Basis(Vector3.UP, -a) * glyph.basis
	var seconds_center := Vector3(0, face_y, 0.0125)
	var seconds_r := 0.0052
	part(cyl(seconds_r, seconds_r, 0.00015, 40), toon("porcelain"), seconds_center, Vector3.ZERO, _body, false)
	part(torus(seconds_r - 0.00017, seconds_r, 40, 5), ink, seconds_center + Vector3.UP * 0.00018, Vector3.ZERO, _body, false)
	_dial_ticks(24, seconds_r - 0.00028, seconds_center + Vector3.UP * 0.00018, 0.000115, 0.0006, ink)
	# The blue hands are two main arbors and a separate short seconds arbor at six.
	_hour = _hand(0.0108, 0.0022, Vector3(0, face_y + 0.0004, 0), steel)
	_minute = _hand(0.0165, 0.00165, Vector3(0, face_y + 0.0007, 0), steel)
	_second = _hand(0.00412, 0.00059, seconds_center + Vector3.UP * 0.00049, steel)
	part(cyl(0.0014, 0.0014, 0.0012, 14), steel, Vector3(0, face_y + 0.00065, 0), Vector3.ZERO, _body, false)
	part(cyl(0.0006, 0.0006, 0.0006, 12), steel, seconds_center + Vector3.UP * 0.00043, Vector3.ZERO, _body, false)
	_build_chain(toon("brass_chain"))
	# Nothing here casts a shadow (a 21 mm case this close to the lamp shows point-shadow acne
	# on the desk); a soft contact decal seats the case instead.
	_no_shadows(self)
	contact_shadow(Vector2(CASE_R * 3.2 * HERO, CASE_R * 2.0 * HERO + 0.03), 0.55)
	_update_hands()

func _dial_ticks(count: int, radius: float, center: Vector3, width: float, length: float, mat: Material) -> void:
	var marks: Array[Transform3D] = []
	for i in count:
		var angle := TAU * float(i) / count
		var major := i % maxi(1, count / 12) == 0
		var size := Vector3(width * (1.95 if major else 1.0), 0.000085, length * (1.0 if major else 0.62))
		var r := radius - size.z * 0.5
		marks.append(Transform3D(Basis(Vector3.UP, -angle) * Basis.from_scale(size),
			center + Vector3(sin(angle) * r, 0, -cos(angle) * r)))
	part(copies(box(Vector3.ONE), marks), mat, Vector3.ZERO, Vector3.ZERO, _body, false)

func _build_chain(mat: Material) -> void:
	chain = gen(Node3D.new()) as Node3D
	chain.name = "WatchChain"
	# Start inside the watch bow, then turn through a spiral with 13 mm between runs.
	var start := Vector3(0, 0, -(CASE_R + 0.014) * HERO)
	var coil_center := start + Vector3(0, 0, -0.048)
	var angle := 0.0
	var travelled := 0.0
	var pitch := 0.0066
	var link_mesh := copies(torus(0.0028, 0.0049, 16, 8),
		[Transform3D(Basis.from_scale(Vector3(0.67, 1, 1.19)), Vector3.ZERO)])
	var links: Array[Transform3D] = []
	while travelled < CHAIN_LEN:
		var r := maxf(0.010, 0.048 - 0.013 * angle / TAU)
		var radial := Vector3(sin(angle), 0, cos(angle))
		var tangent := (Vector3(cos(angle), 0, -sin(angle)) * r - radial * (0.013 / TAU)).normalized()
		var p := coil_center + radial * r
		var rolled := links.size() % 2 == 0
		p.y = 0.0037 if rolled else 0.00145
		var frame := Basis(Vector3.UP.cross(tangent), Vector3.UP, tangent) * Basis(Vector3.BACK, deg_to_rad(64.0 if rolled else 5.0))
		links.append(Transform3D(frame, p))
		angle += pitch / r
		travelled += pitch
	part(copies(link_mesh, links), mat, Vector3.ZERO, Vector3.ZERO, chain, false)
	var end := links[-1]
	var swivel := part(torus(0.0019, 0.0034, 16, 6), mat, end.origin + end.basis.z * pitch * 0.8, Vector3.ZERO, chain, false)
	swivel.basis = end.basis

func _hand(length: float, width: float, origin: Vector3, mat: Material) -> Node3D:
	var pivot := gen(Node3D.new(), _body) as Node3D
	pivot.position = origin
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := PackedVector3Array([Vector3(0, 0, -length), Vector3(width * 0.5, 0, -length * 0.62),
		Vector3(width * 0.21, 0, length * 0.17), Vector3(-width * 0.21, 0, length * 0.17),
		Vector3(-width * 0.5, 0, -length * 0.62)])
	for i in range(1, edge.size() - 1):
		for v in [edge[0], edge[i], edge[i + 1]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	part(st.commit(), mat, Vector3.ZERO, Vector3.ZERO, pivot, false)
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
