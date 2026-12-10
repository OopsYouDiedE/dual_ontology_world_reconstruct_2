class_name StrapEquipmentRig
extends Node
## Manages 3D visual mounting of Left/Right Hand props and the 3 Strap (挂带)
## attachment slots on a character Skeleton3D using BoneAttachment3D.
##
## Godot 4.7 guardrails:
##   - Strictly keeps override_pose = false so SkeletonModifier3D (IK/look-at) is never broken
##   - Calls reset_physics_interpolation() on every socket handoff to prevent 1-frame streaks
##   - Mounts 3 strap slots along UpperChest / Chest / Hips for slender <= 1x3 gear

const _SlotInventory := preload("res://framework/inventory/SlotInventory.gd")
const _ItemData := preload("res://framework/inventory/InventoryItemData.gd")

@export var skeleton_path: NodePath
@export var left_hand_bone: String = "LeftHand"
@export var right_hand_bone: String = "RightHand"
@export var strap_bones: PackedStringArray = PackedStringArray(["UpperChest", "Chest", "Hips"])

var _skeleton: Skeleton3D = null
var _inventory: _SlotInventory = null
var _sockets: Dictionary = {} # StringName -> BoneAttachment3D
var _mounted_props: Dictionary = {} # StringName -> Node3D


func bind_skeleton(skel: Skeleton3D) -> void:
	_skeleton = skel
	_ensure_sockets()
	sync_all_visuals()


func bind_inventory(inv: _SlotInventory) -> void:
	if _inventory != null and is_instance_valid(_inventory):
		if _inventory.inventory_changed.is_connected(sync_all_visuals):
			_inventory.inventory_changed.disconnect(sync_all_visuals)
	_inventory = inv
	if _inventory != null and is_instance_valid(_inventory):
		_inventory.inventory_changed.connect(sync_all_visuals)
	sync_all_visuals()


func _ready() -> void:
	if not skeleton_path.is_empty():
		var node := get_node_or_null(skeleton_path)
		if node is Skeleton3D:
			bind_skeleton(node as Skeleton3D)


func _ensure_sockets() -> void:
	if _skeleton == null or not is_instance_valid(_skeleton):
		return
	_create_or_get_socket(_SlotInventory.SLOT_LEFT_HAND, left_hand_bone)
	_create_or_get_socket(_SlotInventory.SLOT_RIGHT_HAND, right_hand_bone)
	for i: int in range(3):
		var bone_name := strap_bones[i] if i < strap_bones.size() else "Chest"
		_create_or_get_socket(StringName("strap_%d" % i), bone_name)


func _create_or_get_socket(socket_id: StringName, preferred_bone: String) -> BoneAttachment3D:
	if _sockets.has(socket_id) and is_instance_valid(_sockets[socket_id]):
		return _sockets[socket_id] as BoneAttachment3D
	var ba := BoneAttachment3D.new()
	ba.name = "Socket_%s" % String(socket_id)
	ba.override_pose = false # Critical: never fight SkeletonModifier3D
	var resolved_bone := _find_bone_fallback(preferred_bone)
	if not resolved_bone.is_empty():
		ba.bone_name = resolved_bone
	_skeleton.add_child(ba)
	_sockets[socket_id] = ba
	return ba


func _find_bone_fallback(preferred: String) -> String:
	if _skeleton == null:
		return ""
	if _skeleton.find_bone(preferred) >= 0:
		return preferred
	var lower := preferred.to_lower()
	for idx: int in range(_skeleton.get_bone_count()):
		var bname := _skeleton.get_bone_name(idx)
		if bname.to_lower().contains(lower):
			return bname
	return _skeleton.get_bone_name(0) if _skeleton.get_bone_count() > 0 else ""


func get_socket(socket_id: StringName) -> BoneAttachment3D:
	if _sockets.has(socket_id) and is_instance_valid(_sockets[socket_id]):
		return _sockets[socket_id] as BoneAttachment3D
	return null


func sync_all_visuals() -> void:
	if _inventory == null or not is_instance_valid(_inventory):
		return
	if _skeleton == null or not is_instance_valid(_skeleton):
		return
	_ensure_sockets()
	_sync_socket_item(_SlotInventory.SLOT_LEFT_HAND, _inventory.get_item(_SlotInventory.SLOT_LEFT_HAND))
	_sync_socket_item(_SlotInventory.SLOT_RIGHT_HAND, _inventory.get_item(_SlotInventory.SLOT_RIGHT_HAND))
	for i: int in range(3):
		var sid := StringName("strap_%d" % i)
		_sync_socket_item(sid, _inventory.get_item(sid))


## Animation-synced socket handoff hook (call from AnimationPlayer Call Method Track).
func reparent_prop_to_socket(prop: Node3D, socket_id: StringName, local_offset: Transform3D = Transform3D.IDENTITY) -> bool:
	var socket := get_socket(socket_id)
	if prop == null or socket == null:
		return false
	if prop.get_parent() != socket:
		prop.reparent(socket, false)
	prop.transform = local_offset
	prop.reset_physics_interpolation()
	_mounted_props[socket_id] = prop
	return true


## Weight-driven procedural lag factor scaled by item W x H footprint (1x1 nimble -> 2x3 weighty).
static func get_weight_lag_factor(item: Dictionary) -> float:
	var sz := _ItemData.get_grid_size(item)
	var area := clampi(sz.x * sz.y, 1, 6)
	return lerpf(0.08, 0.28, float(area - 1) / 5.0)


func _sync_socket_item(socket_id: StringName, item: Dictionary) -> void:
	var existing: Node3D = _mounted_props.get(socket_id, null) as Node3D
	if item.is_empty():
		if existing != null and is_instance_valid(existing):
			existing.queue_free()
		_mounted_props.erase(socket_id)
		return

	var target_id := _ItemData.get_item_id(item)
	if existing != null and is_instance_valid(existing) and str(existing.get_meta("item_id", "")) == target_id:
		return

	if existing != null and is_instance_valid(existing):
		existing.queue_free()
		_mounted_props.erase(socket_id)

	var scene_path := str(item.get("mesh_scene_path", "")).strip_edges()
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return
	var instance := packed.instantiate() as Node3D
	if instance == null:
		return
	instance.set_meta("item_id", target_id)
	var socket := get_socket(socket_id)
	if socket == null:
		instance.queue_free()
		return
	socket.add_child(instance)
	instance.transform = Transform3D.IDENTITY
	instance.reset_physics_interpolation()
	_mounted_props[socket_id] = instance
