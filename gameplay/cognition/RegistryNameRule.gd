extends WorldRuleSystem
class_name RegistryNameRule
## Resident rule I-01 (L5 · Information cognition — Guest Ledger Taboo & Name Deregistration).
## Wakes wherever any `guest_ledger` or `notary_reissue` stands.
## Runs in PHASE_SENSOR (10) so downstream PHASE_WORLD rules (C-01 front desk, C-03 NO_LIVING_ENTRY,
## FactSwitch3D gates) read fresh `identity_living` / `identity_voided` on the exact same tick.

signal identity_changed(state: String, is_living: bool)
signal ledger_signed_signal(ledger_id: String, mode: String, collided: bool)
signal identity_reissued(desk_id: String)

const RULE_ID := "I-01"
const TITLE_ZH := "签簿避讳 · 撞名销户"
const TITLE_EN := "Ledger taboo · identity registry"
const TAGS := ["guest_ledger", "notary_reissue"]
const Sound := preload("res://gameplay/observation/ObservationSound.gd")

enum IdentityState { LIVING_VERIFIED = 0, LIVING_TABOO_SAFE = 1, GHOST_DEREGISTERED = 2 }

var ledgers: Array[GuestLedger3D] = []
var desks: Array[NotaryReissueDesk3D] = []

var identity_state: IdentityState = IdentityState.LIVING_VERIFIED
var ledger_signed: Dictionary = {}    # ledger_id -> bool
var ledger_collided: Dictionary = {}  # ledger_id -> bool
var desk_cooldowns: Dictionary = {}   # desk_id -> float
var last_signed_name := ""
var near_risky_ledger := false

var sounds := true
var _voice: AudioStreamPlayer3D

func phase_priority() -> int:
	return PHASE_SENSOR

func attach(nodes: Array[Node]) -> void:
	super.attach(nodes)
	ledgers.clear()
	desks.clear()
	identity_state = IdentityState.LIVING_VERIFIED
	ledger_signed.clear()
	ledger_collided.clear()
	desk_cooldowns.clear()
	last_signed_name = ""
	near_risky_ledger = false

	for n in nodes:
		if n is GuestLedger3D:
			var l := n as GuestLedger3D
			ledgers.append(l)
			var lid := l.fact_id()
			ledger_signed[lid] = false
			ledger_collided[lid] = false
		elif n is NotaryReissueDesk3D:
			var d := n as NotaryReissueDesk3D
			desks.append(d)
			desk_cooldowns[d.fact_id()] = 0.0

func reset_all() -> void:
	identity_state = IdentityState.LIVING_VERIFIED
	last_signed_name = ""
	near_risky_ledger = false
	for l in ledgers:
		var lid := l.fact_id()
		ledger_signed[lid] = false
		ledger_collided[lid] = false
		l.set_visual_state("idle")
	for d in desks:
		desk_cooldowns[d.fact_id()] = 0.0

func state_string() -> String:
	match identity_state:
		IdentityState.LIVING_TABOO_SAFE:
			return "taboo_safe"
		IdentityState.GHOST_DEREGISTERED:
			return "ghost"
		_:
			return "living"

func is_living() -> bool:
	return identity_state != IdentityState.GHOST_DEREGISTERED

func _find_ledger(lid: String) -> GuestLedger3D:
	for l in ledgers:
		if l.fact_id() == lid:
			return l
	return null

func _find_desk(did: String) -> NotaryReissueDesk3D:
	for d in desks:
		if d.fact_id() == did:
			return d
	return null

func _player_pos() -> Vector3:
	if host != null:
		var p := host.player()
		if p != null and is_instance_valid(p):
			return p.global_position
	return Vector3.ZERO

func handle_action(action_id: String) -> bool:
	if action_id.begins_with("ledger_sign:"):
		var parts := action_id.substr(12).split(":")
		if parts.size() >= 2:
			return _act_sign(parts[0], parts[1])
	if action_id.begins_with("notary_reissue:"):
		return _act_reissue(action_id.substr(15))
	return false

func _act_sign(lid: String, mode: String) -> bool:
	var l := _find_ledger(lid)
	if l == null or not l.is_inside_tree():
		return false
	if bool(ledger_signed.get(lid, false)) and not l.allow_resign:
		return true

	var candidate := l.name_for_mode(mode)
	var collided := l.is_deceased_name(candidate)
	ledger_signed[lid] = true
	ledger_collided[lid] = collided
	last_signed_name = candidate

	if collided:
		identity_state = IdentityState.GHOST_DEREGISTERED
		l.set_visual_state("void")
		_play(Sound.thud(), l.global_position, -4.0)
	else:
		identity_state = IdentityState.LIVING_TABOO_SAFE if mode != "full" else IdentityState.LIVING_VERIFIED
		l.set_visual_state("safe")
		_play(Sound.latch(), l.global_position, -6.0)

	ledger_signed_signal.emit(lid, mode, collided)
	identity_changed.emit(state_string(), is_living())
	return true

func _act_reissue(did: String) -> bool:
	var d := _find_desk(did)
	if d == null or not d.is_inside_tree():
		return false
	if float(desk_cooldowns.get(did, 0.0)) > 0.0:
		return true
	desk_cooldowns[did] = d.cooldown_seconds
	identity_state = IdentityState.LIVING_VERIFIED
	for l in ledgers:
		var lid := l.fact_id()
		ledger_collided[lid] = false
		if bool(ledger_signed.get(lid, false)):
			l.set_visual_state("safe")
	_play(Sound.lamp_click(), d.global_position, -5.0)
	identity_reissued.emit(did)
	identity_changed.emit(state_string(), true)
	return true

func step(delta: float) -> void:
	if suspended:
		return
	for did in desk_cooldowns.keys():
		if float(desk_cooldowns[did]) > 0.0:
			desk_cooldowns[did] = maxf(0.0, float(desk_cooldowns[did]) - delta)

	var ppos := _player_pos()
	near_risky_ledger = false
	for l in ledgers:
		if not l.is_inside_tree():
			continue
		if l.can_trigger_collision() and not bool(ledger_signed.get(l.fact_id(), false)):
			if ppos.distance_to(l.global_position) <= 2.8:
				near_risky_ledger = true
				break

func facts() -> Dictionary:
	var out := {}
	var living := is_living()
	out["identity_state"] = state_string()
	out["identity_living"] = living
	out["identity_voided"] = not living
	out["name_collision_risk"] = (not living) or near_risky_ledger
	for l in ledgers:
		var lid := l.fact_id()
		out["ledger_signed_" + lid] = bool(ledger_signed.get(lid, false))
		out["ledger_collided_" + lid] = bool(ledger_collided.get(lid, false))
	return out

func capture() -> Dictionary:
	return {
		"identity_state": int(identity_state),
		"ledger_signed": ledger_signed.duplicate(),
		"ledger_collided": ledger_collided.duplicate(),
		"last_signed_name": last_signed_name,
	}

func restore(snap: Dictionary) -> void:
	identity_state = clampi(int(snap.get("identity_state", 0)), 0, 2) as IdentityState
	ledger_signed = (snap.get("ledger_signed", {}) as Dictionary).duplicate()
	ledger_collided = (snap.get("ledger_collided", {}) as Dictionary).duplicate()
	last_signed_name = str(snap.get("last_signed_name", ""))

func audit() -> PackedStringArray:
	var out := PackedStringArray()
	var seen_ledgers := {}
	var has_collidable_ledger := false
	var collidable_name := ""
	for l in ledgers:
		out.append_array(l.rule_warnings())
		var lid := l.fact_id()
		if seen_ledgers.has(lid):
			out.append("I-01: duplicate GuestLedger3D ledger_id '%s'." % lid)
		seen_ledgers[lid] = true
		if l.can_trigger_collision():
			has_collidable_ledger = true
			collidable_name = str(l.name)

	var seen_desks := {}
	for d in desks:
		out.append_array(d.rule_warnings())
		var did := d.fact_id()
		if seen_desks.has(did):
			out.append("I-01: duplicate NotaryReissueDesk3D desk_id '%s'." % did)
		seen_desks[did] = true

	if has_collidable_ledger and desks.is_empty():
		out.append("I-01: GuestLedger3D '%s' can trigger name collision / deregistration, but the level has no NotaryReissueDesk3D to restore identity_living." % collidable_name)
	return out

func describe() -> String:
	return "identity=%s living=%s" % [state_string(), str(is_living())]

func _play(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	if not sounds or not is_inside_tree():
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 5.0
		_voice.max_distance = 35.0
		add_child(_voice)
	_voice.stream = stream
	_voice.volume_db = volume_db
	_voice.global_position = at
	_voice.play()
