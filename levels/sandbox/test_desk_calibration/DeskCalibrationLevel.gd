extends AcademyLevelBase
class_name DeskCalibrationLevel
## Desk calibration room (levels/sandbox/test_desk_calibration/test_desk_calibration.tscn): the hand-feel benchmark for the
## desk kit — a sheet of paper, a sealed letter, a hand lantern and a pocket watch on a walnut
## writing desk, at true scale, in the level's own look (AcademyLook desk_baseline).
## Story: the player leans over the desk, picks up the sheet left there and reads it; once it is
## read, the letter and the lantern (and, if they like, the watch) come along.
## Camera route C, four shots of one camera (storyboard spec v2): Explore_OTS -> Table_Focus_1P ->
## Item_Examine_1P -> Explore_Carry (lantern left hand, watch right hand), every hand-over
## 0.20-0.28 s. Spec: docs/design/desk-calibration-level.md.
##
## Keys: WASD walk (Shift hurry) · mouse look · E interact / take · Esc put back / stand up /
## release mouse · F read as plain text · wheel bring nearer · hold RMB raise the lantern ·
## R cover / uncover the lantern · Z swap shoulder.
## Calibration: F3 readout · F4 shoulder ↔ first person · F5 baseline ↔ Deco look ·
## F6 pale flame (rule 04 sample) · F7 Riso pulse · F2 blueprint.

const Overlay := preload("res://framework/ui/ExamineOverlay.gd")
const RenderProfile := preload("res://framework/rendering/AcademyRenderProfile.gd")
const LOOK_BASELINE := "res://framework/rendering/looks/desk_baseline.tres"
const LOOK_DECO := "res://framework/rendering/looks/desk_deco.tres"
const LOOK_RISO := "res://framework/rendering/looks/desk_riso_pulse.tres"
## A read counts once the sheet has been held up this long (or opened as plain text).
const READ_SECONDS := 1.2
const EXAMINE_IN := 0.20
const EXAMINE_OUT := 0.22
## Wheel range of the examine distance (m).
const EXAMINE_DIST_RANGE := Vector2(0.26, 0.40)
## The desk's soft lock is never drawn "through" the back of the hero's head: its anchor slides
## along the desk's front edge to the nearest point the hero's head and shoulders do not cover,
## and the lock fades out only while the whole edge is hidden.
const OCCLUDER_RADIUS := 0.24
const OCCLUDER_SPAN := Vector2(0.95, 1.80)
const DESK_ANCHOR_SLIDE := [0.0, 0.22, -0.22, 0.44, -0.44, 0.62, -0.62]

signal story_beat(beat: String)

var root: Node3D
var player: ShoulderPlayer3D
var props := {}               # prop_id -> DeskProp3D
var prop_interactables := {}  # prop_id -> AcademyInteractable
var desk_interactable: AcademyInteractable
var focus_eye: Marker3D
var examine_eye: Marker3D
var stand_spot: Marker3D
var overlay: ExamineOverlay
var examined: DeskProp3D
var note_read := false
var kit_ready := false
var beats: Array[String] = []

var _exam_rot := Basis()
var _exam_dist := 0.32
var _exam_t := 1.0
var _exam_from := Transform3D()
var _exam_leaving := false
var _exam_held := 0.0
var _focus_seen := false
var _readout: Label
var _readout_on := false
var _deco := false
var _exam_base := Basis()
var _exam_turn := Vector2.ZERO
var _desk_hidden := false
var _desk_anchor_home := Vector3.ZERO
## Examine fill: one warm-white lamp riding just above-left of the eye, no shadow, lighting render
## layer 18 only (the held prop joins that layer), so a sheet held up with its back to the
## lantern reads as warm paper, never as a grey-blue plate, and nothing else in the room changes
## (outside the 3-shadowed-light budget).
var _exam_fill: OmniLight3D
const EXAM_FILL_ENERGY := 0.65
## Examine depth of field: the desk behind the held prop goes soft but keeps the lamp and the
## watch readable as shapes.
var _dof: CameraAttributesPractical
const DOF_AMOUNT := 0.06

func define_level_manifest() -> Dictionary:
	return {
		"level_id": "desk_calibration",
		"title": "Desk Calibration Room",
		"allow_deep_lore": false,
		"capabilities": LevelPipeline.capabilities_for("expedition", {
			"allow_jump": false, "allow_stomp": false, "allow_teammate_call": false,
			"render_look": LOOK_BASELINE,
		}),
		"objects": [],
		"interactables": [],
		"triggers": [
			{"id": "trg_desk_focus", "how": "E 俯身检视桌面", "source_id": "desk", "condition": "距桌沿 ≤ 1.6 m 且未被主角遮挡", "effect": "0.26 s 平滑进入 1P 桌面聚焦", "dialogue_id": "dlg_desk_first"},
			{"id": "trg_note_read", "how": "拿起纸条阅读 ≥ 1.2 s 或按 F", "source_id": "note", "condition": "首次", "effect": "解锁信 / 提灯 / 怀表", "dialogue_id": "dlg_note_read"},
			{"id": "trg_kit_ready", "how": "信与提灯都已带上", "source_id": "letter+lantern", "condition": "两件齐", "effect": "标定流程完成", "dialogue_id": "dlg_kit_ready"},
		],
		"dialogues": [
			{"id": "dlg_desk_first", "speaker": "", "text_zh": "桌上端端正正压着一张纸，像是专门留给谁的。", "text_en": "A sheet laid squarely on the desk, as if left for someone."},
			{"id": "dlg_note_read", "speaker": "", "text_zh": "墨还没干透。写字的人刚走不久。", "text_en": "The ink isn't quite dry. Whoever wrote this hasn't been gone long."},
			{"id": "dlg_letter_take", "speaker": "", "text_zh": "叠成三折的一张纸，火漆完好。收进大衣内袋。", "text_en": "One sheet folded in three, the seal unbroken. Into the inside pocket."},
			{"id": "dlg_lantern_take", "speaker": "", "text_zh": "火焰暖黄，直直往上烧。", "text_en": "A warm yellow flame, burning straight up."},
			{"id": "dlg_watch_take", "speaker": "", "text_zh": "凌晨{time}，表在走。", "text_en": "{time} in the morning. It's running."},
			{"id": "dlg_kit_ready", "speaker": "", "text_zh": "信，还有灯。纸上要的都带上了。", "text_en": "The letter, and the lamp. All the note asked for."},
			{"id": "dlg_flame_pale", "speaker": "", "text_zh": "火……发白了。", "text_en": "The flame... it's gone pale."},
		],
	}

# ── setup ────────────────────────────────────────────────────────────────────

func _on_level_ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	root = content_root() as Node3D
	runtime.interactions.add_scan_root(root)
	player = root.get_node("Player") as ShoulderPlayer3D
	focus_eye = root.get_node("DeskStation/FocusEye") as Marker3D
	examine_eye = root.get_node_or_null("DeskStation/ExamineEye") as Marker3D
	stand_spot = root.get_node("DeskStation/StandSpot") as Marker3D
	desk_interactable = root.get_node("DeskStation/DeskInteractable") as AcademyInteractable
	_desk_anchor_home = desk_interactable.anchor_offset
	for p in root.get_node("DeskStation/DeskKit").get_children():
		if p is DeskProp3D:
			props[p.prop_id] = p
			for c in p.get_children():
				if c is AcademyInteractable:
					prop_interactables[p.prop_id] = c
	player.state_changed.connect(_on_player_state)
	player.examine_turn.connect(_on_examine_turn)
	player.examine_zoom.connect(func(steps: float): _exam_dist = clampf(_exam_dist - steps * 0.02, EXAMINE_DIST_RANGE.x, EXAMINE_DIST_RANGE.y))
	overlay = Overlay.new()
	overlay.name = "ExamineOverlay"
	ui_layer.add_child(overlay)
	_readout = Label.new()
	_readout.position = Vector2(18, 64)
	UiStyle.style_label(_readout, UiStyle.make_font(), 13, Color("cfe3f2"), 3)
	_readout.visible = false
	ui_layer.add_child(_readout)
	_exam_fill = OmniLight3D.new()
	_exam_fill.name = "ExamineFill"
	_exam_fill.light_color = Color("fff1d6")
	_exam_fill.light_energy = 0.0
	_exam_fill.omni_range = 1.1
	_exam_fill.omni_attenuation = 0.6
	_exam_fill.shadow_enabled = false
	_exam_fill.light_specular = 0.0
	_exam_fill.light_cull_mask = DeskProp3D.EXAMINE_LAYER
	_exam_fill.position = Vector3(-0.16, 0.10, 0.04)
	player.camera.add_child(_exam_fill)
	_dof = CameraAttributesPractical.new()
	_dof.dof_blur_far_enabled = false
	_dof.dof_blur_far_distance = 0.40
	_dof.dof_blur_far_transition = 0.35
	_dof.dof_blur_amount = 0.0
	player.camera.attributes = _dof
	# Three shadowed lights in the whole level (lantern flame, window key, window spill): the
	# shared 4096 atlas gives them one 2048 px and four 1024 px slots instead of 512 px ones, so
	# the desk and chair never print stair-stepped shadows on the walls.
	if get_viewport().positional_shadow_atlas_size >= 4096:
		get_viewport().positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
		get_viewport().positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4
	_dress_window()
	_apply_look_polish()
	_on_player_state(player.state)
	_hint_explore()

## The lancet bay is an ArchBuilder recipe that builds its geometry when it enters the tree, in
## the recipe palette. Re-dress it in the room's toon ashlar (so it inks and grades like the
## walls) and put it on render layer 2, which the desk key light leaves out of its shadow
## casters (no tracery bars across the desk, V-01); the floor spill still draws it on the flags.
const WINDOW_LAYER := 1 << 1
func _dress_window() -> void:
	var bay := root.get_node_or_null("Window/LancetBay")
	if bay == null:
		return
	var stone := RenderProfile.make_hall_finish(Color("7d8796"), 0.86, 0.05)
	var frame := RenderProfile.make_hall_finish(Color("8e98a6"), 0.8, 0.04)
	for mi in bay.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.layers = WINDOW_LAYER
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			m.set_surface_override_material(i, frame if "Frame" in m.name or "Shaft" in m.name or "Mould" in m.name or "Cornice" in m.name else stone)

func get_level_camera() -> Camera3D:
	return player.camera if is_instance_valid(player) else super.get_level_camera()

func get_player_position() -> Vector3:
	return player.global_position if is_instance_valid(player) else Vector3.ZERO

func _runtime_view() -> Dictionary:
	var v := super._runtime_view()
	v["can_show"] = is_instance_valid(player) and player.state != ShoulderPlayer3D.EXAMINE
	return v

# ── story ────────────────────────────────────────────────────────────────────

func _on_level_action(action_id: String, _ctx: Dictionary) -> void:
	match action_id:
		"desk_focus":
			_enter_focus()
		"note_pick":
			_begin_examine(props.note)
		"letter_pick":
			_begin_examine(props.letter)
		"watch_pick":
			_begin_examine(props.watch)
		"lantern_take":
			_take_lantern()

func _enter_focus() -> void:
	var stand := stand_spot.global_position
	player.enter_table_focus(focus_eye.global_transform, stand, stand_spot.global_rotation.y)
	if not _focus_seen:
		_focus_seen = true
		_speak("dlg_desk_first")
		_beat("desk_focus")

func _begin_examine(p: DeskProp3D) -> void:
	if p == null or p.taken or examined != null:
		return
	examined = p
	_exam_base = Basis.from_euler(p.examine_tilt_deg * PI / 180.0)
	_exam_rot = _exam_base
	_exam_turn = Vector2.ZERO
	p.set_contact(false)
	p.set_examine_layer(true)
	_exam_dist = p.examine_distance
	_exam_from = p.global_transform
	_exam_t = 0.0
	_exam_leaving = false
	_exam_held = 0.0
	if is_instance_valid(examine_eye):
		player.enter_examine(examine_eye.global_transform, true)
	else:
		player.enter_examine()
	if p is PocketWatch3D:
		(p as PocketWatch3D).set_held(true)
	var page := ""
	if p is DeskNote3D:
		page = (p as DeskNote3D).text()
	overlay.set_page(R18n.pick("留在桌上的纸", "The sheet left on the desk") if not page.is_empty() else "", page)
	_hint_examine()
	_beat("examine_" + p.prop_id)

func _end_examine(take: bool) -> void:
	var p := examined
	if p == null:
		return
	overlay.set_reading(false)
	overlay.show_keys("")
	if p is PocketWatch3D and not take:
		(p as PocketWatch3D).set_held(false)
	if take:
		p.take()
		examined = null
		player.leave_examine()
		if p is PocketWatch3D:
			# Explore_Carry: the open watch rides in the right hand, the dial toward the camera.
			player.hold_watch(p)
		match p.prop_id:
			"letter":
				_speak("dlg_letter_take")
			"watch":
				_speak("dlg_watch_take", {"time": _watch_words(p as PocketWatch3D)})
		_beat("take_" + p.prop_id)
		_after_take()
		return
	# Put back: ease home, then hand the desk view back.
	_exam_from = p.global_transform
	_exam_t = 0.0
	_exam_leaving = true
	player.leave_examine()

func _finish_put_back() -> void:
	var p := examined
	examined = null
	_exam_leaving = false
	p.put_back()
	if p is DeskNote3D and note_read and not unlocked_flags.get("note_read", false):
		unlocked_flags["note_read"] = true
		_speak("dlg_note_read")
		_beat("note_read")
	runtime.refresh_interactions()
	_hint_focus()

func _take_lantern() -> void:
	var lantern := props.lantern as DeskLantern3D
	if lantern == null or lantern.taken:
		return
	lantern.take()
	if is_instance_valid(_desk_warm_bounce):
		_desk_warm_bounce.visible = false
	(prop_interactables.lantern as AcademyInteractable).enabled = false
	# Seamless hand-over: re-parented to the left hand keeping its world pose, then eased 0.22 s
	# into the grip: the same node and the same shadowed light, never destroyed and rebuilt.
	player.hold_lantern(lantern)
	_speak("dlg_lantern_take")
	_beat("take_lantern")
	_after_take()

func _after_take() -> void:
	runtime.refresh_interactions()
	if not kit_ready and props.letter.taken and props.lantern.taken:
		kit_ready = true
		unlocked_flags["kit_ready"] = true
		get_tree().create_timer(2.2).timeout.connect(func(): _speak("dlg_kit_ready"))
		runtime.toast(R18n.pick("标定流程完成：Esc 起身", "Calibration run complete: Esc to stand up"), 4.0)
		_beat("kit_ready")
	_hint_focus()

static func _watch_words(w: PocketWatch3D) -> String:
	var s := int(w.seconds)
	var h := (s / 3600) % 12
	var m := (s / 60) % 60
	if R18n.is_en():
		return "%d:%02d" % [h if h != 0 else 12, m]
	const NUM := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]
	var mm := ""
	if m >= 10:
		mm = ("" if m / 10 == 1 else NUM[m / 10]) + "十" + (NUM[m % 10] if m % 10 != 0 else "")
	else:
		mm = "零" + NUM[m]
	return "%s点%s分" % [NUM[h if h != 0 else 12], mm]

func _speak(id: String, fmt := {}) -> void:
	for d in level_manifest.dialogues:
		if d.id == id:
			var text := R18n.pick(str(d.text_zh), str(d.text_en)).format(fmt)
			if is_instance_valid(dialogue_presenter):
				dialogue_presenter.thought(id, text)
			return

func _beat(b: String) -> void:
	beats.append(b)
	story_beat.emit(b)

# ── per frame ────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_drive_examine(delta)
	var exam_on := examined != null and not _exam_leaving
	_exam_fill.light_energy = move_toward(_exam_fill.light_energy, EXAM_FILL_ENERGY if exam_on else 0.0, delta * EXAM_FILL_ENERGY / EXAMINE_IN)
	_exam_fill.visible = _exam_fill.light_energy > 0.001
	_dof.dof_blur_amount = move_toward(_dof.dof_blur_amount, DOF_AMOUNT if exam_on else 0.0, delta * DOF_AMOUNT / EXAMINE_IN)
	_dof.dof_blur_far_enabled = _dof.dof_blur_amount > 0.0005
	_dof.dof_blur_far_distance = _exam_dist + 0.16
	_drive_desk_soft_lock()
	_drive_highlight()
	if _readout_on:
		_readout.text = _readout_text()

func _drive_examine(delta: float) -> void:
	if examined == null:
		return
	var eye := player.eye_transform()
	var target := Transform3D(eye.basis * Basis(Vector3.RIGHT, PI * 0.5) * _exam_rot,
		eye.origin - eye.basis.z * _exam_dist)
	if _exam_leaving:
		_exam_t = minf(_exam_t + delta / EXAMINE_OUT, 1.0)
		var home := examined.get_parent_node_3d().global_transform * examined.home
		examined.global_transform = _exam_from.interpolate_with(home, _ease_out(_exam_t))
		if _exam_t >= 1.0:
			_finish_put_back()
		return
	if _exam_t < 1.0:
		_exam_t = minf(_exam_t + delta / EXAMINE_IN, 1.0)
		examined.global_transform = _exam_from.interpolate_with(target, _ease_out(_exam_t))
	else:
		examined.global_transform = target
	_exam_held += delta
	if examined is DeskNote3D and not note_read and _exam_held >= READ_SECONDS:
		note_read = true

static func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)

func _on_examine_turn(relative: Vector2) -> void:
	if examined == null or _exam_leaving:
		return
	# Drag turns the prop about the eye's own axes (screen-x drag = yaw, screen-y drag = pitch):
	# the held pose relative to the eye is Rx(90°)·rot, so spin that and solve back for rot.
	var limit := deg_to_rad(examined.turn_limit_deg)
	if limit > 0.0:
		# A sheet only tilts (±30° each way) to catch the light; it never turns its back.
		_exam_turn = (_exam_turn + relative * 0.006).clamp(Vector2(-limit, -limit), Vector2(limit, limit))
		var tilt := Basis(Vector3.UP, _exam_turn.x) * Basis(Vector3.RIGHT, _exam_turn.y)
		_exam_rot = (Basis(Vector3.RIGHT, -PI * 0.5) * tilt * Basis(Vector3.RIGHT, PI * 0.5) * _exam_base).orthonormalized()
		return
	var spin := Basis(Vector3.UP, relative.x * 0.006) * Basis(Vector3.RIGHT, relative.y * 0.006)
	var held := spin * Basis(Vector3.RIGHT, PI * 0.5) * _exam_rot
	_exam_rot = (Basis(Vector3.RIGHT, -PI * 0.5) * held).orthonormalized()

## Explore_OTS soft lock: the desk is offered (within 1.6 m, by its interactable's distances) only
## while the hero's head and shoulders are not between the camera and the desk's anchor.
func _drive_desk_soft_lock() -> void:
	var hidden := false
	if player.state == ShoulderPlayer3D.EXPLORE:
		hidden = true
		var right := desk_interactable.global_basis.x
		for dx in DESK_ANCHOR_SLIDE:
			var off: Vector3 = _desk_anchor_home + desk_interactable.global_basis.inverse() * (right * dx)
			if not hero_occludes(desk_interactable.global_position + off):
				desk_interactable.anchor_offset = off
				hidden = false
				break
	if hidden == _desk_hidden:
		return
	_desk_hidden = hidden
	desk_interactable.enabled = player.state == ShoulderPlayer3D.EXPLORE and not hidden
	runtime.refresh_interactions()

## True when the segment camera -> `world_pos` passes through the hero's upper body.
func hero_occludes(world_pos: Vector3) -> bool:
	if player.view != ShoulderPlayer3D.VIEW_SHOULDER:
		return false
	var a := player.camera.global_position
	var axis_a := player.global_position + Vector3.UP * OCCLUDER_SPAN.x
	var axis_b := player.global_position + Vector3.UP * OCCLUDER_SPAN.y
	var closest := Geometry3D.get_closest_points_between_segments(a, world_pos, axis_a, axis_b)
	var on_ray: Vector3 = closest[0]
	# Only a hero standing between the eye and the target hides it.
	if a.distance_to(on_ray) >= a.distance_to(world_pos) - 0.05:
		return false
	return on_ray.distance_to(closest[1]) < OCCLUDER_RADIUS

## The soft-locked prop wears a warm brass rim (the HUD decides which; we only mirror it).
func _drive_highlight() -> void:
	var sel := ""
	if is_instance_valid(dual_ui) and player.state == ShoulderPlayer3D.TABLE_FOCUS:
		var snap: Dictionary = dual_ui.get_state_snapshot()
		if str(snap.get("cplus_state", "")) == "selected":
			sel = str(snap.get("cplus_focus_group", ""))
		elif str(snap.get("detroit_focus_id", "")) != "":
			sel = str(snap.detroit_focus_id)
	for pid in props:
		var it: AcademyInteractable = prop_interactables.get(pid)
		var on := it != null and not sel.is_empty() and sel.begins_with(it.resolved_id())
		(props[pid] as DeskProp3D).set_highlight(0.55 if on else 0.0)

func _on_player_state(s: int) -> void:
	var focus := s == ShoulderPlayer3D.TABLE_FOCUS
	for pid in prop_interactables:
		var it: AcademyInteractable = prop_interactables[pid]
		it.enabled = focus and not (props[pid] as DeskProp3D).taken
	desk_interactable.enabled = s == ShoulderPlayer3D.EXPLORE and not _desk_hidden
	if is_instance_valid(runtime):
		runtime.refresh_interactions()
	# Over the desk the subtitle rises off the desk edge and clear of the key line.
	if is_instance_valid(dialogue_presenter) and is_instance_valid(dialogue_presenter.captions):
		var bottom := -92.0 if s == ShoulderPlayer3D.EXPLORE else -150.0
		dialogue_presenter.captions.offset_bottom = bottom
		dialogue_presenter.captions.offset_top = bottom - 195.0
	match s:
		ShoulderPlayer3D.EXPLORE: _hint_explore()
		ShoulderPlayer3D.TABLE_FOCUS: _hint_focus()

# ── input ────────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if not is_instance_valid(player):
		super._input(event)
		return
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		if player.state == ShoulderPlayer3D.EXAMINE:
			_end_examine(false)
			get_viewport().set_input_as_handled()
			return
		if player.state == ShoulderPlayer3D.TABLE_FOCUS:
			player.leave_focus()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if _handle_key((event as InputEventKey).physical_keycode):
			get_viewport().set_input_as_handled()
			return
	super._input(event)

func _handle_key(code: int) -> bool:
	var st := player.state
	if st == ShoulderPlayer3D.EXAMINE:
		match code:
			KEY_ESCAPE:
				_end_examine(false)
				return true
			KEY_E:
				if examined != null and examined.takeable and not _exam_leaving and _exam_t >= 1.0:
					_end_examine(true)
				return true
			KEY_F:
				if overlay.has_page():
					overlay.set_reading(not overlay.reading)
					if overlay.reading and examined is DeskNote3D:
						note_read = true
					_hint_examine()
				return true
	match code:
		KEY_ESCAPE:
			if st == ShoulderPlayer3D.TABLE_FOCUS:
				player.leave_focus()
			else:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return true
		KEY_Z:
			player.swap_shoulder()
			return true
		KEY_R:
			var l := props.get("lantern") as DeskLantern3D
			if l != null and l.taken and runtime.allows("allow_lamp"):
				l.lit = not l.lit
			return true
		KEY_F3:
			_readout_on = not _readout_on
			_readout.visible = _readout_on
			return true
		KEY_F4:
			player.toggle_view()
			return true
		KEY_F5:
			_deco = not _deco
			var b := AcademyLookBlender.of(self)
			if b != null:
				b.blend_to(load(LOOK_DECO if _deco else LOOK_BASELINE))
			return true
		KEY_F6:
			var l := props.get("lantern") as DeskLantern3D
			if l != null:
				l.pale = not l.pale
				l.lean = Vector2(0.35, 0.0) if l.pale else Vector2.ZERO
				if l.pale:
					_speak("dlg_flame_pale")
			return true
		KEY_F7:
			var b := AcademyLookBlender.of(self)
			if b != null:
				b.pulse(load(LOOK_RISO), 0.9)
			return true
	return false

# ── hints & readout ──────────────────────────────────────────────────────────

func _hint_explore() -> void:
	if not is_instance_valid(overlay):
		return
	var lantern_keys := R18n.pick("  ·  按住右键 举灯  ·  R 盖灯", "  ·  hold RMB raise lamp  ·  R cover lamp") if props.has("lantern") and props.lantern.taken else ""
	overlay.show_keys(R18n.pick("WASD 移动  ·  Shift 快步  ·  E 交互  ·  Z 换肩", "WASD move  ·  Shift hurry  ·  E interact  ·  Z swap shoulder") + lantern_keys)

func _hint_focus() -> void:
	if is_instance_valid(overlay) and player.state == ShoulderPlayer3D.TABLE_FOCUS:
		overlay.show_keys(R18n.pick("移动鼠标 看桌面  ·  E 拿起  ·  Esc / 右键 起身", "Move mouse to look over the desk  ·  E pick up  ·  Esc / RMB stand up"))

func _hint_examine() -> void:
	if examined == null:
		return
	var parts: PackedStringArray = [R18n.pick("拖动鼠标 翻转", "Mouse to turn"), R18n.pick("滚轮 远近", "Wheel nearer")]
	if overlay.has_page():
		parts.append(R18n.pick("F 收起文字" if overlay.reading else "F 看清文字", "F hide text" if overlay.reading else "F read as text"))
	if examined.takeable:
		parts.append(R18n.pick("E 带上", "E take"))
	parts.append(R18n.pick("Esc / 右键 放回", "Esc / RMB put back"))
	overlay.show_keys("  ·  ".join(parts))

func shadowed_point_lights() -> int:
	var n := 0
	for l in root.find_children("*", "OmniLight3D", true, false):
		var o := l as OmniLight3D
		if o.shadow_enabled and o.is_visible_in_tree():
			n += 1
	return n

func _readout_text() -> String:
	var s := player.snapshot()
	var b := AcademyLookBlender.of(self)
	var l := props.get("lantern") as DeskLantern3D
	return "\n".join([
		"state %s · view %s · fps %d" % [s.state, s.view, Engine.get_frames_per_second()],
		"fov %.1f° · near %.3f · far %.0f" % [s.fov, s.near, s.far],
		"arm %.2f m · tight %.2f · shoulder %+.2f · fade %.2f" % [s.arm, s.tight, s.shoulder, s.fade],
		"blend %.2f · lantern read %.2f · hand tuck %.2f" % [s.blend, s.lantern_read, s.hand_tuck],
		"look %s%s" % [b.target_name if b != null else "-", " (blending)" if b != null and b.is_blending() else ""],
		"shadowed point lights %d / 3 · flame %.2f %s" % [shadowed_point_lights(), l.light.light_energy if l != null and is_instance_valid(l.light) else 0.0, "pale" if l != null and l.pale else "warm"],
		"note read %s · letter %s · lantern %s · watch %s · desk lock %s" % [note_read, props.letter.taken, props.lantern.taken, props.watch.taken, "hidden by hero" if _desk_hidden else "free"],
	])

var _desk_warm_bounce: OmniLight3D

func _apply_look_polish() -> void:
	# Brighter pale-mist sky behind the gothic window (matches ref_1/ref_4 window luminance).
	var sky := root.get_node_or_null("Window/NightSky") as MeshInstance3D
	if sky != null and sky.material_override is StandardMaterial3D:
		var sm := (sky.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		sm.albedo_color = Color("96b8e0")
		sky.material_override = sm
	# Unshadowed warm bounce from the lantern on the desk (zero shadow budget; turns off when taken for V-08).
	var lantern := props.get("lantern", null) as DeskLantern3D
	if lantern != null:
		_desk_warm_bounce = OmniLight3D.new()
		_desk_warm_bounce.name = "LanternDeskWarmth"
		_desk_warm_bounce.light_color = Color("ff9a38")
		_desk_warm_bounce.light_energy = 0.95
		_desk_warm_bounce.light_specular = 0.15
		_desk_warm_bounce.shadow_enabled = false
		_desk_warm_bounce.omni_range = 1.65
		_desk_warm_bounce.omni_attenuation = 1.4
		_desk_warm_bounce.position = lantern.global_position + Vector3(0.08, 0.28, 0.08)
		root.add_child(_desk_warm_bounce)
		lantern.lit_changed.connect(func(v: bool) -> void:
			if is_instance_valid(_desk_warm_bounce):
				_desk_warm_bounce.visible = v and not lantern.taken)
	# Gothic lancet Gobo projector on WindowSpill for crisp tracery floor light (0 extra shadow lights).
	var spill := root.get_node_or_null("Window/WindowSpill") as SpotLight3D
	if spill != null:
		spill.light_projector = _make_lancet_gobo()
	# Upgrade Desk & study furniture to LookToon cel-shading at runtime (keeps catalog StandardMaterial3D intact).
	var furn := root.get_node_or_null("Furniture")
	if furn != null:
		var look_toon := load("res://framework/rendering/surfaces/LookToon.gdshader") as Shader
		if look_toon != null:
			for mi in furn.find_children("*", "MeshInstance3D", true, false):
				var mesh_inst := mi as MeshInstance3D
				var base_mat: Material = mesh_inst.material_override
				if base_mat == null and mesh_inst.mesh != null and mesh_inst.mesh.get_surface_count() > 0:
					base_mat = mesh_inst.mesh.surface_get_material(0)
				if base_mat is StandardMaterial3D:
					var sm := base_mat as StandardMaterial3D
					var sh := ShaderMaterial.new()
					sh.shader = look_toon
					sh.set_shader_parameter("albedo", sm.albedo_color)
					sh.set_shader_parameter("roughness", sm.roughness)
					sh.set_shader_parameter("metallic", sm.metallic)
					sh.set_shader_parameter("ramp_steps", 3)
					sh.set_shader_parameter("ramp_smoothness_scale", 1.1)
					sh.set_shader_parameter("fresnel_strength", 0.04)
					sh.set_shader_parameter("fresnel_color", Color("d8a060"))
					sh.set_shader_parameter("spec_intensity", 0.25)
					sh.set_shader_parameter("shadow_floor_scale", 0.25)
					sh.set_shader_parameter("use_albedo_tex", false)
					mesh_inst.material_override = sh

static func _make_lancet_gobo() -> ImageTexture:
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0))
	for y in sz:
		for x in sz:
			var u := (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			# Twin lancet openings with central mullion and horizontal lead transoms.
			var in_left := u > -0.74 and u < -0.07
			var in_right := u > 0.07 and u < 0.74
			var lancet_top := -0.78 + absf(absf(u) - 0.405) * 0.72
			var in_arch := (in_left or in_right) and v > lancet_top and v < 0.78
			var bar_h := absf(v + 0.15) < 0.032 or absf(v - 0.30) < 0.032
			if in_arch and not bar_h:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(img)
