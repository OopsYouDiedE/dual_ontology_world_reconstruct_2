extends Control
class_name DualModeInteractionHud
## Universal Dual-Mode (Aggregated C+ / Distributed Detroit) Three-State Spatial Interaction HUD
## for ALL current and future levels in The Sleeping Academy (Godot 4.7.2).
##
## Three unified interaction states across every level:
##   1. POTENTIAL   (4.6m - 9.5m, or outer frustum)        -> subtle breathing pip, zero clutter
##   2. ACTIVATABLE (2.85m - 4.6m, or non-primary hotspot) -> crisp hollow brass diamond (+ quiet leader in Detroit)
##   3. SELECTED    (<= 2.85m and aimed within focus cone) -> glowing brass reticle + full action prompt
##
## Conflict-free unified keybinds (managed via AcademyUnifiedInput):
##   - Primary interact: E (consistent across Public Hall, Campaign Rooms, Expedition-01 & future levels)
##   - C+ multi-action selection: Mouse Wheel or 1 / 2 / 3 (avoids Q teammate call, R lamp, F stomp, Tab manual)
##   - Detroit multi-hotspot selection: Aim at stationary 3D part + E
##   - Hot-toggle UI mode anytime (persisted across levels): V

const UiStyle := preload("res://framework/ui/UiTheme.gd")
const UiAudio := preload("res://framework/ui/AcademyUiAudioTheme.gd")
const R18n := preload("res://framework/ui/R18n.gd")
const UnifiedInput := preload("res://framework/level/AcademyUnifiedInput.gd")

signal focus_changed(target_id: StringName)

enum Mode { AGGREGATED_CPLUS = 0, DISTRIBUTED_DETROIT = 1 }
enum State { NONE, POTENTIAL, ACTIVATABLE, SELECTED }

const DIST_POTENTIAL := 9.5
const DIST_ACTIVATABLE := 4.6
const DIST_SELECTED := 2.85
const MAX_VERTICAL_DELTA := 2.35
const TEAMMATE_MAX_VERTICAL_DELTA := 5.0
const FORCE_MAX_VERTICAL_DELTA := 12.0
const AIM_HALF_ANGLE_DEG := 24.0
## Focus hysteresis: a focused target keeps the focus inside a wider cone (enter cone + this, or
## the group's own `aim_keep`), and is let go only after it has been outside that cone for
## FOCUS_RELEASE_S, so a small mouse tremor never swaps the prompt under the player's finger.
const FOCUS_KEEP_EXTRA_DEG := 8.0
const FOCUS_RELEASE_S := 0.20
## Score handicap a challenger must beat to take the focus from the current holder.
const FOCUS_STICKY_BONUS := 6.0
## E repeat guard: presses closer together than this are swallowed.
const INTERACT_COOLDOWN_S := 0.28
## After an interaction, a newly focused target must hold the focus this long before E acts on
## it: mashing E at a bedside picks up one thing, not everything in turn.
const FOCUS_SETTLE_S := 0.20

const COL_BRASS := Color("c9a35b")
const COL_BRASS_HI := Color("f0d394")
const COL_INK := Color("f2efe9")
const COL_INK_2 := Color("c4bfb5")
const COL_BG_DARK := Color(0.055, 0.068, 0.095, 0.88)
const COL_BG_SOFT := Color(0.055, 0.068, 0.095, 0.84)
const COL_BLOCKED := Color("d96b6b")

const FOCUS_PULSE_S := 0.12
const CONFIRM_PULSE_S := 0.16
const BLOCKED_PULSE_S := 0.14

var mode: int = Mode.AGGREGATED_CPLUS
var active_enabled := false
var mode_pill_y := 62.0
## The style pill is a settings/debug aid; play shows only a toast when V switches the style.
var show_mode_pill := false

## Universal multi-group data:
## Each group dict: {id, title, anchor_world, hotspots: Array[{id, part_name, verb, world_pos, callback, dist_selected, dist_activatable, dist_potential, force_selected}]}
var groups: Array[Dictionary] = []

## Legacy single-target fields (mapped automatically into `groups` for backward compatibility)
var group_title := ""
var primary_anchor_world := Vector3.ZERO
var hotspots: Array[Dictionary] = []

var _camera: Camera3D
var _viewport_rect := Rect2()
var _viewport_size := Vector2(1280, 720)
var _player_pos := Vector3.ZERO

var _group_states: Dictionary = {}      # group_id -> State
var _cplus_focus_group_id := ""
var _cplus_state: int = State.NONE
var _cplus_index := 0
var _last_cplus_group := ""
var _detroit_states: Dictionary = {}    # hotspot_id -> State
var _detroit_focus_id := ""
var _detroit_override_focus_id := ""
var _time := 0.0
## Hysteresis bookkeeping (C+ group id / Detroit hotspot id): who holds the focus and since when
## it has been outside its keep cone (-1 = inside); what the player is acting on and since when.
var _cplus_hold := ""
var _cplus_out_since := -1.0
var _detroit_hold := ""
var _detroit_out_since := -1.0
var _focus_key := ""
var _focus_since := 0.0
var _last_trigger_at := -100.0
var _last_trigger_key := ""
var _settle_after_trigger := false
## The current focus was put there explicitly (a summoned teammate's orders), not by drifting aim.
var _focus_forced := false
var _toast_text := ""
var _toast_timer := 0.0
var _last_focus_target_id: StringName = &""
var _focus_pulse_timer := 0.0
var _confirm_timer := 0.0
var _blocked_timer := 0.0
var _font: Font

func _ready() -> void:
	name = "DualModeInteractionHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = UiStyle.make_font()
	UiAudio.apply_to_control(self)
	UnifiedInput.ensure_default_actions()
	mode = UnifiedInput.get_ui_mode()

func set_mode(new_mode: int, announce := false) -> void:
	mode = Mode.DISTRIBUTED_DETROIT if new_mode == Mode.DISTRIBUTED_DETROIT else Mode.AGGREGATED_CPLUS
	UnifiedInput.set_ui_mode(mode)
	if announce:
		show_toast(R18n.pick("交互方式：", "Interaction: ") + mode_label())
		UiAudio.play_ui_sound(self, &"mode_toggle")
	queue_redraw()

func toggle_mode() -> void:
	var next := UnifiedInput.toggle_ui_mode()
	set_mode(next, true)

## Player-facing name of the interaction style (no internal architecture terms on screen).
func mode_label() -> String:
	return R18n.pick("列表交互", "List") if mode == Mode.AGGREGATED_CPLUS else R18n.pick("瞄准交互", "Aim")

func get_mode_name() -> String:
	return "cplus" if mode == Mode.AGGREGATED_CPLUS else "detroit"

func set_cplus_index(idx: int) -> void:
	var active_items := _active_cplus_items()
	if active_items.is_empty():
		_cplus_index = 0
		return
	_cplus_index = posmod(idx, active_items.size())
	queue_redraw()

func cycle_cplus(delta: int) -> void:
	set_cplus_index(_cplus_index + delta)

func set_detroit_focus_override(id: String) -> void:
	_detroit_override_focus_id = id
	queue_redraw()

func show_toast(msg: String, duration := 2.4) -> void:
	_toast_text = msg
	_toast_timer = duration
	queue_redraw()

func pulse_confirm() -> void:
	_confirm_timer = CONFIRM_PULSE_S
	_blocked_timer = 0.0
	UiAudio.play_ui_sound(self, &"confirm")
	queue_redraw()

func pulse_blocked() -> void:
	_blocked_timer = BLOCKED_PULSE_S
	_confirm_timer = 0.0
	UiAudio.play_ui_sound(self, &"blocked")
	queue_redraw()

## Single-target convenience API (wraps into 1 group)
func configure_target(title: String, anchor_world: Vector3, items: Array[Dictionary]) -> void:
	group_title = title
	primary_anchor_world = anchor_world
	hotspots = items
	groups = [{
		"id": "primary",
		"title": title,
		"anchor_world": anchor_world,
		"hotspots": items,
	}]
	if _cplus_index >= items.size():
		_cplus_index = 0

func sync_view(camera: Camera3D, pixels_rect: Rect2, vp_size: Vector2, player_pos: Vector3, enabled: bool) -> void:
	mode = UnifiedInput.get_ui_mode()
	_camera = camera
	_viewport_rect = pixels_rect
	_viewport_size = vp_size
	_player_pos = player_pos
	active_enabled = enabled
	_evaluate_states()
	queue_redraw()

## Universal multi-group API for any level (Public Hall, Campaign Rooms, Expedition-01, future levels)
func sync_groups(camera: Camera3D, pixels_rect: Rect2, vp_size: Vector2, player_pos: Vector3, new_groups: Array[Dictionary], enabled: bool) -> void:
	mode = UnifiedInput.get_ui_mode()
	groups = new_groups
	_camera = camera
	_viewport_rect = pixels_rect
	_viewport_size = vp_size
	_player_pos = player_pos
	active_enabled = enabled
	_evaluate_states()
	var active_items := _active_cplus_items()
	if _cplus_index >= active_items.size():
		_cplus_index = 0
	queue_redraw()

func _find_group(gid: String) -> Dictionary:
	for g in groups:
		if str(g.get("id", "")) == gid:
			return g
	return {}

func _active_cplus_items() -> Array[Dictionary]:
	var g := _find_group(_cplus_focus_group_id)
	if g.is_empty():
		return []
	var arr: Array[Dictionary] = []
	for item in g.get("hotspots", []):
		if item is Dictionary:
			arr.append(item)
	return arr

func is_selected_active() -> bool:
	if not active_enabled:
		return false
	if mode == Mode.AGGREGATED_CPLUS:
		return _cplus_state == State.SELECTED and not _active_cplus_items().is_empty()
	return not _detroit_focus_id.is_empty() and int(_detroit_states.get(_detroit_focus_id, State.NONE)) == State.SELECTED

## True when an E press right now should be swallowed: too soon after the last one, or the
## focus moved to a new target after an interaction and has not settled on it yet.
func interact_guarded() -> bool:
	if _focus_key == _last_trigger_key and _time - _last_trigger_at < INTERACT_COOLDOWN_S:
		return true
	return _settle_after_trigger and not _focus_forced and _time - _focus_since < FOCUS_SETTLE_S

func _mark_triggered() -> void:
	_last_trigger_at = _time
	_last_trigger_key = _focus_key
	_settle_after_trigger = true
	pulse_confirm()

func trigger_selected() -> bool:
	if not is_selected_active():
		return false
	if interact_guarded():
		return true
	if mode == Mode.AGGREGATED_CPLUS:
		return trigger_index(_cplus_index)
	for g in groups:
		for h in g.get("hotspots", []):
			if str(h.get("id", "")) == _detroit_focus_id:
				var cb: Callable = h.get("callback", Callable())
				if cb.is_valid():
					_mark_triggered()
					cb.call()
					return true
	return false

func trigger_index(idx: int) -> bool:
	if not active_enabled or _cplus_state != State.SELECTED:
		return false
	var items := _active_cplus_items()
	if idx < 0 or idx >= items.size():
		return false
	if interact_guarded():
		return true
	_cplus_index = idx
	var cb: Callable = items[idx].get("callback", Callable())
	if cb.is_valid():
		_mark_triggered()
		cb.call()
		queue_redraw()
		return true
	return false

## Unified input handler any level can call from _input(event).
## Returns true if the event was consumed.
func handle_input(event: InputEvent, allow_interact := true) -> bool:
	if not active_enabled:
		return false
	if event.is_action_pressed(UnifiedInput.ACTION_TOGGLE_UI):
		toggle_mode()
		return true
	if allow_interact and is_selected_active() and event.is_action_pressed(UnifiedInput.ACTION_INTERACT):
		return trigger_selected()
	if event is InputEventKey and event.pressed and not event.echo:
		var code := (event as InputEventKey).physical_keycode
		if code == KEY_V:
			toggle_mode()
			return true
		if allow_interact and is_selected_active():
			if code == KEY_E:
				return trigger_selected()
			if mode == Mode.AGGREGATED_CPLUS and _active_cplus_items().size() > 1:
				if code >= KEY_1 and code <= KEY_9:
					return trigger_index(code - KEY_1)
	elif allow_interact and event is InputEventMouseButton and event.pressed:
		if mode == Mode.AGGREGATED_CPLUS and is_selected_active() and _active_cplus_items().size() > 1:
			var mb := (event as InputEventMouseButton).button_index
			if mb == MOUSE_BUTTON_WHEEL_UP:
				cycle_cplus(-1)
				return true
			elif mb == MOUSE_BUTTON_WHEEL_DOWN:
				cycle_cplus(1)
				return true
	return false

func get_state_snapshot() -> Dictionary:
	return {
		"mode": get_mode_name(),
		"enabled": active_enabled,
		"group_count": groups.size(),
		"cplus_focus_group": _cplus_focus_group_id,
		"cplus_state": _state_name(_cplus_state),
		"cplus_index": _cplus_index,
		"detroit_focus_id": _detroit_focus_id,
		"detroit_states": _detroit_states_named(),
	}

func _state_name(s: int) -> String:
	match s:
		State.POTENTIAL: return "potential"
		State.ACTIVATABLE: return "activatable"
		State.SELECTED: return "selected"
		_: return "none"

func _detroit_states_named() -> Dictionary:
	var out := {}
	for k in _detroit_states:
		out[k] = _state_name(int(_detroit_states[k]))
	return out

func _process(dt: float) -> void:
	_time += dt
	var anim_active := false
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - dt)
		anim_active = true
	if _focus_pulse_timer > 0.0:
		_focus_pulse_timer = maxf(0.0, _focus_pulse_timer - dt)
		anim_active = true
	if _confirm_timer > 0.0:
		_confirm_timer = maxf(0.0, _confirm_timer - dt)
		anim_active = true
	if _blocked_timer > 0.0:
		_blocked_timer = maxf(0.0, _blocked_timer - dt)
		anim_active = true
	if active_enabled or anim_active:
		queue_redraw()

func _project_to_control(world_pos: Vector3) -> Dictionary:
	if not is_instance_valid(_camera) or _viewport_size.x <= 1.0 or _viewport_size.y <= 1.0:
		return {"visible": false, "pos": Vector2.ZERO}
	if _camera.is_position_behind(world_pos):
		return {"visible": false, "pos": Vector2.ZERO}
	var vp_pt: Vector2 = _camera.unproject_position(world_pos)
	var norm := Vector2(vp_pt.x / _viewport_size.x, vp_pt.y / _viewport_size.y)
	var screen_pt := _viewport_rect.position + Vector2(norm.x * _viewport_rect.size.x, norm.y * _viewport_rect.size.y)
	var local_pt := screen_pt - global_position
	var in_bounds := norm.x >= -0.05 and norm.x <= 1.05 and norm.y >= -0.05 and norm.y <= 1.05
	return {"visible": in_bounds, "pos": local_pt}

func _flat_dist(world_pos: Vector3) -> float:
	return Vector2(_player_pos.x - world_pos.x, _player_pos.z - world_pos.z).length()

func _aim_angle_deg(world_pos: Vector3) -> float:
	if not is_instance_valid(_camera):
		return 180.0
	var forward := -_camera.global_transform.basis.z.normalized()
	var to_pt := (world_pos - _camera.global_position).normalized()
	return rad_to_deg(acos(clampf(forward.dot(to_pt), -1.0, 1.0)))

func _evaluate_states() -> void:
	_group_states.clear()
	_cplus_focus_group_id = ""
	_cplus_state = State.NONE
	_detroit_states.clear()
	_detroit_focus_id = ""
	if not active_enabled or groups.is_empty() or not is_instance_valid(_camera):
		_focus_key = ""
		_focus_forced = false
		_update_focus_target(&"")
		return

	# 1. C+ Aggregated state per group (at most 1 primary SELECTED group, or nearest ACTIVATABLE preview)
	var best_sel_gid := ""
	var best_sel_score := INF
	var best_sel_forced := false
	var best_act_gid := ""
	var best_act_dist := INF
	var best_pot_gid := ""
	var best_pot_dist := INF

	for g in groups:
		var gid := str(g.get("id", ""))
		var anchor: Vector3 = g.get("anchor_world", Vector3.ZERO)
		var d_sel := float(g.get("dist_selected", DIST_SELECTED))
		var d_act := float(g.get("dist_activatable", DIST_ACTIVATABLE))
		var d_pot := float(g.get("dist_potential", DIST_POTENTIAL))
		var force_sel := bool(g.get("force_selected", false))
		var default_dy := FORCE_MAX_VERTICAL_DELTA if force_sel else (TEAMMATE_MAX_VERTICAL_DELTA if bool(g.get("teammate", false)) else MAX_VERTICAL_DELTA)
		var max_dy := float(g.get("max_vertical_delta", default_dy))
		if absf(anchor.y - _player_pos.y) > max_dy:
			_group_states[gid] = State.NONE
			continue
		var aim := float(g.get("aim_half_angle", AIM_HALF_ANGLE_DEG))
		var holder := gid == _cplus_hold
		var cone := float(g.get("aim_keep", aim + FOCUS_KEEP_EXTRA_DEG)) if holder else aim
		var d := _flat_dist(anchor)
		var ang := _aim_angle_deg(anchor)

		var gst := State.NONE
		var in_cone := d <= d_sel and ang <= cone
		if holder and not force_sel:
			if in_cone:
				_cplus_out_since = -1.0
			elif d <= d_sel * 1.15:
				if _cplus_out_since < 0.0:
					_cplus_out_since = _time
				in_cone = _time - _cplus_out_since < FOCUS_RELEASE_S
		if force_sel or in_cone:
			gst = State.ACTIVATABLE
			var score := (-10.0 - 5.0 * float(g.get("force_priority", 0))) if force_sel else (ang + d * 2.5 - (FOCUS_STICKY_BONUS if holder else 0.0))
			if score < best_sel_score:
				best_sel_score = score
				best_sel_gid = gid
				best_sel_forced = force_sel
		elif d <= d_act:
			gst = State.ACTIVATABLE
			if d < best_act_dist:
				best_act_dist = d
				best_act_gid = gid
		elif d <= d_pot:
			gst = State.POTENTIAL
			if d < best_pot_dist:
				best_pot_dist = d
				best_pot_gid = gid
		_group_states[gid] = gst

	if not best_sel_gid.is_empty():
		# A newly focused group starts at its first action.
		if best_sel_gid != _last_cplus_group:
			_cplus_index = 0
		_last_cplus_group = best_sel_gid
		_group_states[best_sel_gid] = State.SELECTED
		_cplus_focus_group_id = best_sel_gid
		_cplus_state = State.SELECTED
		if best_sel_gid != _cplus_hold:
			_cplus_out_since = -1.0
		_cplus_hold = best_sel_gid
	elif not best_act_gid.is_empty():
		_cplus_focus_group_id = best_act_gid
		_cplus_state = State.ACTIVATABLE
	elif not best_pot_gid.is_empty():
		_cplus_focus_group_id = best_pot_gid
		_cplus_state = State.POTENTIAL

	if best_sel_gid.is_empty():
		_cplus_hold = ""
		_cplus_out_since = -1.0

	# 2. Detroit Distributed state per hotspot across all groups (strictly at most 1 SELECTED focus)
	var best_hid := ""
	var best_hscore := INF
	var best_hforced := false
	for g in groups:
		for h in g.get("hotspots", []):
			var hid := str(h.get("id", ""))
			var wpos: Vector3 = h.get("world_pos", g.get("anchor_world", Vector3.ZERO))
			var d_sel := float(h.get("dist_selected", g.get("dist_selected", DIST_SELECTED)))
			var d_act := float(h.get("dist_activatable", g.get("dist_activatable", DIST_ACTIVATABLE)))
			var d_pot := float(h.get("dist_potential", g.get("dist_potential", DIST_POTENTIAL)))
			var force_sel := bool(h.get("force_selected", g.get("force_selected", false)))
			var default_dy := FORCE_MAX_VERTICAL_DELTA if force_sel else (TEAMMATE_MAX_VERTICAL_DELTA if bool(g.get("teammate", false)) else MAX_VERTICAL_DELTA)
			var max_dy := float(h.get("max_vertical_delta", g.get("max_vertical_delta", default_dy)))
			if absf(wpos.y - _player_pos.y) > max_dy:
				_detroit_states[hid] = State.NONE
				continue
			var aim := float(h.get("aim_half_angle", g.get("aim_half_angle", AIM_HALF_ANGLE_DEG)))
			var holder := hid == _detroit_hold
			var cone := float(h.get("aim_keep", g.get("aim_keep", aim + FOCUS_KEEP_EXTRA_DEG))) if holder else aim
			var d := _flat_dist(wpos)
			var ang := _aim_angle_deg(wpos)

			var hst := State.NONE
			var in_cone := d <= d_sel and ang <= cone
			if holder and not force_sel:
				if in_cone:
					_detroit_out_since = -1.0
				elif d <= d_sel * 1.15:
					if _detroit_out_since < 0.0:
						_detroit_out_since = _time
					in_cone = _time - _detroit_out_since < FOCUS_RELEASE_S
			if force_sel or in_cone:
				hst = State.ACTIVATABLE
				# Forced hotspots (a summoned teammate's orders) still rank among themselves by aim,
				# so the player can pick any of them by looking at it.
				var score := (-10.0 + (ang + d * 2.2) * 0.001) if force_sel else (ang + d * 2.2 - (FOCUS_STICKY_BONUS if holder else 0.0))
				if hid == _detroit_override_focus_id:
					score = -20.0
				if score < best_hscore:
					best_hscore = score
					best_hid = hid
					best_hforced = force_sel
			elif d <= d_act:
				hst = State.ACTIVATABLE
			elif d <= d_pot:
				hst = State.POTENTIAL
			_detroit_states[hid] = hst

	if not best_hid.is_empty():
		_detroit_focus_id = best_hid
		_detroit_states[best_hid] = State.SELECTED
	elif not _detroit_override_focus_id.is_empty() and _detroit_states.has(_detroit_override_focus_id):
		if int(_detroit_states[_detroit_override_focus_id]) >= State.ACTIVATABLE:
			_detroit_focus_id = _detroit_override_focus_id
			_detroit_states[_detroit_override_focus_id] = State.SELECTED
	if _detroit_focus_id != _detroit_hold:
		_detroit_out_since = -1.0
	_detroit_hold = _detroit_focus_id
	# What the player is acting on now (for the settle guard after an interaction).
	var key := ""
	if mode == Mode.AGGREGATED_CPLUS:
		key = ("c:" + _cplus_focus_group_id) if _cplus_state == State.SELECTED else ""
	else:
		key = "d:" + _detroit_focus_id
	_focus_forced = best_sel_forced if mode == Mode.AGGREGATED_CPLUS else best_hforced
	if key != _focus_key:
		_focus_key = key
		_focus_since = _time
	var focus_target: StringName = &""
	if mode == Mode.AGGREGATED_CPLUS:
		if _cplus_state == State.SELECTED and not _cplus_focus_group_id.is_empty():
			focus_target = StringName(_cplus_focus_group_id)
	elif not _detroit_focus_id.is_empty():
		focus_target = StringName(_detroit_focus_id)
	_update_focus_target(focus_target)

func _update_focus_target(new_target: StringName) -> void:
	if new_target == _last_focus_target_id:
		return
	_last_focus_target_id = new_target
	if new_target != &"":
		_focus_pulse_timer = FOCUS_PULSE_S
	focus_changed.emit(new_target)

func _draw() -> void:
	if _font == null:
		return
	if active_enabled:
		if show_mode_pill:
			_draw_mode_pill()
		if mode == Mode.AGGREGATED_CPLUS:
			_draw_cplus()
		else:
			_draw_detroit()
	if _toast_timer > 0.0 and not _toast_text.is_empty():
		_draw_toast()

func _draw_mode_pill() -> void:
	var txt := "[V] " + mode_label()
	var fsize := 12
	var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var pad := Vector2(12, 6)
	var rect := Rect2(Vector2(size.x - tw - pad.x * 2.0 - 22.0, mode_pill_y), Vector2(tw + pad.x * 2.0, 26.0))
	draw_rect(rect, Color(0.055, 0.068, 0.095, 0.72), true)
	draw_rect(rect, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.42), false, 1.0)
	draw_string(_font, Vector2(rect.position.x + pad.x, rect.position.y + 17.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, COL_INK_2)

func _draw_toast() -> void:
	var alpha := clampf(_toast_timer * 1.4, 0.0, 1.0)
	var fsize := 13
	var tw := _font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var rect := Rect2(Vector2((size.x - tw) * 0.5 - 16.0, 52.0), Vector2(tw + 32.0, 30.0))
	draw_rect(rect, Color(0.055, 0.068, 0.095, 0.90 * alpha), true)
	draw_rect(rect, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, 0.75 * alpha), false, 1.2)
	draw_string(_font, Vector2(rect.position.x + 16.0, rect.position.y + 19.5), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, alpha))

func _draw_diamond(center: Vector2, half_size: float, fill_col: Color, border_col: Color, border_w: float) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -half_size),
		center + Vector2(half_size, 0),
		center + Vector2(0, half_size),
		center + Vector2(-half_size, 0),
	])
	if fill_col.a > 0.01:
		draw_colored_polygon(pts, fill_col)
	if border_col.a > 0.01 and border_w > 0.0:
		var loop := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		draw_polyline(loop, border_col, border_w, true)

func _capsule_feedback_scale() -> float:
	var s := 1.0
	if _focus_pulse_timer > 0.0:
		var t := clampf(1.0 - _focus_pulse_timer / FOCUS_PULSE_S, 0.0, 1.0)
		s *= 1.0 + 0.06 * sin(PI * pow(t, 0.72))
	if _confirm_timer > 0.0:
		var t := clampf(1.0 - _confirm_timer / CONFIRM_PULSE_S, 0.0, 1.0)
		if t < 0.35:
			s *= 1.0 - 0.055 * sin((t / 0.35) * PI * 0.5)
		else:
			var u := (t - 0.35) / 0.65
			s *= 1.0 - 0.055 * cos(u * PI * 1.5) * (1.0 - u)
	return s

func _capsule_feedback_offset_x() -> float:
	if _blocked_timer <= 0.0:
		return 0.0
	var t := clampf(1.0 - _blocked_timer / BLOCKED_PULSE_S, 0.0, 1.0)
	return sin(t * TAU * 2.5) * 4.5 * (1.0 - t)

func _begin_capsule_transform(capsule_rect: Rect2) -> void:
	var s := _capsule_feedback_scale()
	var ox := _capsule_feedback_offset_x()
	if is_equal_approx(s, 1.0) and is_zero_approx(ox):
		return
	var pivot := capsule_rect.get_center()
	var pos := pivot * (1.0 - s) + Vector2(ox, 0.0)
	draw_set_transform(pos, 0.0, Vector2(s, s))

func _end_capsule_transform() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_capsule_feedback_overlay(capsule_rect: Rect2, alpha: float) -> void:
	if _confirm_timer > 0.0:
		var t := clampf(1.0 - _confirm_timer / CONFIRM_PULSE_S, 0.0, 1.0)
		var flash := pow(1.0 - t, 1.6) * alpha
		draw_rect(capsule_rect, Color(1.0, 0.96, 0.84, 0.24 * flash), true)
		draw_rect(capsule_rect, Color(1.0, 0.95, 0.80, 0.92 * flash), false, 1.8)
	if _blocked_timer > 0.0:
		var t := clampf(1.0 - _blocked_timer / BLOCKED_PULSE_S, 0.0, 1.0)
		var damp := (1.0 - t) * alpha
		draw_rect(capsule_rect, Color(COL_BLOCKED.r, COL_BLOCKED.g, COL_BLOCKED.b, 0.14 * damp), true)
		draw_rect(capsule_rect, Color(COL_BLOCKED.r, COL_BLOCKED.g, COL_BLOCKED.b, 0.88 * damp), false, 1.5)

func _draw_cplus() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 3.2)
	# Draw 3-state pips on all in-range group anchors
	for g in groups:
		var gid := str(g.get("id", ""))
		var gst := int(_group_states.get(gid, State.NONE))
		if gst == State.NONE:
			continue
		var proj := _project_to_control(g.get("anchor_world", Vector3.ZERO))
		if not proj.visible:
			continue
		var p: Vector2 = proj.pos
		if gst == State.POTENTIAL:
			draw_circle(p, 7.5 + pulse * 2.5, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.14 + pulse * 0.10))
			draw_circle(p, 3.2, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, 0.45 + pulse * 0.35))
		elif gst == State.ACTIVATABLE:
			_draw_diamond(p, 9.0, Color(0.05, 0.06, 0.09, 0.50), Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, 0.85), 1.6)
			_draw_diamond(p, 3.2, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, 0.72), Color.TRANSPARENT, 0.0)
		elif gst == State.SELECTED:
			var ring_s := 13.0 + fmod(_time * 1.1, 1.0) * 9.0
			var ring_a := (1.0 - fmod(_time * 1.1, 1.0)) * 0.55
			_draw_diamond(p, ring_s, Color.TRANSPARENT, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, ring_a), 1.2)
			_draw_diamond(p, 11.5, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.24), COL_BRASS_HI, 2.0)
			_draw_diamond(p, 4.2, COL_BRASS_HI, Color.TRANSPARENT, 0.0)

	# Bottom-right contextual bar for the focused/nearest activatable group
	if _cplus_state != State.ACTIVATABLE and _cplus_state != State.SELECTED:
		return
	var fg := _find_group(_cplus_focus_group_id)
	var items := _active_cplus_items()
	if fg.is_empty() or items.is_empty():
		return

	var alpha := 1.0 if _cplus_state == State.SELECTED else 0.52
	var row_h := 30.0
	var header_h := 28.0
	var multi := items.size() > 1
	var tip_h := 20.0 if (_cplus_state == State.SELECTED and multi) else 0.0
	var total_h := header_h + items.size() * row_h + tip_h + 10.0
	var title_str := str(fg.get("title", ""))
	var title_col := Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, alpha)
	var state_tag := "可交互" if _cplus_state == State.SELECTED else "靠近"
	var tag_w := _font.get_string_size(state_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var title_w := _font.get_string_size(title_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var req_w := maxf(300.0, tag_w + title_w + 46.0)
	for h in items:
		var vw_req := _font.get_string_size(str(h.get("verb", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 56.0
		req_w = maxf(req_w, vw_req)
	if _cplus_state == State.SELECTED and multi:
		var tip_str := "滚轮 / 数字键切换 · 按 E 执行"
		req_w = maxf(req_w, _font.get_string_size(tip_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 24.0)
	var bar_w := minf(req_w, maxf(300.0, size.x - 64.0))
	var right_x := size.x - 32.0
	var bottom_y := size.y - 38.0
	var top_y := bottom_y - total_h
	var left_x := right_x - bar_w

	var capsule_rect := Rect2(left_x - 8.0, top_y - 4.0, bar_w + 14.0, total_h + 8.0)
	var is_selected_bar := _cplus_state == State.SELECTED
	if is_selected_bar:
		_begin_capsule_transform(capsule_rect)
	draw_rect(capsule_rect, Color(0.04, 0.05, 0.075, 0.58 * alpha), true)
	draw_line(Vector2(left_x, top_y), Vector2(left_x, bottom_y), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.78 * alpha), 1.5, true)
	_draw_diamond(Vector2(left_x, (top_y + bottom_y) * 0.5), 3.8, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, alpha), Color.TRANSPARENT, 0.0)

	draw_string(_font, Vector2(left_x + 14.0, top_y + 18.0), state_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(COL_INK_2.r, COL_INK_2.g, COL_INK_2.b, 0.85 * alpha))
	draw_string(_font, Vector2(right_x - title_w - 4.0, top_y + 19.0), title_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, title_col)
	draw_line(Vector2(left_x + 12.0, top_y + header_h), Vector2(right_x, top_y + header_h), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.50 * alpha), 1.0, true)

	for i in items.size():
		var h: Dictionary = items[i]
		var ry := top_y + header_h + 6.0 + i * row_h
		var is_sel := (_cplus_state == State.SELECTED and i == _cplus_index)
		if is_sel:
			draw_rect(Rect2(left_x + 10.0, ry, bar_w - 10.0, row_h - 3.0), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.22 * alpha), true)
		var verb := str(h.get("verb", ""))
		var key_str := "E" if (is_sel or not multi) else str(i + 1)
		var key_rect := Rect2(right_x - 26.0, ry + 3.0, 22.0, 21.0)
		draw_rect(key_rect, Color(0.06, 0.075, 0.11, 0.88 * alpha), true)
		var k_border := Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, alpha) if is_sel else Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.65 * alpha)
		draw_rect(key_rect, k_border, false, 1.2)
		var kw := _font.get_string_size(key_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(_font, Vector2(key_rect.position.x + (key_rect.size.x - kw) * 0.5, key_rect.position.y + 15.0), key_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, k_border)

		var vw := _font.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var vcol := Color(COL_INK.r, COL_INK.g, COL_INK.b, alpha) if is_sel else Color(COL_INK_2.r, COL_INK_2.g, COL_INK_2.b, 0.90 * alpha)
		draw_string(_font, Vector2(key_rect.position.x - vw - 10.0, ry + 18.0), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, vcol)

	if _cplus_state == State.SELECTED and multi:
		var tip := "滚轮 / 数字键切换 · 按 E 执行"
		var tw := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(_font, Vector2(right_x - tw - 2.0, bottom_y - 3.0), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(COL_INK_2.r, COL_INK_2.g, COL_INK_2.b, 0.72))
	if is_selected_bar:
		_draw_capsule_feedback_overlay(capsule_rect, alpha)
		_end_capsule_transform()

func _draw_detroit() -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	for g in groups:
		for h in g.get("hotspots", []):
			var id := str(h.get("id", ""))
			var st := int(_detroit_states.get(id, State.NONE))
			if st == State.NONE:
				continue
			var proj := _project_to_control(h.get("world_pos", g.get("anchor_world", Vector3.ZERO)))
			if not proj.visible:
				continue
			var p: Vector2 = proj.pos

			if st == State.POTENTIAL:
				_draw_diamond(p, 4.5, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, 0.16 + pulse * 0.14), Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, 0.45 + pulse * 0.25), 1.0)
				continue

			var dir_x := -1.0 if p.x < size.x * 0.44 else 1.0
			var elbow_dx := 48.0 if st == State.SELECTED else 34.0
			var elbow_dy := -54.0 if st == State.SELECTED else -32.0
			var elbow := p + Vector2(dir_x * elbow_dx, elbow_dy)
			var part_name := str(h.get("part_name", g.get("title", "")))
			var verb := str(h.get("verb", ""))

			if st == State.ACTIVATABLE:
				_draw_diamond(p, 8.0, Color(0.05, 0.06, 0.09, 0.55), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.85), 1.4)
				_draw_diamond(p, 2.8, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.65), Color.TRANSPARENT, 0.0)
				var pw := _font.get_string_size(part_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
				var seg_len := pw + 22.0
				var end_pt := elbow + Vector2(dir_x * seg_len, 0.0)
				draw_polyline(PackedVector2Array([p, elbow, end_pt]), Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.48), 1.1, true)
				var tx := elbow.x + 8.0 if dir_x > 0.0 else end_pt.x + 8.0
				draw_rect(Rect2(tx - 6.0, elbow.y - 23.0, pw + 14.0, 21.0), COL_BG_SOFT, true)
				draw_string(_font, Vector2(tx, elbow.y - 8.0), part_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(COL_INK_2.r, COL_INK_2.g, COL_INK_2.b, 0.88))
			elif st == State.SELECTED:
				_draw_diamond(p, 14.5, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.20), COL_BRASS_HI, 2.0)
				draw_arc(p, 8.0, 0.0, TAU, 24, Color(COL_BRASS_HI.r, COL_BRASS_HI.g, COL_BRASS_HI.b, 0.85), 1.1, true)
				draw_circle(p, 2.6, COL_BRASS_HI)

				var pw := _font.get_string_size(part_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
				var vw := _font.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 32.0
				var box_w := maxf(pw, vw) + 26.0
				var end_pt := elbow + Vector2(dir_x * box_w, 0.0)
				draw_polyline(PackedVector2Array([p, elbow, end_pt]), COL_BRASS_HI, 1.8, true)

				var bx := elbow.x if dir_x > 0.0 else end_pt.x
				var box_rect := Rect2(bx, elbow.y - 50.0, box_w, 48.0)
				_begin_capsule_transform(box_rect)
				draw_rect(box_rect, COL_BG_DARK, true)
				draw_string(_font, Vector2(bx + 10.0, elbow.y - 31.0), part_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, COL_INK)

				var krect := Rect2(bx + 10.0, elbow.y - 23.0, 20.0, 18.0)
				draw_rect(krect, Color(COL_BRASS.r, COL_BRASS.g, COL_BRASS.b, 0.24), true)
				draw_rect(krect, COL_BRASS_HI, false, 1.2)
				draw_string(_font, Vector2(krect.position.x + 6.0, krect.position.y + 13.5), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_BRASS_HI)
				draw_string(_font, Vector2(krect.position.x + 28.0, krect.position.y + 14.0), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_BRASS_HI)
				_draw_capsule_feedback_overlay(box_rect, 1.0)
				_end_capsule_transform()
