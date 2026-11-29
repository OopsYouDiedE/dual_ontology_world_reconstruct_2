@tool
class_name EnvLatch3D
extends "res://world/instruments/EnvSensor3D.gd"
## The brass latch of a door, with its draught spring (rule 07). Put it under a LevelMover3D
## door. The spring never lets go by itself; only the custodian's undispersed wake at the latch
## (axiom VI) forces it. `closed_by_hand` remembers that the player shut it, so the level can
## tell "a door I closed myself now stands open".

signal sprung_open

@export_range(0.05, 1.0, 0.01) var wake_threshold := 0.3

var closed_by_hand := false
var sprung := false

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

func _on_env(s: EnvSample) -> void:
	var d := door()
	if d == null or Engine.is_editor_hint():
		return
	if s.wake >= wake_threshold and not bool(d.get("is_open")) and not sprung:
		sprung = true
		d.open()
		sprung_open.emit()

## The forbidden passage of rule 07: a door this hand closed, now open.
func reopened_after_hand() -> bool:
	return closed_by_hand and sprung
