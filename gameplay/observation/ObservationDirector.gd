extends Node
class_name ObservationDirector
## Observation hold: a piece of a room (ObservedSector3D) keeps its shape only while something
## holds it. Four holders, one job each:
##   pin     a coin or a wedge in one of its sockets: holds in the dark, through walls, unwatched
##   light   a lit SwitchLamp3D within hold range: holds everything it reaches
##   gaze    the player's eyes on it, in at least a glow: freezes it where it is
##   mirror  holds nothing; it only folds a gaze or a lamp's light once (RelayMirror3D)
## and, under the resident quantum rule (S-02, docs/design/world-rules-quantum-spin.md):
##   anchor  a QuantumAnchor3D (light circuit, mirror frustum, pinned photograph) holds its
##           targets from wherever it is — and pins the phase of a branch cut it targets
##   lock    a one-shot subject (QuantumSubject ONE_SHOT_LOCK) that has collapsed holds itself
## Whatever nothing holds and nobody watches drifts and, in time, becomes its next shape. Closing
## the eyes (hold B) takes the gaze off the whole room at once and hurries that along.
##
## The judging is logic only (CPU ranges, cones and physics rays): it never reads pixels, so it
## runs the same headless. The quantum rule (gameplay/observation/QuantumRule.gd) binds it and
## steps it for every level that has a quantum piece; author one in the scene to tune it, or let
## the rule make one.

signal sector_flipped(sector: Node, from: int, to: int)
## Eyes shut and nothing more will change: safe to open them.
signal settled()
signal eyes_changed(closed: bool)
signal pins_changed()
signal lamp_switched(lamp: Node)
## A one-shot subject collapsed for good (walked through, or the story's ritual).
signal sector_collapsed(sector: Node)
signal anchor_switched(anchor: Node)

const Optics := preload("res://world/observation/ObservationOptics.gd")
const Sector := preload("res://world/observation/ObservedSector3D.gd")
const Veil := preload("res://gameplay/observation/EyelidVeil.gd")
const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const UnifiedInput := preload("res://framework/level/AcademyUnifiedInput.gd")

const LAMP_ACTION := "obs_lamp:"
const SOCKET_ACTION := "obs_socket:"
const MIRROR_ACTION := "obs_mirror:"
const ANCHOR_ACTION := "obs_anchor:"
const COLLAPSE_ACTION := "obs_collapse:"

## Half angle of what counts as "looking at" (wide enough to cover screen-edge peripheral vision).
@export_range(10.0, 80.0, 1.0) var view_half_angle := 52.0
## Automatically widen the sight cone to cover the active Camera3D's horizontal half-FOV (+2° margin).
@export var match_camera_fov := true
## A watched thing stays watched this long after the gaze slips off it (mouse jitter is not a choice).
@export_range(0.0, 1.0, 0.05) var gaze_grace := 0.4
@export_range(0.05, 1.5, 0.05) var closing_seconds := 0.35
@export_flags_3d_physics var sight_mask := 1
## Whether the player may close their eyes with the key (a story can hold it back).
@export var allow_close_eyes := true
@export var sounds := true

var scope: Node
var player: Node3D
## Callable() -> Transform3D of the eye; default: the player's camera.
var eye_provider := Callable()
var sectors: Array = []
var lamps: Array = []
var mirrors: Array = []
var sockets: Array = []
var anchors: Array = []
## Fact id of every anchor target (sector ids, branch cut axes) → held by an anchor right now.
var anchored := {}
## The room as authored, before any saved collapse was put back (a testbed's full reset).
var authored := {}
## Pins in the player's pocket ("coin" / "wedge"), last taken last.
var carried: Array[String] = []
var eye_amount := 0.0
var eyes_closed := false
## -1 = the key decides; 0 / 1 = a story holds the eyes open / shut.
var forced_eyes := -1
var veil: Control

var _suspended := {}
var _last_seen := {}
var _clock := 0.0
var _closure_busy := false
var _closure_settled := false
var _start := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _quiet := false

# ── setup ────────────────────────────────────────────────────────────────────

## `scope_node`: the scene subtree to judge. `eye`: optional Callable() -> Transform3D.
func bind(scope_node: Node, player_node: Node3D, eye := Callable()) -> void:
	scope = scope_node
	player = player_node
	eye_provider = eye
	sectors.clear()
	lamps.clear()
	mirrors.clear()
	sockets.clear()
	anchors.clear()
	var visited_roots := {}
	_walk(scope, visited_roots)
	for s in sectors:
		if not s.variant_changed.is_connected(_on_variant_changed):
			s.variant_changed.connect(_on_variant_changed.bind(s))
			s.stage_changed.connect(_on_stage_changed.bind(s))
		if s.has_signal(&"collapsed") and not s.collapsed.is_connected(_on_collapsed):
			s.collapsed.connect(_on_collapsed.bind(s))
	anchored.clear()
	for a in anchors:
		for id in a.target_ids():
			anchored[id] = false
	_update_anchors(eye_transform(), _space())
	UnifiedInput.ensure_default_actions()
	_start = capture()
	authored = _start.duplicate(true)
	refresh_prompts()

## Make the room as it is now the state a plain restore() goes back to (after saved collapses).
func rebase_start() -> void:
	_start = capture()

func _walk(node: Node, visited: Dictionary) -> void:
	var iid := node.get_instance_id()
	if visited.has(iid):
		return
	visited[iid] = true
	if node.has_method(&"observation_kind"):
		match str(node.observation_kind()):
			"sector": sectors.append(node)
			"lamp": lamps.append(node)
			"mirror": mirrors.append(node)
			"socket": sockets.append(node)
			"anchor": anchors.append(node)
	for c in node.get_children():
		_walk(c, visited)
	if node.has_method(&"variant_nodes"):
		for v in node.variant_nodes():
			if v is Node and (v as Node).get_parent() == null:
				_walk(v as Node, visited)

## The eyelids are drawn under the level's own UI (captions stay readable with eyes shut).
func attach_veil(ui_layer: Node) -> void:
	veil = Veil.new()
	ui_layer.add_child(veil)
	ui_layer.move_child(veil, 0)

func sector(id: String) -> Node:
	return _find(sectors, id)

func lamp(id: String) -> Node:
	return _find(lamps, id)

func mirror(id: String) -> Node:
	return _find(mirrors, id)

func socket(id: String) -> Node:
	return _find(sockets, id)

func anchor(id: String) -> Node:
	return _find(anchors, id)

func _find(list: Array, id: String) -> Node:
	for n in list:
		if n.resolved_id() == id:
			return n
	return null

# ── judging ──────────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if scope != null:
		step(delta)

## One observation step (also what tests drive).
func step(delta: float) -> void:
	_clock += delta
	# An open menu or a story beat freezes the whole transaction: nothing drifts behind a pause.
	if not _suspended.is_empty():
		return
	_update_eyes(delta)
	var eye := eye_transform()
	var space := _space()
	_update_anchors(eye, space)
	var due := false
	for s in sectors:
		if not s.is_inside_tree():
			continue
		var blocked: bool = is_instance_valid(player) and s.player_inside(player.global_position)
		s.advance(_holders(s, eye, space), delta, eyes_closed, blocked)
		if s.hold_state == Sector.Hold.DRIFT and not s.spent and not blocked and s.next_variant() != s.variant:
			due = true
	if not eyes_closed:
		_closure_busy = false
		_closure_settled = false
	elif due:
		_closure_busy = true
	elif _closure_busy and not _closure_settled:
		_closure_settled = true
		_play(Sound.latch(), eye.origin - eye.basis.z * 1.5, -4.0)
		settled.emit()

func eye_transform() -> Transform3D:
	if eye_provider.is_valid():
		return eye_provider.call()
	var cam := _active_camera()
	if cam != null:
		return cam.global_transform
	return Transform3D.IDENTITY

func _active_camera() -> Camera3D:
	if is_instance_valid(player) and player.get("camera") is Camera3D:
		return player.get("camera") as Camera3D
	if is_inside_tree():
		return get_viewport().get_camera_3d()
	return null

## Effective sight cone half-angle: covers the active camera's horizontal half-FOV (+2° margin)
## when `match_camera_fov` is enabled so objects at the screen edge never pop in peripheral vision.
func effective_view_half_angle() -> float:
	if not match_camera_fov:
		return view_half_angle
	var cam := _active_camera()
	if cam == null:
		return view_half_angle
	return maxf(view_half_angle, Optics.camera_horizontal_half_fov(cam, view_half_angle) + 2.0)

func _space() -> PhysicsDirectSpaceState3D:
	var n := scope as Node3D
	if n == null or not n.is_inside_tree():
		return null
	return n.get_world_3d().direct_space_state

func _update_eyes(delta: float) -> void:
	var want := false
	if forced_eyes >= 0:
		want = forced_eyes == 1
	elif allow_close_eyes and InputMap.has_action(UnifiedInput.ACTION_CLOSE_EYES):
		want = Input.is_action_pressed(UnifiedInput.ACTION_CLOSE_EYES)
	eye_amount = move_toward(eye_amount, 1.0 if want else 0.0, delta / maxf(closing_seconds, 0.01))
	if is_instance_valid(veil):
		veil.amount = eye_amount
	var closed := eye_amount >= 0.999
	if closed != eyes_closed:
		eyes_closed = closed
		eyes_changed.emit(closed)

## Which anchor targets are held this step. A mirror holds only for open eyes and reflected targets.
func _update_anchors(eye: Transform3D, space: PhysicsDirectSpaceState3D = null) -> void:
	for id in anchored:
		anchored[id] = false
	for a in anchors:
		if not a.is_inside_tree():
			continue
		if a.mode == QuantumAnchor3D.Mode.MIRROR_FRUSTUM and eye_amount >= 0.6:
			continue
		for t in a.target_nodes():
			if t.has_method(&"fact_id") and a.holds_target(t, eye, space, player, sight_mask):
				anchored[str(t.fact_id())] = true

func is_anchored(id: String) -> bool:
	if bool(anchored.get(id, false)):
		return true
	var norm := FactExpression.sanitize_id(id)
	for k in anchored:
		if bool(anchored[k]) and FactExpression.sanitize_id(str(k)) == norm:
			return true
	return false

func _holders(s: Node, eye: Transform3D, space: PhysicsDirectSpaceState3D) -> int:
	var mask := 0
	if is_anchored(s.fact_id()) or is_anchored(s.resolved_id()):
		mask |= Sector.BY_ANCHOR
	for k in sockets:
		if k.is_inside_tree() and k.holds_sector() and k.sector() == s:
			mask |= Sector.BY_PIN
			break
	var points: PackedVector3Array = s.sample_points()
	var direct := Optics.GRADE_NONE
	var folded := Optics.GRADE_NONE
	for l in lamps:
		if not l.lit or not l.is_inside_tree():
			continue
		var from: Vector3 = l.origin()
		for p in points:
			if direct < Optics.GRADE_HOLD:
				var g: int = l.grade(p, from.distance_to(p))
				if g > direct and Optics.segment_clear(space, from, p, [s, l], sight_mask):
					direct = g
			if folded < Optics.GRADE_HOLD:
				for m in mirrors:
					if not m.is_inside_tree() or not m.relays():
						continue
					var fold := Optics.fold_point(from, p, m.glass_transform(), m.size * 0.5)
					if fold.is_empty():
						continue
					var gm: int = l.grade(fold.point, fold.length)
					if gm > folded and Optics.segment_clear(space, from, fold.point, [l, m], sight_mask) \
							and Optics.segment_clear(space, fold.point, p, [s, m], sight_mask):
						folded = gm
	s.light_grade = maxi(direct, folded)
	if direct == Optics.GRADE_HOLD:
		mask |= Sector.BY_LIGHT
	if folded == Optics.GRADE_HOLD:
		mask |= Sector.BY_MIRROR_LIGHT
	# Eyes hold nothing they cannot see: no light, no gaze.
	if eye_amount < 0.6 and s.light_grade >= Optics.GRADE_GLOW:
		var cone_half := effective_view_half_angle()
		var seen := 0
		var forward := -eye.basis.z
		var body := [s, player] if is_instance_valid(player) else [s]
		for p in points:
			if Optics.in_cone(eye.origin, forward, p, cone_half) and Optics.segment_clear(space, eye.origin, p, body, sight_mask):
				seen |= Sector.BY_GAZE
				break
		if seen == 0 and Optics.can_see_through_mirrors(eye, points, mirrors, space, s, player, cone_half, sight_mask):
			seen |= Sector.BY_MIRROR_GAZE
		if seen != 0:
			_last_seen[s] = [_clock, seen]
		elif _last_seen.has(s) and _clock - float(_last_seen[s][0]) <= gaze_grace:
			seen = int(_last_seen[s][1])
		mask |= seen
	else:
		_last_seen.erase(s)
	return mask

# ── eyes, pauses ─────────────────────────────────────────────────────────────

## A story shuts or opens the eyes (true / false), or hands them back to the key (null).
func force_eyes(closed) -> void:
	forced_eyes = -1 if closed == null else (1 if closed else 0)

## Freeze the judging for `reason` (open menu, blueprint, cut-scene); every reason must be lifted.
func set_suspended(reason: String, on: bool) -> void:
	if on:
		_suspended[reason] = true
	else:
		_suspended.erase(reason)

func is_suspended() -> bool:
	return not _suspended.is_empty()

# ── the player's hands ───────────────────────────────────────────────────────

## Level actions this system answers itself: obs_lamp:<id>, obs_socket:<id>,
## obs_mirror:<id>:left|right, obs_anchor:<id> (pin / unpin a photograph), obs_collapse:<id> (a
## one-shot subject's ritual). Returns false for anything else.
func handle_action(action_id: String) -> bool:
	if action_id.begins_with(ANCHOR_ACTION):
		return toggle_anchor(action_id.trim_prefix(ANCHOR_ACTION))
	if action_id.begins_with(COLLAPSE_ACTION):
		return collapse(action_id.trim_prefix(COLLAPSE_ACTION))
	if action_id.begins_with(LAMP_ACTION):
		return switch_lamp(action_id.trim_prefix(LAMP_ACTION))
	if action_id.begins_with(SOCKET_ACTION):
		return use_socket(action_id.trim_prefix(SOCKET_ACTION))
	if action_id.begins_with(MIRROR_ACTION):
		var parts := action_id.trim_prefix(MIRROR_ACTION).split(":")
		return turn_mirror(parts[0], -1 if parts.size() > 1 and parts[1] == "left" else 1)
	return false

func switch_lamp(id: String) -> bool:
	var l := lamp(id)
	if l == null or not l.switchable or is_suspended():
		return false
	l.toggle()
	_play(Sound.lamp_click(), l.origin(), -2.0)
	lamp_switched.emit(l)
	return true

## Take the pin that sits in the socket, or set down the last one taken.
func use_socket(id: String) -> bool:
	var k := socket(id)
	if k == null or not k.is_inside_tree() or is_suspended():
		return false
	if k.occupied():
		carried.append(k.take())
	elif not carried.is_empty():
		k.place(carried.pop_back())
	else:
		return false
	_play(Sound.lamp_click(), k.global_position, -8.0)
	refresh_prompts()
	pins_changed.emit()
	return true

func toggle_anchor(id: String) -> bool:
	var a := anchor(id)
	if a == null or is_suspended() or not a.toggle():
		return false
	_play(Sound.lamp_click(), (a as Node3D).global_position, -6.0)
	refresh_prompts()
	anchor_switched.emit(a)
	return true

## Collapse a one-shot subject for good (its ritual; walking through does it on its own).
## `silent`: a saved collapse put back on load — no sound, no story beat.
func collapse(id: String, silent := false) -> bool:
	var s := sector(id)
	if s == null or not s.has_method(&"collapse"):
		return false
	var loud := sounds
	if silent:
		sounds = false
		_quiet = true
	var ok: bool = s.collapse()
	sounds = loud
	_quiet = false
	return ok

func turn_mirror(id: String, steps: int) -> bool:
	var m := mirror(id)
	if m == null or is_suspended():
		return false
	m.turn(steps)
	return true

func refresh_prompts() -> void:
	for k in sockets:
		k.prompt(carried)

## No pin holds any part of the room.
func room_unpinned() -> bool:
	for k in sockets:
		if k.holds_sector():
			return false
	return true

## Any sector currently held by an active QuantumAnchor3D (using normalized fact IDs).
func room_anchor_held() -> bool:
	for s in sectors:
		if is_instance_valid(s) and is_anchored(s.fact_id()):
			return true
	return false

## Any sector currently held by strong light (direct or mirror-relayed SwitchLamp3D).
func room_lit_held() -> bool:
	for s in sectors:
		if is_instance_valid(s) and s.is_inside_tree() and (s.holders & (Sector.BY_LIGHT | Sector.BY_MIRROR_LIGHT)) != 0:
			return true
	return false

## Any active companion / teammate guarding the room inside `scope`.
func room_companion_watched() -> bool:
	if scope == null or not scope.is_inside_tree():
		return false
	for grp in [&"teammate", &"companion"]:
		for n in scope.get_tree().get_nodes_in_group(grp):
			if n is Node3D and n.is_inside_tree() and (n as Node3D).visible and (scope == n or scope.is_ancestor_of(n)):
				return true
	return false

## Facts for the rule engine (framework/rules), in RuleVocabulary's words:
## no pin, no active anchor, no strong holding light, and no watching companion holds the room.
func facts() -> Dictionary:
	return {
		"room_unanchored": room_unpinned() and not room_anchor_held() and not room_lit_held() and not room_companion_watched(),
	}

# ── state: capture / restore / readout ───────────────────────────────────────

func capture() -> Dictionary:
	var snap := {"sectors": {}, "collapsed": [], "sockets": {}, "lamps": {}, "mirrors": {}, "anchors": {}, "carried": carried.duplicate()}
	for s in sectors:
		snap.sectors[s.resolved_id()] = s.variant
		if s.has_method(&"is_collapsed") and s.is_collapsed():
			snap.collapsed.append(s.resolved_id())
	for a in anchors:
		snap.anchors[a.resolved_id()] = a.engaged
	for k in sockets:
		snap.sockets[k.resolved_id()] = k.pin_kind
	for l in lamps:
		snap.lamps[l.resolved_id()] = l.lit
	for m in mirrors:
		snap.mirrors[m.resolved_id()] = m.turn_deg
	return snap

## Put the room back exactly as captured (default: as it was at bind()).
func restore(snap := {}) -> void:
	var to: Dictionary = snap if not snap.is_empty() else _start
	var down: Array = to.get("collapsed", [])
	for s in sectors:
		s.reset_to(int(to.sectors.get(s.resolved_id(), s.variant)), down.has(s.resolved_id()))
	for a in anchors:
		a.engaged = bool(to.get("anchors", {}).get(a.resolved_id(), a.engaged))
	for k in sockets:
		k.pin_kind = str(to.sockets.get(k.resolved_id(), k.pin_kind))
	for l in lamps:
		l.lit = bool(to.lamps.get(l.resolved_id(), l.lit))
	for m in mirrors:
		m.turn_deg = float(to.mirrors.get(m.resolved_id(), m.turn_deg))
	carried.assign(to.get("carried", []))
	_last_seen.clear()
	_closure_busy = false
	_closure_settled = false
	refresh_prompts()
	pins_changed.emit()

static func holder_names(mask: int) -> PackedStringArray:
	var out := PackedStringArray()
	for pair in [[Sector.BY_PIN, "pin"], [Sector.BY_LIGHT, "light"], [Sector.BY_MIRROR_LIGHT, "mirror-light"],
			[Sector.BY_ANCHOR, "anchor"], [Sector.BY_LOCK, "lock"],
			[Sector.BY_GAZE, "gaze"], [Sector.BY_MIRROR_GAZE, "mirror-gaze"]]:
		if mask & int(pair[0]):
			out.append(pair[1])
	return out

func snapshot() -> Dictionary:
	var out := {"eyes_closed": eyes_closed, "eye_amount": eye_amount, "carried": carried.duplicate(),
		"suspended": is_suspended(), "sectors": {}, "lamps": {}, "sockets": {}, "mirrors": {}, "anchors": {},
		"anchored": anchored.duplicate()}
	for s in sectors:
		var q = s.quantum() if s.has_method(&"quantum") else null
		out.sectors[s.resolved_id()] = {
			"variant": s.variant_name(), "hold": ["held", "watched", "drift"][s.hold_state],
			"holders": holder_names(s.holders), "instability": s.instability, "stage": s.stage,
			"spent": s.spent, "light": s.light_grade, "flips": s.flips,
			"lifecycle": q.lifecycle_name() if q != null else "drift", "collapsed": q != null and q.collapsed,
		}
	for a in anchors:
		out.anchors[a.resolved_id()] = a.engaged
	for l in lamps:
		out.lamps[l.resolved_id()] = l.lit
	for k in sockets:
		out.sockets[k.resolved_id()] = k.pin_kind
	for m in mirrors:
		out.mirrors[m.resolved_id()] = m.turn_deg
	return out

# ── sound ────────────────────────────────────────────────────────────────────

func _on_variant_changed(from: int, to: int, s: Node) -> void:
	if s.is_inside_tree():
		_play(Sound.thud(), (s as Node3D).global_transform * s.sample_offset, 0.0)
	refresh_prompts()
	sector_flipped.emit(s, from, to)

func _on_collapsed(_variant: int, s: Node) -> void:
	if s.is_inside_tree():
		_play(Sound.latch(), (s as Node3D).global_transform * s.sample_offset, -2.0)
	refresh_prompts()
	sector_collapsed.emit(s)

## A collapse being put back from the save (listeners skip their story beats).
func is_quiet() -> bool:
	return _quiet

func _on_stage_changed(stage: int, s: Node) -> void:
	if stage > 0 and s.is_inside_tree():
		_play(Sound.creak(), (s as Node3D).global_transform * s.sample_offset, -9.0 + 3.0 * stage)

## A sound from a place in the room (the level's own story sounds share the voices).
func play_at(stream: AudioStream, at: Vector3, volume_db := 0.0) -> void:
	_play(stream, at, volume_db)

func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if not sounds or not is_inside_tree():
		return
	var voice: AudioStreamPlayer3D
	for v in _voices:
		if not v.playing:
			voice = v
			break
	if voice == null:
		if _voices.size() >= 6:
			return
		voice = AudioStreamPlayer3D.new()
		voice.unit_size = 4.0
		voice.max_distance = 30.0
		add_child(voice)
		_voices.append(voice)
	voice.stream = stream
	voice.volume_db = volume_db
	voice.global_position = at
	voice.play()
