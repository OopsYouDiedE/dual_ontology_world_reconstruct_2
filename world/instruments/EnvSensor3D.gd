@tool
class_name EnvSensor3D
extends Node3D
## Base of every instrument that reads the environment field (axiom I: objects carry no rule
## logic, they only answer physically to the sample at their own position). The level's
## AcademyEnvironmentSystem pushes a fresh EnvSample three times a second, in the editor too,
## so moving a field source next to an instrument shows its reaction while editing.

const EnvSystem := preload("res://framework/environment/AcademyEnvironmentSystem.gd")

var last_sample: EnvSample
## The system that last pushed a sample (null before the first push).
var system: AcademyEnvironmentSystem

func _enter_tree() -> void:
	add_to_group(EnvSystem.SENSOR_GROUP)

func _ready() -> void:
	# Make sure the scene has its field system (created on demand, never saved).
	if is_inside_tree():
		EnvSystem.of(self)

## Where this instrument samples the field (default: its origin).
func env_sample_point() -> Vector3:
	return global_position

func apply_env(sample: EnvSample, sys) -> void:
	last_sample = sample
	system = sys
	_on_env(sample)

## Subclasses react here.
func _on_env(_sample: EnvSample) -> void:
	pass

## Sample now instead of waiting for the next push (scripts, tests).
func sample_now() -> EnvSample:
	var sys := EnvSystem.of(self)
	if sys == null:
		return null
	sys.refresh()
	apply_env(sys.sample(env_sample_point()), sys)
	return last_sample

func generated(node: Node) -> Node:
	node.set_meta(&"_structure_generated", true)
	add_child(node)
	return node
