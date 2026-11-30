extends RefCounted
## Free-roam inner voice after the 2.5 s wake-up on the west-wing cot (pre-first-sortie only).
## The player is never steered: each line is earned by where they look or what they pick up, and
## at most one line is on screen at a time. Lines the player walks away from are simply dropped.
##
##   A  look up at the vault, or step out of the west wing (fallback)      → "church with beds?"
##   B  ~4.5 s of free time                                                → "memory is blank"
##   C  gaze at / pick up the bedside watch or lamp      (skippable)       → "not a kidnapping"
##   D  gaze at the other empty beds / read the rules copy (optional)      → "alone" / "eight rules"

const R18n := preload("res://framework/ui/R18n.gd")

const LINES := {
	"wake_arches": ["石拱，尖窗……像一座教堂。可哪有教堂在侧廊摆着一排床？",
		"Stone arches, lancet windows... like a church. But what church keeps a row of beds in its side aisle?"],
	"wake_memory": ["我昨晚……睡在哪来着？……想不起来。醒来之前的记忆，干干净净空了一块。",
		"Where did I sleep last night...? I can't remember. Everything before waking is just... a clean blank."],
	"wake_not_taken": ["绑架？……不对。没捆，没搜身，怀表和灯都留在手边。",
		"Kidnapped? ...No. Not tied, not searched—the watch and the lamp were left right by my hand."],
	"wake_empty_beds": ["不止一张床。可现在整间屋子安静得像只剩我一个。",
		"More than one bed. Yet the whole room is so quiet it's as if I'm the only one left."],
	"wake_rules_copy": ["没有署名，只有八条守则……像是留给住在这里的人看的。",
		"No signature, just eight rules... as if left for whoever lives here."],
}

## Looking this far up (camera forward.y) reads as "raising the eyes to the vault".
const LOOK_UP_Y := 0.42
## Leaving the west wing: this far east (+x) of the wake cot is the nave side of the screen.
const WING_EXIT_DX := 3.6
const MEMORY_AFTER := 4.5
const GAZE_DOT := 0.93
const GAZE_HOLD := 0.4
const BEDSIDE_REACH := 2.8
const BEDS_REACH := 7.0
const LINE_GAP := 1.0

var active := false
var elapsed := 0.0
var fired: Dictionary = {}

var _cot := Vector3.ZERO
var _bedside: Array[Vector3] = []
var _beds: Array[Vector3] = []
var _queue: Array[String] = []
var _gaze := {}
var _since_line := 99.0
var _left_wing := false
var _dropped: Dictionary = {}

## cot: wake-cot anchor; bedside: watch/lamp points; beds: the other (empty) beds in the wing.
func begin(cot: Vector3, bedside: Array[Vector3], beds: Array[Vector3]) -> void:
	_cot = cot
	_bedside = bedside
	_beds = beds
	active = true
	elapsed = 0.0
	fired.clear()
	_queue.clear()
	_gaze.clear()
	_since_line = 0.0
	_left_wing = false
	_dropped.clear()

func stop() -> void:
	active = false
	_queue.clear()

## Player-driven trigger (E on a bedside item). Returns nothing; the line is queued.
func notice(id: String) -> void:
	if active:
		_want(id, true)

func has_fired(id: String) -> bool:
	return fired.has(id)

## Returns [id, text] when a line should be posted now, else [].
func tick(dt: float, cam: Camera3D, feet: Vector3, caption_busy: bool) -> Array:
	if not active or cam == null:
		return []
	elapsed += dt
	_since_line += dt
	var forward := -cam.global_transform.basis.z
	var eye := cam.global_position

	if not _left_wing and feet.x - _cot.x > WING_EXIT_DX:
		_left_wing = true
		# Walked straight out: the bedside and empty-bed thoughts are not forced on them.
		_drop("wake_not_taken")
		_drop("wake_empty_beds")
		_want("wake_arches")
	if elapsed > 0.6 and forward.y > LOOK_UP_Y:
		_want("wake_arches")
	if elapsed >= MEMORY_AFTER:
		_want("wake_memory")
	if not _left_wing:
		if _held("bedside", dt, _gazing_at(eye, forward, _bedside, BEDSIDE_REACH)):
			_want("wake_not_taken")
		if elapsed > 1.5 and _held("beds", dt, _gazing_at(eye, forward, _beds, BEDS_REACH)):
			_want("wake_empty_beds")

	if _queue.is_empty() or caption_busy or _since_line < LINE_GAP:
		return []
	var id: String = _queue.pop_front()
	fired[id] = true
	_since_line = 0.0
	return [id, R18n.pick(LINES[id][0], LINES[id][1])]

## forced: the player asked for it (picked something up), so a dropped line still plays.
func _want(id: String, forced := false) -> void:
	if fired.has(id) or _queue.has(id) or (_dropped.has(id) and not forced):
		return
	_queue.append(id)

func _drop(id: String) -> void:
	if not fired.has(id):
		_dropped[id] = true
		_queue.erase(id)

func _held(key: String, dt: float, on: bool) -> bool:
	_gaze[key] = (float(_gaze.get(key, 0.0)) + dt) if on else 0.0
	return float(_gaze[key]) >= GAZE_HOLD

static func _gazing_at(eye: Vector3, forward: Vector3, points: Array[Vector3], reach: float) -> bool:
	for p in points:
		var to := p - eye
		var d := to.length()
		if d > 0.05 and d <= reach and forward.dot(to / d) >= GAZE_DOT:
			return true
	return false
