extends WorldRuleSystem
## Resident rule S-06 — pillar winding and spin cuts (docs/design/world-rules-quantum-spin.md §3).
## It wakes wherever a BranchCutPlane3D (group "branch_cut") or a linked PortalPort3D seam (group
## "portal_seam") stands, and nowhere else.
##
## Every physics step it follows the player's body from where it was to where it is now:
##   a branch cut crossed  turns that cut's phase by ±1 (mod its modulus), counts the lap in its
##                         winding number and its turn tail ("LLLRR"); an anchor holding the cut
##                         (fact anchored_<axis>, written by the quantum rule) stops it turning
##   leaving a cut's home  puts the cut back to its start, unless an anchor holds it
##   a seam walked into    (against its arrow) carries the player to the linked port: the corridor
##                         loop closes after three corners, not four
## and writes on the shared facts board phase_<axis>, winding_<axis>, tail_<axis>, the global
## spin_tail and pillar_orbit_complete (rulebook S-06). What the phase changes is up to the fact
## readers in the room (FactSwitch3D, PortalPort3D gates) and what shows it to the player is a
## PhaseIndicator3D — the audit insists that every cut has one.

signal crossed(cut: Node, direction: int)
signal seamed(port: Node)
signal reset_home(cut: Node)

const RULE_ID := "S-06"
const TITLE_ZH := "绕柱换叶 · 自旋割线"
const TITLE_EN := "Pillar winding · spin cuts"
const TAGS := ["branch_cut", "portal_seam"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")
## A body moving further than this in one step was put somewhere (spawn, story), not walking.
const MAX_STEP := 1.5
## Where on the body the crossing is judged (above the feet, below the head).
const BODY_HEIGHT := 0.9
const TAIL_MAX := 16

var cuts: Array[BranchCutPlane3D] = []
var seams: Array[PortalPort3D] = []
var spin_tail := ""
var seam_trips := 0
var sounds := true

var _prev := Vector3.INF
var _voice: AudioStreamPlayer3D

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	for n in nodes:
		if n is BranchCutPlane3D:
			cuts.append(n)
		elif n is PortalPort3D:
			seams.append(n)

func cut(axis: String) -> BranchCutPlane3D:
	for c in cuts:
		if c.fact_id() == axis:
			return c
	return null

func anchored(c: BranchCutPlane3D) -> bool:
	return bool(host.fact("anchored_" + c.fact_id(), false))

## Forget where the body was (after the story puts the player somewhere).
func lose_track() -> void:
	_prev = Vector3.INF

func step(_delta: float) -> void:
	if suspended:
		return
	var p := host.player()
	if p == null:
		_prev = Vector3.INF
		return
	var now := p.global_position + Vector3(0, BODY_HEIGHT, 0)
	if _prev == Vector3.INF or _prev.distance_to(now) > MAX_STEP:
		_prev = now
		_check_home(now)
		return
	var from := _prev
	_prev = now
	follow(from, now, p)

## Judge one move of the body (world points at body height). Tests call it with made-up moves.
func follow(from: Vector3, now: Vector3, body: Node3D = null) -> void:
	for s in seams:
		if not s.is_inside_tree() or not s.is_open() or s.linked() == null:
			continue
		if s.crossing(from, now) < 0:
			var xf := s.seam_transform()
			if body != null:
				_carry(body, xf)
				_prev = body.global_position + Vector3(0, BODY_HEIGHT, 0)
			seam_trips += 1
			seamed.emit(s)
			return
	for c in cuts:
		if not c.is_inside_tree():
			continue
		var d := c.crossing(from, now)
		if d == 0:
			continue
		if c.cross(d, anchored(c)):
			spin_tail = (spin_tail + c.token(d)).right(TAIL_MAX)
			_play(Sound.lamp_click(), c.global_position + Vector3(0, 1.4, 0), -10.0)
			crossed.emit(c, d)
	_check_home(now)

func _carry(body: Node3D, xf: Transform3D) -> void:
	if body.has_method(&"teleport_by"):
		body.teleport_by(xf)
	else:
		body.global_transform = xf * body.global_transform

func _check_home(at: Vector3) -> void:
	for c in cuts:
		if c.home_size == Vector3.ZERO or not c.is_inside_tree() or c.in_home(at) or anchored(c):
			continue
		if c.reset():
			_play(Sound.latch(), c.global_position + Vector3(0, 1.4, 0), -8.0)
			reset_home.emit(c)

func facts() -> Dictionary:
	var out := {"spin_tail": spin_tail}
	var orbit := false
	for c in cuts:
		var id := c.fact_id()
		out["phase_" + id] = c.phase
		out["winding_" + id] = c.winding
		out["tail_" + id] = c.tail
		# Passed on as read (false when no anchor targets the cut), so gates can always name it.
		out["anchored_" + id] = anchored(c)
		if c.winding != 0:
			orbit = true
	out["pillar_orbit_complete"] = orbit
	return out

func capture() -> Dictionary:
	var out := {"spin_tail": spin_tail, "cuts": {}}
	for c in cuts:
		out.cuts[c.fact_id()] = c.capture_state()
	return out

func restore(snap: Dictionary) -> void:
	spin_tail = str(snap.get("spin_tail", ""))
	for c in cuts:
		if snap.get("cuts", {}).has(c.fact_id()):
			c.restore_state(snap.cuts[c.fact_id()])
	_prev = Vector3.INF

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	for c in cuts:
		out.append_array(c.rule_warnings())
		var id := c.fact_id()
		if seen.has(id):
			continue
		seen[id] = true
		var shown := false
		for r in host.readers:
			if r is PhaseIndicator3D and _names_axis(str(r.expression), id):
				shown = true
				break
		if not shown:
			out.append("Branch cut '%s' has no PhaseIndicator3D in the room reading it: the player must see the leaf turn." % id)
	for s in seams:
		out.append_array(s.rule_warnings())
	return out

static func _names_axis(expression: String, axis: String) -> bool:
	for k in ["phase_", "winding_", "tail_"]:
		var at: int = expression.find(k + axis)
		while at >= 0:
			var end: int = at + (k + axis).length()
			if end >= expression.length() or not _ident_char(expression.unicode_at(end)):
				return true
			at = expression.find(k + axis, end)
	return false

static func _ident_char(c: int) -> bool:
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95

func describe() -> String:
	var parts := PackedStringArray()
	for c in cuts:
		parts.append("%s %d/%d w%+d%s" % [c.fact_id(), c.phase, c.modulus, c.winding, " ⚓" if anchored(c) else ""])
	return "%d cuts (%s) · %d seams · tail %s" % [cuts.size(), ", ".join(parts), seams.size(), spin_tail if spin_tail != "" else "-"]

func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if not sounds or not is_inside_tree():
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 4.0
		_voice.max_distance = 30.0
		add_child(_voice)
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.global_position = at
	_voice.play()
