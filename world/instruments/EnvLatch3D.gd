@tool
class_name EnvLatch3D
extends "res://world/instruments/EnvSensor3D.gd"
## The brass latch of a door, with its draught spring (rule 07). Put it under a LevelMover3D
## door. The spring never lets go by itself; only the custodian's undispersed wake at the latch
## (axiom VI) forces it. `closed_by_hand` remembers that the player shut it, so the level can
## tell "a door I closed myself now stands open".

signal sprung_open

@export_range(0.05, 1.0, 0.01) var wake_threshold := 0.3

@export_range(0.02, 0.4, 0.01) var bolt_travel := 0.16

var closed_by_hand := false
var sprung := false
## Violation consequence (rule 07): the door bolts itself from the other side.
var locked := false
var _bolt_rest := Vector3.ZERO
var _bolt_tween: Tween

func _enter_tree() -> void:
	super._enter_tree()
	add_to_group(&"env_latch")

func door() -> Node3D:
	return get_parent() as Node3D if get_parent() != null and get_parent().has_method("open") else null

## Call when a character shuts the door with their own hand.
func shut_by_hand() -> void:
	var d := door()
	if d != null:
		d.close()
	closed_by_hand = true
	sprung = false

func bolt() -> Node3D:
	return get_node_or_null("Bolt") as Node3D

## 0 = bolt drawn back, 1 = shot home.
func bolt_extension() -> float:
	var b := bolt()
	if b == null or _bolt_rest == Vector3.ZERO:
		return 0.0
	return clampf((b.position.x - _bolt_rest.x) / bolt_travel, 0.0, 1.0)

func lock(seconds := 0.25) -> void:
	var b := bolt()
	locked = true
	if b == null:
		return
	if _bolt_rest == Vector3.ZERO:
		_bolt_rest = b.position
	if _bolt_tween != null:
		_bolt_tween.kill()
	_bolt_tween = b.create_tween()
	_bolt_tween.tween_property(b, "position", _bolt_rest + Vector3(bolt_travel, 0, 0), seconds)

## New episode: bolt back, nobody has shut or sprung anything.
func reset() -> void:
	locked = false
	closed_by_hand = false
	sprung = false
	var b := bolt()
	if _bolt_tween != null:
		_bolt_tween.kill()
	if b != null and _bolt_rest != Vector3.ZERO:
		b.position = _bolt_rest

func _on_env(s: EnvSample) -> void:
	var d := door()
	if d == null or Engine.is_editor_hint() or locked:
		return
	if s.wake >= wake_threshold and not bool(d.get("is_open")) and not sprung:
		sprung = true
		d.open()
		sprung_open.emit()

## The forbidden passage of rule 07: a door this hand closed, now open.
func reopened_after_hand() -> bool:
	return closed_by_hand and sprung
