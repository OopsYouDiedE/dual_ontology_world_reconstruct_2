extends RefCounted
## Lightweight scene-building helper for sandbox generators.

const Interactable := preload("res://framework/interaction/AcademyInteractable.gd")

var scene: Node3D
var height := 3.0

func _init(root: Node3D, wall_height := 3.0) -> void:
	scene = root
	height = wall_height

func own(n: Node) -> void:
	n.owner = scene
	for c in n.get_children():
		own(c)

func put(parent: Node, n: Node, node_name: String, pos := Vector3.ZERO, yaw := 0.0) -> Node:
	n.name = node_name
	if n is Node3D:
		(n as Node3D).position = pos
		(n as Node3D).rotation.y = yaw
	parent.add_child(n)
	return n

func group(group_name: String, parent: Node = null) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	(parent if parent != null else scene).add_child(g)
	return g

func interactable(
	parent: Node,
	id: String,
	title_zh: String,
	title_en: String,
	verb_zh: String,
	verb_en: String,
	action_id: String,
	offset := Vector3(0.0, 0.25, 0.0),
	node_name := "Interactable",
	size := Vector3(1.1, 1.3, 1.1)
) -> Node3D:
	var node := Interactable.new()
	node.name = node_name
	node.position = offset
	node.set("interactable_id", id)
	node.set("title_zh", title_zh)
	node.set("title_en", title_en)
	node.set("default_action", action_id)
	node.set("default_verb_zh", verb_zh)
	node.set("default_verb_en", verb_en)
	node.set("trigger_size", size)
	parent.add_child(node)
	return node
