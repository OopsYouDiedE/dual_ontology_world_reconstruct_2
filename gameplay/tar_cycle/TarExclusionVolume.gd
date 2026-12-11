@tool
class_name TarExclusionVolume
extends Area3D

## 庇护所/不动点黑焦油豁免体积
## 自动注册到 "tar_exclusion" 组，门外黑焦油会在该 AABB 边界处被硬截断

@export var box_size: Vector3 = Vector3(4.6, 3.6, 4.6):
	set(value):
		box_size = value
		_sync_shape()

@export var is_primary_shelter: bool = true

func _init() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	add_to_group("tar_exclusion")
	_sync_shape()

func _sync_shape() -> void:
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null:
		shape_node = CollisionShape3D.new()
		shape_node.name = "CollisionShape3D"
		add_child(shape_node)
	var box := shape_node.shape as BoxShape3D
	if box == null:
		box = BoxShape3D.new()
		shape_node.shape = box
	box.size = box_size

func get_world_aabb() -> AABB:
	var local_aabb := AABB(-box_size * 0.5, box_size)
	var xf := global_transform if is_inside_tree() else transform
	var p0: Vector3 = xf * local_aabb.get_endpoint(0)
	var out := AABB(p0, Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xf * local_aabb.get_endpoint(i))
	return out

func contains_world_point(world_pos: Vector3) -> bool:
	return get_world_aabb().has_point(world_pos)
